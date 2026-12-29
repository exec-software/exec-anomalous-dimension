/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

/* Exercise the va_list entry directly, including malformed formats that a
 * compiler's hosted format checker would reject before reaching the kit. */
static int format_into(char *out, size_t size, const char *format, ...) {
    va_list args;
    va_start(args, format);
    int result = vsnprintf(out, size, format, args);
    va_end(args);
    return result;
}

int test_stdio(void) {
    char text[128];
    const char expected[] = "  V/     7/-0003/001B/badc/%%/NY";
    for (size_t capacity = 0; capacity <= sizeof expected + 1; ++capacity) {
        memset(text, '!', sizeof text);
        int count = snprintf(text + 1, capacity, "%3c/%6u/%05d/%04X/%x/%%%%/%s",
                             'V', 7u, -3, 27u, 0xbadcu, "NY");
        if (count != (int)sizeof expected - 1 || text[0] != '!')
            return 1;
        if (capacity) {
            size_t saved = capacity < sizeof expected ? capacity - 1 : sizeof expected - 1;
            if (memcmp(text + 1, expected, saved) || text[1 + saved] || text[2 + saved] != '!')
                return 2;
        } else if (text[1] != '!')
            return 3;
    }
    if (snprintf(NULL, 0, "A%04X:%c", 16u, 'Z') != 7 ||
            format_into(NULL, 0, "") || format_into(text, sizeof text, "") || text[0])
        return 4;
    if (snprintf(text, sizeof text, "%c%c%c", 'a', 0, 'b') != 3 ||
            memcmp(text, "a\0b\0", 4))
        return 5;
    const char integers[] = "-2147483648/0/4294967295/0/FFFFFFFF";
    if (snprintf(text, sizeof text, "%i/%d/%u/%x/%X", INT_MIN, 0, UINT_MAX, 0u, UINT_MAX) !=
            (int)sizeof integers - 1 || strcmp(text, integers))
        return 6;
    const char limits[] = "-9223372036854775808 18446744073709551615 ffffffffffffffff";
    if (snprintf(text, sizeof text, "%ld %lu %lx", LONG_MIN, ULONG_MAX, ULONG_MAX) !=
            (int)sizeof limits - 1 || strcmp(text, limits))
        return 7;
    if (snprintf(text, sizeof text, "%lld %llu %llx", LLONG_MIN, ULLONG_MAX, ULLONG_MAX) !=
            (int)sizeof limits - 1 || strcmp(text, limits))
        return 8;
    if (snprintf(text, sizeof text, "%zd %zu %zx", PTRDIFF_MIN, SIZE_MAX, SIZE_MAX) !=
            (int)sizeof limits - 1 || strcmp(text, limits))
        return 9;
    if (format_into(text, sizeof text, "%s %5s %4c %4d %01d %2i",
                    "", "xy", 'Z', -3, -5, 123) != 23 ||
            strcmp(text, "    xy    Z   -3 -5 123"))
        return 10;
    /* A sizing query or a tiny destination must not loop over absent
     * padding. The count returned by a successful call fits in int. */
    if (format_into(text, 4, "%02147483647u", 1u) != INT_MAX || strcmp(text, "000") ||
            format_into(NULL, 0, "%2147483647d!", 0) != EOF || errno != EOVERFLOW ||
            format_into(NULL, 0, "%2147483648u", 0u) != EOF || errno != EOVERFLOW)
        return 11;
    const char *unsupported[] = {
        "%", "%l", "%ll", "%z", "%q", "%f", "%p", "%lc", "%ls", "%0s",
        "%*d", "%.2s", "%+d", "%-d", "%#x", "%llld", "%zld", "%2%"
    };
    for (size_t i = 0; i < sizeof unsupported / sizeof *unsupported; ++i) {
        text[0] = '!';
        if (format_into(text, sizeof text, unsupported[i]) != EOF || errno != EINVAL || text[0])
            return 12;
    }
    int untouched = 42;
    if (format_into(text, 2, "prefix%n", &untouched) != EOF || text[0] || untouched != 42)
        return 13;
    return 0;
}
