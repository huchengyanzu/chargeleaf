#include "Control.h"
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <unistd.h>
#include <poll.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define PREFIX "/private/tmp/ChargeLeaf."
#define SOCKET_NAME "/session"

static bool address(struct sockaddr_un *a, const char *path) {
    if (strncmp(path, PREFIX, sizeof(PREFIX)-1) ||
        strlen(path) != (sizeof(PREFIX)-1)+8+strlen(SOCKET_NAME) ||
        strcmp(path+sizeof(PREFIX)-1+8, SOCKET_NAME)) return false;
    if (memchr(path+sizeof(PREFIX)-1, '/', 8)) return false;
    memset(a,0,sizeof(*a));
    a->sun_family=AF_UNIX;
    a->sun_len=sizeof(*a);
    return strlcpy(a->sun_path,path,sizeof(a->sun_path)) < sizeof(a->sun_path);
}

static void setup(int fd) {
    int yes = 1;
    struct timeval t={.tv_sec=4};
    setsockopt(fd,SOL_SOCKET,SO_NOSIGPIPE,&yes,sizeof(yes));
    setsockopt(fd,SOL_SOCKET,SO_SNDTIMEO,&t,sizeof(t));
#ifndef LEAF_HELPER
    setsockopt(fd,SOL_SOCKET,SO_RCVTIMEO,&t,sizeof(t));
#endif
}

#ifndef LEAF_HELPER
void leaf_cleanup(int fd, const char *path) {
    if (fd>=0) close(fd);
    struct sockaddr_un a;
    if (!address(&a,path)) return;
    unlink(path);
    *strrchr(a.sun_path,'/')=0;
    rmdir(a.sun_path);
}

int leaf_listen(char *path, int cap) {
    char dir[] = PREFIX "XXXXXXXX";
    if (cap < 80 || !mkdtemp(dir)) return -1;
    snprintf(path,cap,"%s" SOCKET_NAME,dir);
    struct sockaddr_un a;
    int fd=socket(AF_UNIX,SOCK_STREAM,0);
    if (fd<0 || !address(&a,path) ||
        bind(fd,(struct sockaddr*)&a,sizeof(a)) || listen(fd,1)) {
        leaf_cleanup(fd,path);
        return -1;
    }
    return fd;
}

int leaf_accept(int listener) {
    struct pollfd p={.fd=listener,.events=POLLIN};
    if (poll(&p,1,5000)<=0 || !(p.revents&POLLIN)) return -1;
    int fd=accept(listener,NULL,NULL);
    if (fd<0) return -1;
    uid_t user; gid_t group;
#ifdef LEAF_TEST
    uid_t allowed=getuid();
#else
    uid_t allowed=0;
#endif
    if (getpeereid(fd,&user,&group) || user!=allowed) { close(fd); return -1; }
    setup(fd);
    return fd;
}

LeafReply leaf_request(int fd, int cmd) {
    uint8_t byte=cmd;
    LeafReply result;
    if (fd<0 || send(fd,&byte,1,0)!=1 ||
        recv(fd,&result,sizeof(result),MSG_WAITALL)!=sizeof(result))
        return (LeafReply){LEAF_LOST,0};
    return result;
}
#else
int leaf_connect(const char *path, int parent, unsigned user) {
    struct sockaddr_un a;
    if (!address(&a,path) || parent<2 || user==0) return -1;
    struct stat st;
    if (stat("/dev/console",&st)!=0 || st.st_uid!=user) return -1;
    int fd=socket(AF_UNIX,SOCK_STREAM,0);
    if (fd<0) return -1;
    uid_t uid; gid_t gid; pid_t pid;
    socklen_t len=sizeof(pid);
    if (connect(fd,(struct sockaddr*)&a,sizeof(a)) ||
        getpeereid(fd,&uid,&gid) || uid!=user ||
        getsockopt(fd,SOL_LOCAL,LOCAL_PEERPID,&pid,&len) || pid!=parent) {
        close(fd);
        return -1;
    }
    setup(fd);
    return fd;
}
#endif
