#include <stdlib.h>
#include <sys/wait.h>
#include <assert.h>
#include <stdio.h>
#include <unistd.h>
#include "Leaf.h"
int main(void) {
    char path[100]={0},pid[32],uid[32];
    int socket=leaf_listen(path,100);
    assert(socket>=0);
    snprintf(pid,32,"%d",getpid()); snprintf(uid,32,"%d",getuid());
    printf("Testing IPC using a stub battery.\n");
    char *stub=realpath("build/stub",NULL); assert(stub);
    pid_t child=fork();
    assert(child>=0);
    if (!child) {
        execl("/bin/sh","sh","Sources/launch.sh",stub,getenv("HASH"),path,pid,uid,NULL);
        _exit(70);
    }
    int stat=0;
    assert(waitpid(child,&stat,0)==child && !stat);
    int fd=leaf_accept(socket);
    leaf_cleanup(socket,path);
    assert(fd>=0);
    assert(leaf_request(fd,LEAF_POLL).error==0);
    assert(leaf_request(fd,80).error==0);
    assert(leaf_request(fd,LEAF_TOPUP).temporary==80);
    assert(leaf_request(fd,LEAF_POLL).temporary==80);
    assert(leaf_request(fd,LEAF_CANCEL).temporary==0);
    assert(leaf_request(fd,95).error==0);
    assert(leaf_request(fd,LEAF_TOPUP).temporary==95);
    assert(leaf_request(fd,LEAF_FINISH).error==0);
    close(fd);
    puts("PASS • authenticated local session and helper launch (test user + stub)");
}
