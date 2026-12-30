/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdio.h>
#include <stdlib.h>

static void normal(void) { puts("C cleanup"); }

static void quick(void) {
    puts("C quick");
    fflush(stdout);
}

int register_handlers(void) {
    return atexit(normal) || at_quick_exit(quick);
}
