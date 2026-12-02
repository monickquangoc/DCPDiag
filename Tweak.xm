// Tweak.xm - DCPDiag (diagnostic only, no fixing at all)
// Filter: lockdownd, usbmuxd
// Writes:
//   /var/mobile/Documents/diag_inject.log  -> process where dylib actually loaded
//   /var/mobile/Documents/lockdownd_calls.log -> MGCopyAnswer / MGGetStringAnswer calls

#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#include <stdio.h>
#include <unistd.h>

extern "C" void MSHookFunction(void *symbol, void *replace, void **result);

#define DCP_CALLS  "/var/mobile/Documents/lockdownd_calls.log"
#define DCP_INJECT "/var/mobile/Documents/diag_inject.log"

static int gCalls = 0;

static void DCPLog(const char *path, NSString *line) {
    if (!line) return;
    const char *s = [line UTF8String];
    if (!s) return;
    FILE *f = fopen(path, "a");
    if (!f) return;
    fputs(s, f);
    fputc('\n', f);
    fclose(f);
}

typedef CFTypeRef (*MG_t)(CFStringRef);
static MG_t orig_MG = NULL;
static MG_t orig_GS = NULL;

static NSString *DCPValue(CFTypeRef v) {
    if (!v) return @"(null)";
    @try {
        if (CFGetTypeID(v) == CFStringGetTypeID()) {
            return (__bridge NSString *)v;
        }
        return [(__bridge id)v description];
    } @catch (NSException *e) {
        (void)e;
    }
    return @"(?)";
}

static CFTypeRef hk_MG(CFStringRef key) {
    CFTypeRef v = orig_MG ? orig_MG(key) : NULL;
    @try {
        if (gCalls < 400) {
            gCalls++;
            NSString *k = key ? (__bridge NSString *)key : @"(null)";
            DCPLog(DCP_CALLS, [NSString stringWithFormat:@"MGCopyAnswer key=%@ ret=%@", k, DCPValue(v)]);
        }
    } @catch (NSException *e) {
        (void)e;
    }
    return v;
}

static CFStringRef hk_GS(CFStringRef key) {
    CFStringRef v = orig_GS ? orig_GS(key) : NULL;
    @try {
        if (gCalls < 400) {
            gCalls++;
            NSString *k = key ? (__bridge NSString *)key : @"(null)";
            DCPLog(DCP_CALLS, [NSString stringWithFormat:@"MGGetStringAnswer key=%@ ret=%@", k, v ? (__bridge NSString *)v : @"(null)"]);
        }
    } @catch (NSException *e) {
        (void)e;
    }
    return v;
}

%ctor {
    @autoreleasepool {
        @try {
            NSString *name = [[NSProcessInfo processInfo] processName];
            NSString *bid = [[NSBundle mainBundle] bundleIdentifier];
            NSString *line = [NSString stringWithFormat:@"loaded pid=%d name=%@ bid=%@", getpid(),
                              name ? name : @"(nil)", bid ? bid : @"(nil)"];
            DCPLog(DCP_INJECT, line);

            void *h = dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_LAZY);

            void *mg = dlsym(RTLD_DEFAULT, "MGCopyAnswer");
            if (!mg && h) mg = dlsym(h, "MGCopyAnswer");
            if (mg) MSHookFunction(mg, (void *)hk_MG, (void **)&orig_MG);

            void *gs = dlsym(RTLD_DEFAULT, "MGGetStringAnswer");
            if (!gs && h) gs = dlsym(h, "MGGetStringAnswer");
            if (gs) MSHookFunction(gs, (void *)hk_GS, (void **)&orig_GS);

            DCPLog(DCP_INJECT, [NSString stringWithFormat:@"hooks mg=%d gs=%d", mg ? 1 : 0, gs ? 1 : 0]);
        } @catch (NSException *e) {
            (void)e;
        }
    }
}
