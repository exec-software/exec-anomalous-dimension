/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <limits.h>
#include <stdckdint.h>
#include <stdlib.h>

static_assert(LONG_MAX == LLONG_MAX && ULONG_MAX == ULLONG_MAX);

int *anomalous_errno_location(void) {
    static int error;
    return &error;
}

static unsigned digit(unsigned char c) {
    if (c >= '0' && c <= '9')
        return c - '0';
    if (c >= 'A' && c <= 'Z')
        return c - 'A' + 10;
    if (c >= 'a' && c <= 'z')
        return c - 'a' + 10;
    return 36;
}

struct number {
    unsigned long magnitude;
    bool negative;
};

static struct number parse(const char *text, char **end, int base, unsigned long limit) {
    if (end)
        *end = (char *)text;
    if (base != 0 && (base < 2 || base > 36)) {
        errno = EINVAL;
        return (struct number){0, false};
    }

    const char *p = text;
    while (*p == ' ' || (*p >= '\t' && *p <= '\r'))
        ++p;
    bool negative = *p == '-';
    if (negative || *p == '+')
        ++p;

    /* A bare prefix still converts its leading zero. */
    if (*p == '0') {
        if ((!base || base == 16) && (p[1] == 'X' || p[1] == 'x') && digit(p[2]) < 16) {
            base = 16;
            p += 2;
        } else if ((!base || base == 2) && (p[1] == 'B' || p[1] == 'b') && digit(p[2]) < 2) {
            base = 2;
            p += 2;
        } else if (!base) {
            base = 8;
        }
    }
    unsigned radix = base ? (unsigned)base : 10;
    bool signed_result = limit != ULONG_MAX;
    if (signed_result && negative)
        ++limit;

    const char *first = p;
    unsigned long value = 0;
    unsigned d;
    while ((d = digit(*p)) < radix) {
        ++p;
        if (ckd_mul(&value, value, radix) || ckd_add(&value, value, d) || value > limit) {
            /* Continue to the true end even when the magnitude is too
             * large. Unsigned overflow saturates regardless of sign. */
            errno = ERANGE;
            value = limit;
            negative = signed_result && negative;
            while (digit(*p) < radix)
                ++p;
            break;
        }
    }
    if (end && p != first)
        *end = (char *)p;
    return (struct number){value, negative};
}

static long signed_value(struct number n) {
    /* Keep the cast in range even for the magnitude of LONG_MIN. */
    if (n.negative && n.magnitude)
        return -1 - (long)(n.magnitude - 1);
    return (long)n.magnitude;
}

long strtol(const char *text, char **end, int base) {
    return signed_value(parse(text, end, base, LONG_MAX));
}

unsigned long strtoul(const char *text, char **end, int base) {
    struct number n = parse(text, end, base, ULONG_MAX);
    return n.negative ? 0UL - n.magnitude : n.magnitude;
}

long long strtoll(const char *text, char **end, int base) {
    return strtol(text, end, base);
}

unsigned long long strtoull(const char *text, char **end, int base) {
    return strtoul(text, end, base);
}

int atoi(const char *text) {
    return (int)signed_value(parse(text, NULL, 10, INT_MAX));
}

long atol(const char *text) {
    return strtol(text, NULL, 10);
}

long long atoll(const char *text) {
    return strtol(text, NULL, 10);
}
