/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * A separate C translation unit forces the C++ caller to exchange actual
 * floating-point arguments and return values through the C ABI.
 */
#include <stdint.h>

float narrow(double value) {
    return (float)value;
}

double widen(float value) {
    return (double)value;
}

float from_integer(int64_t value) {
    return (float)value;
}
