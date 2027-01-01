/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <math.h>
#include <stdint.h>

static_assert(__FLT_MANT_DIG__ == 24 && __DBL_MANT_DIG__ == 53 && __LDBL_MANT_DIG__ == 64);

enum direction { down, up, toward_zero, nearest_away };

/* All three formats widen exactly to the x87 format. Above the signed
 * conversion limit every representable finite magnitude is already integral.
 * Below it the cast is defined, and both the integer and the remainder are
 * exact. The final conversion needs no additional rounding. */
static long double integral(long double x, enum direction direction) {
    if (!isfinite(x))
        return x + x;
    long double magnitude = __builtin_fabsl(x);
    if (magnitude >= 0x1p63L)
        return x;
    long double whole = (int64_t)magnitude;
    long double fraction = magnitude - whole;
    if (fraction != 0 && ((direction == down && x < 0) ||
                          (direction == up && x > 0) ||
                          (direction == nearest_away && fraction >= 0.5L)))
        whole += 1;
    return __builtin_copysignl(whole, x);
}

/* The sign of zero is deterministic even when the operands compare
 * equal. A single quiet NaN is missing data. A signaling NaN is quieted.
 * Clang uses bit zero of the isfpclass mask for signaling NaNs. */
enum { signaling_nan = 1 };
#define SCALARS(type, suffix) \
    type fabs##suffix(type x) { return __builtin_fabs##suffix(x); } \
    type copysign##suffix(type x, type y) { return __builtin_copysign##suffix(x, y); } \
    type floor##suffix(type x) { return (type)integral(x, down); } \
    type ceil##suffix(type x) { return (type)integral(x, up); } \
    type trunc##suffix(type x) { return (type)integral(x, toward_zero); } \
    type round##suffix(type x) { return (type)integral(x, nearest_away); } \
    type fmin##suffix(type x, type y) { \
        if (__builtin_isfpclass(x, signaling_nan) || __builtin_isfpclass(y, signaling_nan)) return x + y; \
        if (isnan(x)) return y; \
        if (isnan(y)) return x; \
        return x == y ? (signbit(x) ? x : y) : (x < y ? x : y); \
    } \
    type fmax##suffix(type x, type y) { \
        if (__builtin_isfpclass(x, signaling_nan) || __builtin_isfpclass(y, signaling_nan)) return x + y; \
        if (isnan(x)) return y; \
        if (isnan(y)) return x; \
        return x == y ? (signbit(x) ? y : x) : (x > y ? x : y); \
    }

SCALARS(float, f)
SCALARS(double, )
SCALARS(long double, l)

/* Each hardware instruction works in the destination format. Avoid
 * narrowing a wider square root a second time at a rounding boundary. */
float sqrtf(float x) {
    if (x < 0)
        errno = EDOM;
    float result;
    __asm__("sqrtss %1, %0" : "=x"(result) : "x"(x));
    return result;
}

double sqrt(double x) {
    if (x < 0)
        errno = EDOM;
    double result;
    __asm__("sqrtsd %1, %0" : "=x"(result) : "x"(x));
    return result;
}

long double sqrtl(long double x) {
    if (x < 0)
        errno = EDOM;
    long double result;
    __asm__("fsqrt" : "=t"(result) : "0"(x));
    return result;
}
