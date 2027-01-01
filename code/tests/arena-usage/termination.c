/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <anomalous.rite/vessel.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

extern void *nyrt_alloc(uint64_t size);

static void normal(void) {
    if (!nyrt_alloc(7) || anomalous_rite_console_write("normal\n") != 7)
        _Exit(91);
}

static void quick(void) {
    if (!nyrt_alloc(19) || anomalous_rite_console_write("quick\n") != 6)
        _Exit(92);
}

int main(void) {
    int mode = getchar();
    if (mode == 'z')
        return 0;
    if (mode == 'f')
        return !nyrt_alloc(262144) || nyrt_alloc(1);
    if (mode == 'b' || mode == 'o') {
        for (int i = 0; i < (mode == 'b' ? 14 : 15); ++i)
            if (anomalous_rite_console_write(".") != 1)
                return 93;
        return 0;
    }
    /* Ny aligns the next allocation to offset 32, without rounding the
     * end of either reservation. No C allocator is linked into this ELF. */
    if (!nyrt_alloc(17) || atexit(normal) || at_quick_exit(quick))
        return 94;
    switch (mode) {
    case 'r': return 0;
    case 'e': exit(-37);
    case 'q': quick_exit(42);
    case 'x': _Exit(65537);
    case 'a': abort();
    default: return 95;
    }
}
