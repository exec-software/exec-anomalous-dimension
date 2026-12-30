/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <math.h>

int classify(void) {
    volatile float values[] = {NAN, -INFINITY, 0x1p-149f, -0.0f, 4.0f};
    int i = 0;
    if (!isnan(values[i++]) || !isinf(values[i++]) || fpclassify(values[i++]) != FP_SUBNORMAL ||
        !signbit(values[i++]) || !isnormal(values[i++]) || i != 5)
        return 1;
    if (isfinite(values[0]) || isfinite(values[1]) || !isfinite(values[2]) ||
        fpclassify(values[0]) != FP_NAN || fpclassify(values[1]) != FP_INFINITE ||
        fpclassify(values[3]) != FP_ZERO || fpclassify(values[4]) != FP_NORMAL)
        return 2;
    if (isless(values[0], 0.0) || !isunordered(values[0], 0.0) ||
        !islessgreater(values[1], values[2]) || !islessequal(values[3], 0.0L) ||
        !isgreater(values[4], values[3]) || !isgreaterequal(values[4], 4.0))
        return 3;
    errno = 0;
    if (!isnan(sqrt(-1.0)) || errno != EDOM)
        return 4;
    errno = 0;
    if (!isnan(sqrtf(-INFINITY)) || errno != EDOM)
        return 5;
    errno = 0;
    if (!isnan(sqrtl(-1.0L)) || errno != EDOM)
        return 6;
    errno = 0;
    if (!signbit(sqrtf(values[3])) || sqrt(HUGE_VAL) != HUGE_VAL ||
        sqrtl(HUGE_VALL) != HUGE_VALL || !isnan(sqrtf(values[0])) || errno)
        return 7;
#ifdef __ANOMALOUS__
    /* Tied zeros have a deterministic choice in the console runtime. */
    if (!signbit(fminf(-0.f, 0.f)) || !signbit(fmin(0., -0.)) || !signbit(fminl(-0.L, 0.L)) ||
        signbit(fmaxf(0.f, -0.f)) || signbit(fmax(-0., 0.)) || signbit(fmaxl(0.L, -0.L)))
        return 8;
#endif
    return 0;
}
