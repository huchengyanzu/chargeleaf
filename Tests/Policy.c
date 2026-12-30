#include <assert.h>
#include <stdio.h>
#include "Control.h"

typedef struct {
    Band state;
    int calls, badCall, failCall, failedRead;
    bool plugged;
} Rig;
static int read_band(void *ctx,Band *b) {
    Rig *r=ctx;
    *b=r->state;
    if (r->calls && r->calls==r->failedRead) return LEAF_READ;
    return 0;
}
static int write_field(void *ctx,Field f,uint32_t v) {
    Rig *r=ctx;
    r->calls++;
    if (r->calls==r->failCall) return LEAF_WRITE;
    if (r->calls==r->badCall) return 0; // Simulate a driver dropping the write.
    switch(f) {
    case ENABLE:
        assert(v==0 || v==2);
        if (v==2) assert(r->state.high==r->state.low+5 && valid_limit(r->state.high));
        r->state.mode=v;
        break;
    case UPPER: assert(!r->state.mode); r->state.high=v; break;
    case LOWER: assert(!r->state.mode); r->state.low=v; break;
    }
    return 0;
}
static LeafStatus snapshot(void *ctx) {
    Rig *r=ctx;
    return (LeafStatus){.limit=r->state.mode ? (int)r->state.high : 100, .plugged=r->plugged};
}
static int apply(void *ctx,int n) {
    return program((Controller){ctx,read_band,write_field},n);
}
int main(void) {
    Rig r={.plugged=true};
    Device d={&r,snapshot,apply};
    Session s={0};
    for (int i=0; i<256;i++) {
        if (i==80 || i==85 || i==90 || i==95 || i==100) continue;
        assert(apply(&r,i)==LEAF_INPUT && !r.calls);
    }
    for (int i=80;i<=100;i+=5) {
        assert(!session_command(&s,d,i));
        assert(snapshot(&r).limit==i);
        int start=r.calls;
        assert(!session_command(&s,d,i) && r.calls==start);
        if (i==100) {
            assert(session_command(&s,d,LEAF_TOPUP)==LEAF_INPUT);
            continue;
        }
        assert(r.state.low==(unsigned)i-5);
        r.plugged=false;
        assert(session_command(&s,d,LEAF_TOPUP)==LEAF_NO_AC);
        assert(!s.saved && r.calls==start);
        r.plugged=true;
        for (int j=0;j<3;j++) {
            assert(!session_command(&s,d,LEAF_TOPUP));
            assert(s.saved==i && !r.state.mode);
            assert(!session_command(&s,d,LEAF_POLL) && s.saved==i && !r.state.mode);
            if (j==0) r.plugged=false;
            assert(!session_command(&s,d,j==0 ? LEAF_POLL : (j==1 ? LEAF_CANCEL : LEAF_FINISH)));
            assert(!s.saved && snapshot(&r).limit==i);
            r.plugged=true;
        }
    }
    assert(!session_command(&s,d,80));
    assert(!session_command(&s,d,LEAF_TOPUP));
    assert(!session_command(&s,d,95));
    assert(!s.saved && snapshot(&r).limit==95);
    assert(!session_command(&s,d,LEAF_TOPUP));
    r.plugged=false;
    r.failCall=r.calls+1;
    assert(session_command(&s,d,LEAF_POLL)==LEAF_RESTORE && s.saved==95);
    r.plugged=true;
    assert(!session_command(&s,d,LEAF_POLL) && !s.saved && snapshot(&r).limit==95);
    assert(!session_command(&s,d,LEAF_TOPUP));
    assert(!apply(&r,90));
    assert(session_command(&s,d,LEAF_CANCEL)==LEAF_CONFLICT && !s.saved && snapshot(&r).limit==90);
    for(int j=1;j<=4;j++) {
        r=(Rig){.state={2,85,80},.failCall=j};
        assert(apply(&r,95)==LEAF_WRITE);
        assert(j==1 ? snapshot(&r).limit==85 : !r.state.mode);
        r=(Rig){.state={2,85,80},.badCall=j};
        assert(apply(&r,95)==LEAF_NOT_VERIFIED);
        assert(j==1 ? snapshot(&r).limit==85 : !r.state.mode);
        r=(Rig){.state={2,85,80},.failedRead=j};
        assert(apply(&r,95)==LEAF_READ && !r.state.mode);
    }
    r=(Rig){.state={2,81,75}};
    assert(apply(&r,80)==LEAF_CONFLICT && !r.calls);
    r=(Rig){.state={4,80,75}};
    assert(apply(&r,100)==LEAF_CONFLICT && !r.calls);
    puts("PASS • preset validation, readback, unplug, cancel, quit, retry, foreign settings and write faults");
}
