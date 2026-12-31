//
//  HarnessGameExit.m
//  CartoucheHarness
//
//  nxnative's dm_oe_request_exit, as the harness stands it in
//  (HarnessGameExit.h).
//

#import "HarnessGameExit.h"
#include <dlfcn.h>
#include <pthread.h>
#include <stdatomic.h>

BOOL HarnessGameHoldsExitLock;
static atomic_int timesTold;
static atomic_int timesBack;
/// What nxnative calls as the game lets go of the lock: the first given.
static void (*_Atomic whenSaved)(void);

/// 0 for a game that holds no lock, which may end now. Otherwise the game
/// is told, once, and DONE is called once it lets go of the lock.
int dm_oe_request_exit(void (*done)(void)) {
    if (!HarnessGameHoldsExitLock) return 0;
    void (*none)(void) = NULL;
    if (atomic_compare_exchange_strong(&whenSaved, &none, done)) atomic_fetch_add(&timesTold, 1);
    return 1;
}

static void *HarnessGameThread(void *unused) {
    void (*done)(void) = atomic_load(&whenSaved);
    if (done) {
        done();
        atomic_fetch_add(&timesBack, 1);
    }
    return NULL;
}

void HarnessGameHasSaved(void) {
    pthread_t thread;
    if (pthread_create(&thread, NULL, HarnessGameThread, NULL) == 0) pthread_detach(thread);
}

int HarnessGameTimesTold(void) {
    return atomic_load(&timesTold);
}

int HarnessGameTimesBack(void) {
    return atomic_load(&timesBack);
}

const void *HarnessGameProgram(void) {
    Dl_info program;
    return dladdr((const void *)dm_oe_request_exit, &program) ? program.dli_fbase : NULL;
}

void HarnessGameReset(void) {
    HarnessGameHoldsExitLock = NO;
    atomic_store(&whenSaved, NULL);
    atomic_store(&timesTold, 0);
    atomic_store(&timesBack, 0);
}
