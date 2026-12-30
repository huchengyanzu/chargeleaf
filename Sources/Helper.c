#include "Control.h"
#include <unistd.h>
#include <poll.h>
#include <sys/socket.h>
#include <stdlib.h>
#include <signal.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>

static volatile sig_atomic_t stopping;
static void stop(int sig) { (void)sig; stopping=1; }
static LeafStatus status(void *unused) { (void)unused; return leaf_read(); }

int main(int argc, char **argv) {
    if (argc==2 && !strcmp(argv[1],"--probe")) {
        LeafStatus s=leaf_read();
        printf("read=%d battery=%d ac=%d charging=%d limit=%d resume=%d\n",
               s.error,s.percent,s.plugged,s.charging,s.limit,s.lower);
        return s.error;
    }
#ifndef LEAF_TEST
    if (geteuid()!=0) return 77;
#endif
    if (argc!=4) return 64;
    int fd=leaf_connect(argv[1],atoi(argv[2]),(unsigned)atoi(argv[3]));
    if (fd<0) return 69;
    signal(SIGTERM,stop); signal(SIGINT,stop); signal(SIGHUP,stop);
    Session session={0};
    Device device={NULL,status,leaf_change};
    struct pollfd p={.fd=fd,.events=POLLIN};
    int notice=0;
    while (!stopping) {
        int ready=poll(&p,1,session.saved ? 1500 : -1);
        if (ready<0 && errno==EINTR) continue;
        if (ready<0) break;
        if (!ready) {
            int e=session_command(&session,device,LEAF_POLL);
            if (e) notice=e;
            else if (!session.saved && notice==LEAF_RESTORE) notice=0;
            continue;
        }
        uint8_t command;
        if (recv(fd,&command,1,0)!=1) break;
        int e=session_command(&session,device,command);
        if (command==LEAF_POLL && !e && notice) e=notice;
        notice=0;
        LeafReply reply={e,session.saved};
        if (send(fd,&reply,sizeof(reply),0)!=sizeof(reply) || (command==LEAF_FINISH && !e))
            break;
    }
    close(fd);
    // If the menu app terminates unexpectedly, put the everyday limit back.
    for (int i=0;session.saved && i<6;i++) {
        if (i) sleep(2);
        session_command(&session,device,LEAF_CANCEL);
    }
    return session.saved ? 1 : 0;
}
