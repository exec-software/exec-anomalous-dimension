/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Call Linux libm and the exact freestanding ELF code in the same process.
 * Keep their errno cells separate. Compare only the ten meaningful bytes
 * of an x87 result. NaN payload propagation is implementation-defined.
 */
#include <errno.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int guest_errno;
int *guest_anomalous_errno_location(void) { return &guest_errno; }

#define COMPARE(name, ...) do { \
    errno = guest_errno = 0; \
    __typeof__(x) expected = name(__VA_ARGS__); \
    int error = errno; \
    __typeof__(x) actual = guest_##name(__VA_ARGS__); \
    if (error != guest_errno || (memcmp(&expected, &actual, bytes) && \
            !(isnan(expected) && isnan(actual)))) { \
        fprintf(stderr, #name "(%La, %La) expected %La errno %d, got %La errno %d\\n", \
                (long double)x, (long double)y, (long double)expected, error, \
                (long double)actual, guest_errno); \
        exit(1); \
    } \
} while (0)

#define ORACLE(type, suffix, width) \
    extern type guest_fabs##suffix(type); \
    extern type guest_copysign##suffix(type, type); \
    extern type guest_floor##suffix(type); \
    extern type guest_ceil##suffix(type); \
    extern type guest_trunc##suffix(type); \
    extern type guest_round##suffix(type); \
    extern type guest_sqrt##suffix(type); \
    extern type guest_fmin##suffix(type, type); \
    extern type guest_fmax##suffix(type, type); \
    static void compare##suffix(type x, type y) { \
        const size_t bytes = width; \
        COMPARE(fabs##suffix, x); \
        COMPARE(copysign##suffix, x, y); \
        COMPARE(floor##suffix, x); \
        COMPARE(ceil##suffix, x); \
        COMPARE(trunc##suffix, x); \
        COMPARE(round##suffix, x); \
        COMPARE(sqrt##suffix, x); \
        if (x != 0 || y != 0 || !!signbit(x) == !!signbit(y)) { \
            COMPARE(fmin##suffix, x, y); \
            COMPARE(fmax##suffix, x, y); \
        } \
    }
ORACLE(float, f, 4)
ORACLE(double, , 8)
ORACLE(long double, l, 10)

static uint64_t next(void) {
    static uint64_t state = 0x4dd098c6cc71d92bULL;
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

int main(void) {
    /* Include neighbors of the halfway point, the integer conversion
     * cutoff, and the normal/subnormal boundary of each format. */
    const long double edge[] = {
        0, -0.0L, 0.5L, 1.5L, 2.5L, 0x1.fffffffffffffffep-2L,
        0x1.0000000000000002p-1L, 0x1.fffffffffffffffep62L, 0x1p63L,
        0x1p-149L, 0x1p-126L, 0x1p-1074L, 0x1p-1022L,
        0x1p-16445L, 0x1p-16382L, __LDBL_MAX__, INFINITY, NAN
    };
    for (size_t i = 0; i < sizeof edge / sizeof edge[0]; ++i) {
        for (size_t j = 0; j < sizeof edge / sizeof edge[0]; ++j) {
            comparel(edge[i], -edge[j]);
            comparel(-edge[i], edge[j]);
            if ((!isfinite(edge[i]) || edge[i] <= __DBL_MAX__) &&
                (!isfinite(edge[j]) || edge[j] <= __DBL_MAX__)) {
                compare((double)edge[i], -(double)edge[j]);
                compare(-(double)edge[i], (double)edge[j]);
            }
            if ((!isfinite(edge[i]) || edge[i] <= __FLT_MAX__) &&
                (!isfinite(edge[j]) || edge[j] <= __FLT_MAX__)) {
                comparef((float)edge[i], -(float)edge[j]);
                comparef(-(float)edge[i], (float)edge[j]);
            }
        }
    }
    for (unsigned i = 0; i < 50000; ++i) {
        uint64_t a = next(), b = next();
        float f, g;
        double d, e;
        memcpy(&f, &a, sizeof f);
        memcpy(&g, &b, sizeof g);
        memcpy(&d, &a, sizeof d);
        memcpy(&e, &b, sizeof e);
        comparef(f, g);
        compare(d, e);
        comparel(ldexpl((long double)(int64_t)a, (int)(b % 32768) - 16448),
                 ldexpl((long double)(int64_t)b, (int)(a % 32768) - 16448));
    }
    puts("27 scalar functions matched Linux libm on edge cases and 150000 sampled pairs.");
}
