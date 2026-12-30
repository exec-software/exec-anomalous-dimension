/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdio.h>
#include <stdlib.h>

static int steps;
static void (*volatile leave)(int);

/* Each list is full when termination begins. Registering one more handler
 * from the first callback must run it before the 30 pending increments. */
static void begin(void) { steps = 1; }
static void increment(void) { ++steps; }
static void stop(void) { _Exit(EXIT_SUCCESS); }

static void add_normal(void) {
    if (atexit(begin))
        _Exit(90);
}

static void add_quick(void) {
    if (at_quick_exit(begin))
        _Exit(91);
}

static void report(const char *name) {
    if (steps != 31 || puts(name) == EOF || fflush(stdout))
        _Exit(92);
}

static void normal(void) { report("C normal"); }
static void quick(void) { report("C quick"); }

/* Keep real caller frames live at exit, even in an optimized build. */
static __attribute__((noinline)) int nested(int depth) {
    volatile int saved = depth;
    if (depth)
        return nested(depth - 1) + saved;
    leave(-37);
    return 93;
}

int main(void) {
    if (steps || leave || atexit(normal) || at_quick_exit(quick))
        return 94;
    for (int n = 0; n < 30; ++n)
        if (atexit(increment) || at_quick_exit(increment))
            return 95;
    int mode = getchar();
    if (atexit(mode == 'z' ? stop : add_normal) || at_quick_exit(add_quick))
        return 96;

    switch (mode) {
    case 'r': return EXIT_SUCCESS;
    case 'z': return EXIT_FAILURE; /* stop must replace this status with zero. */
    case 'e':
        leave = exit;
        return nested(8);
    case 'q': quick_exit(42);
    case 'x': _Exit(65537);
    case 'a': abort();
    default: return EXIT_FAILURE;
    }
}
