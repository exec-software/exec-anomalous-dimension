// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <limits.h>
#include <ctime>

static volatile double x = 1.25;
static volatile long double wide = 1.0L;
static volatile float y = 0.75f;

extern "C" int calculations() {
    if (x * y != 0.9375 || y / 2.0f != 0.375f)
        return 21;
    // The low bit survives only with extended precision.
    if ((wide + 0x1p-63L) - wide != 0x1p-63L)
        return 22;
    if (std::difftime(LONG_MAX, LONG_MAX - 1) != 1.0 ||
        std::difftime(LONG_MIN, LONG_MIN + 1) != -1.0 ||
        std::difftime(LONG_MAX, LONG_MIN) != 0x1p64 ||
        std::difftime(LONG_MIN, LONG_MAX) != -0x1p64)
        return 23;
    return 0;
}
