/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <assert.h>
#include <errno.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int guest_snprintf(char *, size_t, const char *, ...);
extern int baseline_snprintf(char *, size_t, const char *, ...);
static int guest_error;
int *anomalous_errno_location(void) { return &guest_error; }
static unsigned comparisons;

static void compare(const char *format, uint64_t bits, size_t room) {
    double value;
    memcpy(&value, &bits, sizeof value);
    char native[1536], guest[1536];
    assert(room <= sizeof native);
    memset(native, '#', sizeof native);
    memset(guest, '#', sizeof guest);
    int expected = snprintf(room ? native : NULL, room, format, value);
    int actual = guest_snprintf(room ? guest : NULL, room, format, value);
    if (actual != expected || memcmp(native, guest, sizeof native)) {
        fprintf(stderr, "format=%s bits=%016lx room=%zu expected=%d [%.*s] got=%d [%.*s]\n",
                format, bits, room, expected, (int)room, native, actual, (int)room, guest);
        exit(1);
    }
    ++comparisons;
}

int main(void) {
    static const char *const formats[] = {
        "%f", "%e", "%g", "%.f", "%.0e", "%.0g", "%.1g", "%.2G", "%.17g",
        "%010.3f", "%012.4E", "%20.8lf", "%.1074F", "%.770e", "%.1000G", "%015G"
    };
    static const uint64_t edges[] = {
        0, 1, 2, 0x000fffffffffffff, 0x0010000000000000, 0x0010000000000001,
        0x3ff0000000000000, 0x3ff0000000000001, 0x7fefffffffffffff,
        0x7ff0000000000000, 0x7ff8000000000001, 0x7ff0000000000001
    };
    for (unsigned i = 0; i < sizeof edges / sizeof edges[0]; ++i)
        for (unsigned j = 0; j < sizeof formats / sizeof formats[0]; ++j)
            for (unsigned sign = 0; sign < 2; ++sign) {
                uint64_t bits = edges[i] | (uint64_t)sign << 63;
                compare(formats[j], bits, 1536);
                compare(formats[j], bits, 0);
                compare(formats[j], bits, 1);
                compare(formats[j], bits, j + 2);
            }
    static const double boundaries[] = {0.5, 1.5, 2.5, 3.5, 0.125, 9.5, 9.75, 99.5, 999999.5,
                                        0.09999, 0.0000999999, 0.00000999999, 0.0001, 1e9};
    for (unsigned i = 0; i < sizeof boundaries / sizeof boundaries[0]; ++i) {
        uint64_t bits;
        memcpy(&bits, &boundaries[i], sizeof bits);
        for (unsigned j = 0; j < sizeof formats / sizeof formats[0]; ++j)
            for (uint64_t neighbor = bits - 1; neighbor <= bits + 1; ++neighbor)
                compare(formats[j], neighbor, 1536);
    }

    /* Vary all 64 bits independently of the field and capacity choices. */
    uint64_t state = 0xc0ffee;
    for (unsigned i = 0; i < 20000; ++i) {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        char format[40];
        unsigned precision = i % 7 ? i % 22 : i % 1100;
        snprintf(format, sizeof format, "[%%%s%u.%u%c]", i % 5 ? "" : "0",
                 i % 55 + 1, precision, "eFgEfG"[i % 6]);
        compare(format, state, i % 3 ? 1536 : i % 31);
    }

    char tiny[4];
    guest_error = 0;
    assert(baseline_snprintf(tiny, sizeof tiny, "%g", 1.5) == -1);
    assert(guest_error == EINVAL && tiny[0] == 0);
    assert(guest_snprintf(tiny, sizeof tiny, "%2147483647.0f", 0.5) == INT_MAX);
    assert(!strcmp(tiny, "   "));
    assert(guest_snprintf(tiny, sizeof tiny, "%.2147483645f", 0.5) == INT_MAX);
    assert(!strcmp(tiny, "0.5"));
    const char *overflows[] = {"%.2147483646f", "%.2147483648g", "a%2147483647e"};
    for (unsigned i = 0; i < sizeof overflows / sizeof overflows[0]; ++i) {
        guest_error = 0;
        assert(guest_snprintf(tiny, sizeof tiny, overflows[i], 1.0) == -1);
        assert(guest_error == EOVERFLOW && tiny[0] == 0);
    }
    const char *invalid[] = {"%.3d", "%zf", "%llg", "%Lf", "%a", "%.*e"};
    for (unsigned i = 0; i < sizeof invalid / sizeof invalid[0]; ++i) {
        guest_error = 0;
        assert(guest_snprintf(tiny, sizeof tiny, invalid[i], 1.0) == -1);
        assert(guest_error == EINVAL && tiny[0] == 0);
    }
    printf("%u binary64 formatting comparisons matched Linux. Length and error checks passed.\n", comparisons);
}
