// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <csetjmp>

extern "C" void jump_from_c(std::jmp_buf inner);

// No automatic object with a nontrivial destructor is bypassed.
extern "C" int nested(std::jmp_buf outer, int status) {
    std::jmp_buf inner;
    volatile int cookie = 0;
    switch (setjmp(inner)) {
    case 0:
        cookie = 42;
        jump_from_c(inner);
        return 20;
    case -17:
        if (cookie != 42) return 21;
        std::longjmp(outer, status);
    default:
        return 22;
    }
}
