#pragma once
#include "Leaf.h"

typedef struct {
    uint8_t mode;
    uint32_t high, low;
} Band;
typedef enum { ENABLE, UPPER, LOWER } Field;
typedef struct {
    void *context;
    int (*get)(void *, Band *);
    int (*put)(void *, Field, uint32_t);
} Controller;

bool valid_limit(int n);
bool same_band(Band a, Band b);
int check_band(Band b);
int program(Controller ctl, int limit);

typedef struct {
    int saved;
    bool restoring;
} Session;
typedef struct {
    void *context;
    LeafStatus (*read)(void *);
    int (*apply)(void *, int);
} Device;

int session_command(Session *session, Device device, int command);
int leaf_change(void *unused, int n);
int leaf_connect(const char *path, int parent, unsigned user);
