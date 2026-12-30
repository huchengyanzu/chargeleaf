#pragma once
#include <stdint.h>
#include <stdbool.h>

typedef struct {
    int percent, plugged, charging, full;
    int limit, lower, error;
} LeafStatus;
enum {
    LEAF_OK=0, LEAF_UNSUPPORTED, LEAF_READ, LEAF_CONFLICT, LEAF_WRITE,
    LEAF_NOT_VERIFIED, LEAF_NO_AC, LEAF_INPUT, LEAF_RESTORE, LEAF_LOST
};
enum { LEAF_POLL=0, LEAF_TOPUP=101, LEAF_CANCEL=102, LEAF_FINISH=103 };
typedef struct { uint8_t error, temporary; } LeafReply;
LeafStatus leaf_read(void);
int leaf_listen(char *path, int capacity);
int leaf_accept(int listener);
LeafReply leaf_request(int fd, int command);
void leaf_cleanup(int listener, const char *path);

#ifndef LEAF_HELPER
// Values are watts. Positive battery power means energy entering the pack.
typedef struct {
    double input, load, battery;
    unsigned live;
} LeafMeter;
LeafMeter leaf_meter(void);
#endif
