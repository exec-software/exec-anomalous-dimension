/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <limits.h>
#include <setjmp.h>
#include <stdio.h>

#ifndef setjmp
#error setjmp must be a macro
#endif

int nested(jmp_buf outer, int status);
int check_registers(jmp_buf env);

/* Resume the inner C++ caller before it jumps back into repeated. */
void jump_from_c(jmp_buf inner) {
    longjmp(inner, -17);
}

static int repeated(void) {
    jmp_buf outer;
    volatile unsigned phase = 0;
    /* Keep one invocation of setjmp live through all five returns. */
    switch (setjmp(outer)) {
    case 0:
        if (phase != 0) return 10;
        phase = 1;
        return nested(outer, 0);
    case 1:
        if (phase != 1) return 11;
        phase = 2;
        return nested(outer, -37);
    case -37:
        if (phase != 2) return 12;
        phase = 3;
        return nested(outer, INT_MIN);
    case INT_MIN:
        if (phase != 3) return 13;
        phase = 4;
        return nested(outer, 65537);
    case 65537:
        if (phase != 4) return 14;
        phase = 5;
        return nested(outer, INT_MAX);
    case INT_MAX:
        return phase == 5 ? 0 : 15;
    default:
        return 16;
    }
}

int main(void) {
    jmp_buf registers;
    if (check_registers(registers)) return 1;
    int result = repeated();
    if (result) return result;
    return puts("Five nested jumps preserved the C and C++ frames.") < 0;
}
