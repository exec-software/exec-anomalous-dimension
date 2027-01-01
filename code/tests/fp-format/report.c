/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <float.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>

static int report(const char *format, ...) {
    va_list args;
    va_start(args, format);
    int count = vfprintf(stdout, format, args);
    va_end(args);
    return count;
}

static int render(char *text, size_t size, const char *format, ...) {
    va_list args;
    va_start(args, format);
    int count = vsnprintf(text, size, format, args);
    va_end(args);
    return count;
}

int main(void) {
    char text[12];
    if (render(text, sizeof text, "%.1074f", DBL_TRUE_MIN) != 1076 || strcmp(text, "0.000000000"))
        return 1;
    if (snprintf(NULL, 0, "%.17g", DBL_MAX) != 23)
        return 2;
    if (printf("binary64 %.17g %.17g %.17g\n", DBL_TRUE_MIN, DBL_MIN, DBL_MAX) < 0)
        return 3;
    if (fprintf(stdout, "round %.0f %.0f %.3g %.6g %010.3f\n", 2.5, 3.5, 99.95, 999999.5, -0.0) < 0)
        return 4;
    /* Exhaust both register classes. Later arguments share the stack. */
    if (report("%d %.1f %u %.2f %s %.3e %d %.4g %zu %g %ld %E %x %G %u %.0f %d %lf %d %.1f\n",
               1, 1.5f, 2u, 0.125, "mix", 0.0625, 3, 1e-7, (size_t)4, 12.25,
               5L, -1e-8, 6u, 1e30, 7u, 9.5, 8, 0.25, 9, -2.75) < 0)
        return 5;
    return printf("limits %08f %F %G\n", __builtin_inf(), -__builtin_inf(), __builtin_nan("")) < 0;
}
