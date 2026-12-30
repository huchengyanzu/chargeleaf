#include "Control.h"

bool valid_limit(int n) { return n >= 80 && n <= 100 && n % 5 == 0; }
bool same_band(Band a, Band b) {
    return a.mode == b.mode && a.high == b.high && a.low == b.low;
}

int check_band(Band b) {
    if (b.mode == 0) return LEAF_OK;
    if (b.mode != 2 || b.high >= 100 || !valid_limit((int)b.high) || b.low != b.high - 5)
        return LEAF_CONFLICT;
    return LEAF_OK;
}

#ifdef LEAF_HELPER
// Always verify the value actually seen by the firmware, including every
// intermediate value. Never activate an incomplete or foreign band.
static int checked(Controller c, Band *expected, Field f, uint32_t v) {
    Band observed;
    int e = c.put(c.context, f, v);
    if (e) return e;
    switch (f) {
    case ENABLE: expected->mode = v; break;
    case UPPER: expected->high = v; break;
    case LOWER: expected->low = v; break;
    }
    e = c.get(c.context, &observed);
    if (e) return e;
    return same_band(observed, *expected) ? LEAF_OK : LEAF_NOT_VERIFIED;
}

int program(Controller c, int limit) {
    if (!valid_limit(limit)) return LEAF_INPUT;
    Band b;
    int e = c.get(c.context, &b);
    if (e || (e = check_band(b))) return e;
    if (b.mode == 2 && b.high == (unsigned)limit) return LEAF_OK;
    if (b.mode && (e = checked(c, &b, ENABLE, 0))) return e;
    if (limit == 100) return LEAF_OK;
    if ((e = checked(c, &b, UPPER, limit))) return e;
    if ((e = checked(c, &b, LOWER, limit - 5))) return e;
    e = checked(c, &b, ENABLE, 2);
    if (e) {
        // Activation might have succeeded despite a failed reply.
        if (c.put(c.context, ENABLE, 0) || c.get(c.context, &b) || b.mode != 0)
            return LEAF_RESTORE;
    }
    return e;
}

int session_command(Session *s, Device d, int cmd) {
    if (cmd == LEAF_FINISH) cmd = LEAF_CANCEL;
    if (cmd == LEAF_POLL && !s->saved) return LEAF_OK;
    if (cmd == LEAF_CANCEL && !s->saved) return LEAF_OK;
    if (valid_limit(cmd)) {
        int e = d.apply(d.context, cmd);
        if (!e) *s = (Session){0};
        return e;
    }
    if (cmd != LEAF_TOPUP && cmd != LEAF_POLL && cmd != LEAF_CANCEL) return LEAF_INPUT;
    if (cmd == LEAF_CANCEL) s->restoring = true;
    LeafStatus b = d.read(d.context);
    if (b.error) return b.error;
    if (cmd == LEAF_TOPUP) {
        if (s->saved || b.limit == 100 || !valid_limit(b.limit)) return LEAF_INPUT;
        if (!b.plugged) return LEAF_NO_AC;
        s->saved = b.limit;
        int e = d.apply(d.context, 100);
        if (e) {
            s->restoring = true;
            if (session_command(s, d, LEAF_CANCEL)) return LEAF_RESTORE;
        }
        return e;
    }
    if (b.limit != 100) {
        // Another program has already changed the active setting. Don't fight it.
        int e = b.limit == s->saved ? LEAF_OK : LEAF_CONFLICT;
        *s = (Session){0};
        return e;
    }
    if (!b.plugged) s->restoring = true;
    if (!s->restoring) return LEAF_OK;
    if (d.apply(d.context, s->saved)) return LEAF_RESTORE;
    *s = (Session){0};
    return LEAF_OK;
}
#endif
