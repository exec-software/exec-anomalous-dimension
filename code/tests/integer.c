/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <limits.h>
#include <stdlib.h>

static_assert(INT_MAX == 2147483647 && LONG_MAX == 9223372036854775807LL);
static_assert(LONG_MAX == LLONG_MAX && ULONG_MAX == ULLONG_MAX);

/* Mark the expected end of the subject sequence without counting escapes. */
#define INPUT(prefix, rest) prefix rest, (sizeof(prefix) - 1)
enum { unchanged = -1 };

static bool signed_case(const char *text, size_t used, int base, long value, int error) {
    char *end = NULL;
    errno = unchanged;
    if (strtol(text, &end, base) != value || end != text + used || errno != error)
        return false;
    end = NULL;
    errno = unchanged;
    return strtoll(text, &end, base) == value && end == text + used && errno == error;
}

static bool unsigned_case(const char *text, size_t used, int base, unsigned long value, int error) {
    char *end = NULL;
    errno = unchanged;
    if (strtoul(text, &end, base) != value || end != text + used || errno != error)
        return false;
    end = NULL;
    errno = unchanged;
    return strtoull(text, &end, base) == value && end == text + used && errno == error;
}

int test_integer(void) {
    if (!signed_case(INPUT(" \t\n\v\f\r-0B101", "2"), 0, -5, unchanged) ||
        !unsigned_case(INPUT("+0b1101", "!"), 2, 13, unchanged) ||
        !signed_case(INPUT("0b11", ""), 16, 0xb11, unchanged))
        return 1;
    if (!signed_case(INPUT("077", "89"), 0, 63, unchanged) ||
        !signed_case(INPUT("+0xFf", "g"), 0, 255, unchanged) ||
        !unsigned_case(INPUT("0Xff", " "), 16, 255, unchanged) ||
        !unsigned_case(INPUT("Zz", "_"), 36, 1295, unchanged))
        return 2;
    if (!signed_case(INPUT("", ""), 0, 0, unchanged) ||
        !signed_case(INPUT("", "  -"), 10, 0, unchanged) ||
        !unsigned_case(INPUT("", "\t+z"), 8, 0, unchanged) ||
        !unsigned_case(INPUT("", "--1"), 0, 0, unchanged))
        return 3;
    /* A prefix without a matching digit still has a valid leading zero. */
    if (!signed_case(INPUT("-0", "x"), 0, 0, unchanged) ||
        !signed_case(INPUT("0", "Xg"), 16, 0, unchanged) ||
        !unsigned_case(INPUT("  +0", "b2"), 0, 0, unchanged) ||
        !unsigned_case(INPUT("0", "B"), 2, 0, unchanged))
        return 4;
    if (!signed_case(INPUT("9223372036854775807", ""), 10, LONG_MAX, unchanged) ||
        !signed_case(INPUT("-9223372036854775808", "!"), 10, LONG_MIN, unchanged) ||
        !signed_case(INPUT("-0x8000000000000000", ""), 0, LONG_MIN, unchanged))
        return 5;
    if (!signed_case(INPUT("9223372036854775808", ":"), 10, LONG_MAX, ERANGE) ||
        !signed_case(INPUT("-9223372036854775809", ""), 10, LONG_MIN, ERANGE) ||
        !signed_case(INPUT("-0x8000000000000001abc", "g"), 0, LONG_MIN, ERANGE) ||
        !signed_case(INPUT("99999999999999999999999991", "z"), 10, LONG_MAX, ERANGE))
        return 6;
    if (!unsigned_case(INPUT("18446744073709551615", ""), 10, ULONG_MAX, unchanged) ||
        !unsigned_case(INPUT("-1", "."), 0, ULONG_MAX, unchanged) ||
        !unsigned_case(INPUT("-18446744073709551615", ""), 10, 1, unchanged))
        return 7;
    if (!unsigned_case(INPUT("18446744073709551616", "a"), 10, ULONG_MAX, ERANGE) ||
        !unsigned_case(INPUT("-18446744073709551616000", "!"), 10, ULONG_MAX, ERANGE) ||
        !unsigned_case(INPUT("0x10000000000000000ff", "z"), 0, ULONG_MAX, ERANGE))
        return 8;

    const int invalid[] = {-1, 1, 37};
    for (size_t i = 0; i < sizeof invalid / sizeof invalid[0]; ++i) {
        int base = invalid[i];
        errno = 0;
        if (strtol("10", NULL, base) || errno != EINVAL)
            return 9;
        errno = 0;
        if (strtoll("10", NULL, base) || errno != EINVAL)
            return 10;
        errno = 0;
        if (strtoul("10", NULL, base) || errno != EINVAL)
            return 11;
        errno = 0;
        if (strtoull("10", NULL, base) || errno != EINVAL)
            return 12;
    }
    errno = unchanged;
    if (atoi(" \t-2147483648!") != INT_MIN || atoi("0x10") != 0 ||
        atol("+010") != 10 || atol("9223372036854775807") != LONG_MAX ||
        atoll("-9223372036854775808") != LLONG_MIN || errno != unchanged)
        return 13;
    return 0;
}
