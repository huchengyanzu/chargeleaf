#include "Control.h"
static int cap=100;
LeafStatus leaf_read(void) {
    return (LeafStatus){.plugged=1,.percent=80,.limit=cap};
}
int leaf_change(void *unused,int n) {
    (void)unused; cap=n; return 0;
}
