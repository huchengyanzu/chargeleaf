#include "Control.h"
#include <IOKit/IOKitLib.h>
#include <CoreFoundation/CoreFoundation.h>
#include <string.h>
#include <sys/sysctl.h>
#include <unistd.h>
#include <stddef.h>

static io_service_t service(const char *name) {
    return IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(name));
}

static int number(CFDictionaryRef values, CFStringRef key) {
    CFTypeRef v = CFDictionaryGetValue(values, key);
    if (!v) return -1;
    if (CFGetTypeID(v) == CFBooleanGetTypeID()) return CFBooleanGetValue(v);
    int n;
    if (CFGetTypeID(v) == CFNumberGetTypeID() &&
        CFNumberGetValue(v, kCFNumberIntType, &n)) return n;
    return -1;
}

static bool power(LeafStatus *s) {
    io_service_t bat = service("AppleSmartBattery");
    if (!bat) return false;
    CFMutableDictionaryRef values = NULL;
    kern_return_t r = IORegistryEntryCreateCFProperties(bat, &values, kCFAllocatorDefault, 0);
    IOObjectRelease(bat);
    if (r || !values) return false;
    s->percent = number(values, CFSTR("CurrentCapacity"));
    s->plugged = number(values, CFSTR("ExternalConnected"));
    s->charging = number(values, CFSTR("IsCharging"));
    s->full = number(values, CFSTR("FullyCharged"));
    bool ok = (number(values, CFSTR("MaxCapacity")) == 100 &&
               number(values, CFSTR("BatteryInstalled")) == 1 &&
               s->percent >= 0 && s->percent <= 100 &&
               s->plugged >= 0 && s->charging >= 0);
    CFRelease(values);
    return ok;
}

// Only the Sequoia / M3 Air profile with the inspected mBoot and key layout.
static bool supported(void) {
    char model[64]={0}, os[64]={0};
    size_t ml=sizeof(model), ol=sizeof(os);
    if (sysctlbyname("hw.model", model, &ml, NULL, 0) ||
        (strcmp(model,"Mac15,12") && strcmp(model,"Mac15,13")) ||
        sysctlbyname("kern.osrelease", os, &ol, NULL, 0) || strncmp(os,"24.",3))
        return false;
    io_registry_entry_t chosen = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/chosen");
    if (!chosen) return false;
    CFTypeRef data = IORegistryEntryCreateCFProperty(chosen, CFSTR("system-firmware-version"),
                                                     kCFAllocatorDefault, 0);
    IOObjectRelease(chosen);
    if (!data) return false;
    const char prefix[] = "mBoot-20457.";
    bool ok = CFGetTypeID(data) == CFDataGetTypeID() &&
        CFDataGetLength(data) >= (CFIndex)(sizeof(prefix)-1) &&
        !memcmp(CFDataGetBytePtr(data), prefix, sizeof(prefix)-1);
    CFRelease(data);
    return ok;
}

// AppleSMC user client selector 2. Key identifiers and key types are
// four-character codes, while the charge-band values are little endian.
typedef struct {
    uint32_t key;
    uint8_t unused[24];
    uint32_t size, type;
    uint8_t attr, reserved[3], result, status, command, pad;
    uint32_t index;
    uint8_t bytes[32];
} Packet;
_Static_assert(sizeof(Packet)==80 && offsetof(Packet,bytes)==48 && offsetof(Packet, command)==42, "SMC ABI");

typedef struct {
    io_connect_t conn;
    Packet info[3];
} Hardware;

static uint32_t code(const char *s) {
    return ((uint32_t)s[0]<<24) | ((uint32_t)s[1]<<16) | ((uint32_t)s[2]<<8) | s[3];
}

static bool call(Hardware *h, Packet req, Packet *out) {
    size_t n = sizeof(*out);
    memset(out, 0, n);
    kern_return_t r = IOConnectCallStructMethod(h->conn, 2, &req, sizeof(req), out, &n);
    return r == KERN_SUCCESS && n == sizeof(*out) && out->result == 0;
}

static int prepare(Hardware *h) {
    if (!supported()) return LEAF_UNSUPPORTED;
    io_service_t smc = service("AppleSMC");
    if (!smc) return LEAF_READ;
    kern_return_t r = IOServiceOpen(smc, mach_task_self(), 0, &h->conn);
    IOObjectRelease(smc);
    if (r != KERN_SUCCESS) return LEAF_READ;
    const char *keys[] = {"bfF0", "bfD0", "bfE0"};
    for (int i=0;i<3;i++) {
        Packet q = {.key=code(keys[i]), .command=9}, a;
        if (!call(h,q,&a)) return LEAF_READ;
        if (a.size != (i == ENABLE ? 1u : 4u) ||
            a.type != code(i == ENABLE ? "ui8 " : "ui32") ||
            a.attr != 0xd4) return LEAF_UNSUPPORTED;
        h->info[i] = (Packet){.key=q.key, .size=a.size, .type=a.type, .attr=a.attr};
    }
    return LEAF_OK;
}

static int get_band(void *context, Band *band) {
    Hardware *h = context;
    *band = (Band){0};
    for (int i=0;i<3;i++) {
        Packet q = h->info[i], a;
        q.command = 5;
        if (!call(h,q,&a)) return LEAF_READ;
        if (i==ENABLE) band->mode = a.bytes[0];
        else {
            uint32_t raw;
            memcpy(&raw, a.bytes, 4);
            if (i==UPPER) band->high = CFSwapInt32LittleToHost(raw);
            else band->low = CFSwapInt32LittleToHost(raw);
        }
    }
    return LEAF_OK;
}

LeafStatus leaf_read(void) {
    LeafStatus s = {.percent=-1, .plugged=-1};
    if (!power(&s)) { s.error=LEAF_READ; return s; }
    Hardware h = {0};
    s.error=prepare(&h);
    Band b;
    if (!s.error) s.error=get_band(&h, &b);
    if (!s.error) s.error=check_band(b);
    if (!s.error) {
        s.limit = b.mode ? (int)b.high : 100;
        s.lower = b.mode ? (int)b.low : 0;
    }
    if (h.conn) IOServiceClose(h.conn);
    return s;
}

#ifdef LEAF_HELPER
static int put_field(void *ctx, Field f, uint32_t n) {
    if (geteuid()!=0) return LEAF_WRITE;
    if ((f==ENABLE && n!=0 && n!=2) ||
        (f==UPPER && (n<80 || n>95 || n%5)) ||
        (f==LOWER && (n<75 || n>90 || n%5)) || (unsigned)f>LOWER) return LEAF_INPUT;
    Hardware *h=ctx;
    Packet q=h->info[f], answer;
    q.command=6;
    uint32_t little = CFSwapInt32HostToLittle(n);
    memcpy(q.bytes, &little, q.size);
    return call(h, q, &answer) ? LEAF_OK : LEAF_WRITE;
}

int leaf_change(void *unused, int n) {
    (void)unused;
    if (!valid_limit(n) || geteuid()!=0) return LEAF_INPUT;
    LeafStatus powerStatus={0};
    if (!power(&powerStatus)) return LEAF_READ;
    Hardware h={0};
    int e=prepare(&h);
    if (!e) e=program((Controller){&h,get_band,put_field}, n);
    if (h.conn) IOServiceClose(h.conn);
    return e;
}
#endif

#ifndef LEAF_HELPER
#include <math.h>
// Telemetry is strictly read-only. This code is not linked into the root helper.
static bool sensor(Hardware *h, const char *name, const char *type, size_t size, void *dst) {
    Packet q={.key=code(name),.command=9}, a;
    if (!call(h,q,&a) || a.type!=code(type) || a.size!=size || size>sizeof(a.bytes)) return false;
    q.command=5;
    q.size=a.size;
    if (!call(h,q,&a)) return false;
    memcpy(dst,a.bytes,size);
    return true;
}

static double rail(Hardware *h,const char *key) {
    float watts;
    if (!sensor(h,key,"flt ",4,&watts) || !isfinite(watts) ||
        watts<0 || watts>300) return NAN;
    return watts;
}

static double pack_watts(double ma, double mv) {
    if (!isfinite(ma) || fabs(ma)>25000 || !isfinite(mv) || mv<5000 || mv>24000)
        return NAN;
    return (ma * mv) / 1000000.0;
}

static double sample_number(CFDictionaryRef dict, CFStringRef key) {
    if (!dict || CFGetTypeID(dict)!=CFDictionaryGetTypeID()) return NAN;
    CFTypeRef v=CFDictionaryGetValue(dict,key);
    int64_t n;
    if (!v || CFGetTypeID(v)!=CFNumberGetTypeID() ||
        !CFNumberGetValue(v,kCFNumberSInt64Type,&n)) return NAN;
    return (double)n;
}

static void fallback(LeafMeter *m) {
    io_service_t bat=service("AppleSmartBattery");
    if (!bat) return;
    CFMutableDictionaryRef values=NULL;
    kern_return_t r=IORegistryEntryCreateCFProperties(bat,&values,kCFAllocatorDefault,0);
    IOObjectRelease(bat);
    if (r || !values) return;
    CFDictionaryRef t=CFDictionaryGetValue(values,CFSTR("PowerTelemetryData"));
    double input=sample_number(t,CFSTR("SystemPowerIn"));
    double load=sample_number(t,CFSTR("SystemLoad"));
    double battery=sample_number(t,CFSTR("BatteryPower"));
    if (!isfinite(m->input) && input>=0 && input<=300000) m->input=input/1000;
    if (!isfinite(m->load) && load>0 && load<=300000) m->load=load/1000;
    if (!isfinite(m->battery)) {
        if (fabs(battery)<=300000) m->battery=battery/1000;
        else {
            double ma=sample_number(values,CFSTR("InstantAmperage"));
            if (!isfinite(ma)) ma=sample_number(values,CFSTR("Amperage"));
            m->battery=pack_watts(ma,sample_number(values,CFSTR("Voltage")));
        }
    }
    CFRelease(values);
}

LeafMeter leaf_meter(void) {
    LeafMeter m={NAN,NAN,NAN,0};
    Hardware h={0};
    io_service_t smc=supported() ? service("AppleSMC") : 0;
    if (smc) {
        if (IOServiceOpen(smc,mach_task_self(),0,&h.conn)==KERN_SUCCESS) {
            m.input=rail(&h,"PDTR");
            m.load=rail(&h,"PSTR");
            int16_t ma;
            uint16_t mv;
            if (sensor(&h,"B0AC","si16",2,&ma) && sensor(&h,"B0AV","ui16",2,&mv) &&
                ma!=INT16_MIN && ma!=INT16_MAX) {
                m.battery=pack_watts(ma,mv);
            }
            IOServiceClose(h.conn);
        }
        IOObjectRelease(smc);
    }
    if (isfinite(m.input)) m.live|=1;
    if (m.load>0) m.live|=2;
    else m.load=NAN;
    if (isfinite(m.battery)) m.live|=4;
    if (m.live!=7) fallback(&m);
    return m;
}
#endif
