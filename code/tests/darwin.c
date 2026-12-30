/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * The kit checks this freestanding consumer. Anomalous supplies the entry,
 * links the Darwin dimension and treats either ordinary return as a failure.
 */
#include <interop/darwin/open.h>

_Static_assert(sizeof(int) == 4 && sizeof(long) == 8 && sizeof(void *) == 8,
               "expected Darwin LP64");
_Static_assert(_Generic(&write, long (*)(int, const void *, unsigned long): 1, default: 0),
               "wrong write prototype");
_Static_assert(_Generic(&__error, int *(*)(void): 1, default: 0), "wrong __error prototype");
_Static_assert(_Generic(&_exit, void (*)(int): 1, default: 0), "wrong _exit prototype");

/* A returning _exit would make this non-void function fall through. */
int darwin_consumer(void) {
    static const char message[] = "anomalous\n";
    int *slot = __error();
    /* Keep each signed result visible in the guest frame at the next call. */
    volatile long result = 0;
    if (*slot != 0 || (result = write(-1, message, sizeof message - 1)) != -1 ||
        __error() != slot || *slot != 9) {
        return 1;
    }
    if ((result = write(1, message, sizeof message - 1)) != 10 || __error() != slot || *slot != 9) {
        return 2;
    }
    _exit(0);
}
