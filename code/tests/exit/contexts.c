/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <limits.h>
#include <stdlib.h>

static unsigned trial, count;

static void record(void) { ++count; }
static void stop(void) { _Exit(INT_MIN); }

int anomalous_main(void) {
    if (trial == 0) {
        for (unsigned i = 0; i < 32; ++i)
            if (atexit(record) || at_quick_exit(record))
                return 99;
        if (!atexit(record) || !at_quick_exit(record))
            return 98;
        _Exit(0);
    }
    if (atexit(record) || at_quick_exit(record))
        return 97;
    switch (trial) {
    case 1: return INT_MAX;
    case 2:
        if (atexit(stop))
            return 96;
        exit(1);
    case 3: quick_exit(-1);
    default: exit(0);
    }
}

/* Zero repeats the call. One ends the test successfully. */
int check_result(int status) {
    static const int expected[] = {0, INT_MAX, INT_MIN, -1, 0};
    static const unsigned recorded[] = {0, 1, 0, 1, 1};
    if (status != expected[trial] || count != recorded[trial])
        return (int)trial + 2;
    count = 0;
    return ++trial == sizeof expected / sizeof *expected;
}
