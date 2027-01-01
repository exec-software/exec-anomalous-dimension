/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <assert.h>
#include <errno.h>
#include <float.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern double guest_strtod(const char *, char **);
extern float guest_strtof(const char *, char **);
extern double guest_atof(const char *);
extern int *guest_anomalous_errno_location(void);
#define guest_error (*guest_anomalous_errno_location())
static unsigned comparisons;

static uint64_t binary64(double value) {
    uint64_t bits;
    memcpy(&bits, &value, sizeof bits);
    return bits;
}

static uint32_t binary32(float value) {
    uint32_t bits;
    memcpy(&bits, &value, sizeof bits);
    return bits;
}

static void check(const char *text) {
    char *end, *actual = NULL;
    errno = guest_error = EDOM;
    uint64_t expected64 = binary64(strtod(text, &end));
    int expected_error = errno;
    uint64_t got64 = binary64(guest_strtod(text, &actual));
    if (got64 != expected64 || actual != end || guest_error != expected_error) {
        fprintf(stderr, "strtod [%.96s] expected %016lx end %td errno %d, got %016lx end %td errno %d\n",
                text, expected64, end - text, expected_error, got64, actual ? actual - text : -1, guest_error);
        exit(1);
    }
    /* Compare atof on representable inputs. Its standard contract does
     * not specify how a range error should be reported. */
    if (expected_error != ERANGE)
        assert(binary64(guest_atof(text)) == expected64);
    if (comparisons % 47 == 0)
        assert(binary64(guest_strtod(text, NULL)) == expected64);

    errno = guest_error = EDOM;
    actual = NULL;
    uint32_t expected32 = binary32(strtof(text, &end));
    expected_error = errno;
    uint32_t got32 = binary32(guest_strtof(text, &actual));
    if (got32 != expected32 || actual != end || guest_error != expected_error) {
        fprintf(stderr, "strtof [%.96s] expected %08x end %td errno %d, got %08x end %td errno %d\n",
                text, expected32, end - text, expected_error, got32, actual ? actual - text : -1, guest_error);
        exit(1);
    }
    if (comparisons % 47 == 0)
        assert(binary32(guest_strtof(text, NULL)) == expected32);
    ++comparisons;
}

static void long_inputs(void) {
    char text[16384];
    /* Preserve a sticky bit far beyond the exact halfway prefix. */
    const char *ties[] = {
        "1.00000000000000011102230246251565404236316680908203125",
        "-1.000000059604644775390625", "0x1.00000000000008", "0x1.000001"
    };
    for (unsigned i = 0; i < sizeof ties / sizeof ties[0]; ++i) {
        size_t n = strlen(ties[i]);
        memcpy(text, ties[i], n);
        memset(text + n, '0', 12000);
        strcpy(text + n + 12000, "!");
        check(text);
        strcpy(text + n + 12000, "1!");
        check(text);
    }
    /* A very long significand and a compensating exponent still encode 1. */
    text[0] = '1';
    memset(text + 1, '0', 12000);
    strcpy(text + 12001, "e-12000!");
    check(text);
    strcpy(text, "0.");
    memset(text + 2, '0', 12000);
    strcpy(text + 12002, "1e12001!");
    check(text);
    strcpy(text, "0x1");
    memset(text + 3, '0', 12000);
    strcpy(text + 12003, "p-48000!");
    check(text);
    /* Exact decimal representations distinguish exact subnormals from
     * inexact ones that round to the same bit pattern. */
    snprintf(text, sizeof text, "%.1074f", DBL_TRUE_MIN);
    check(text);
    strcat(text, "1");
    check(text);
    snprintf(text, sizeof text, "%.149f", (double)FLT_TRUE_MIN);
    check(text);
    strcat(text, "1");
    check(text);
}

/* Use wider formats to print exact decimal values 1, 3, 5 and 7
 * quarter-steps below the first normal. glibc 2.39 loses a quarter-step
 * on some of these inputs. Derive the answer from the distance instead.
 * Only one quarter-step rounds up to normal at unbounded precision. */
static void near_normal(void) {
    char text[1080];
    for (unsigned k = 1; k <= 7; k += 2) {
        unsigned distance = (k + 2) / 4;
        int error = k == 1 ? 0 : ERANGE;
        for (unsigned sign = 0; sign < 2; ++sign) {
            char *end = NULL;
            double f = 0x1p-126 - k * 0x1p-151;
            int n = snprintf(text, sizeof text, "%.151f", sign ? -f : f);
            assert(n == 153 + (int)sign);
            guest_error = 0;
            assert(binary32(guest_strtof(text, &end)) == ((sign << 31) | (0x00800000U - distance)));
            assert(end == text + n && guest_error == error);

            long double d = 0x1p-1022L - k * 0x1p-1076L;
            n = snprintf(text, sizeof text, "%.1076Lf", sign ? -d : d);
            assert(n == 1078 + (int)sign);
            guest_error = 0;
            uint64_t expected = ((uint64_t)sign << 63) | (UINT64_C(0x0010000000000000) - distance);
            assert(binary64(guest_strtod(text, &end)) == expected);
            assert(end == text + n && guest_error == error);
        }
    }
}

static uint64_t sample(void) {
    static uint64_t state = UINT64_C(0x90a4e5fbc76);
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

int main(void) {
    static const char *const edges[] = {
        "", " ", "+", "-", ".", "-.e1", "++1", "\t \n\r\v\f-12.5m", "\xff", "0", "-0", "+.5!",
        "-.0e-9000", "00000000100.", "17e", "17E+", "17e-!", "1.e+9s", "1.2.3", "1,2",
        "0x", "0X.", "0x.p1", "-0xg", "+0X.8", "0x1.2", "0x1p", "-0x1.p-", "0x1.Ap+2kg",
        "inf", "+InFiNiTy!", "infinite", " -Infinit", "iN", "-nan", "nan()", "NaN(tag_42)!",
        "nan(123", "NAN(bad-name)", "nan(42)", "-nan(0Xabcd)", "nan(077)",
        "1e99999999999999999999!", "-1e-99999999999999999999", "0e9999999999999999999",
        "0x1p-99999999999999", "0x1p+99999999999999?", "-0x0.0p99999999999999999",
        "0x1p-149", "-0x1p-150", "0x1.000002p-150", "0x1.fffffep-127", "0x1.ffffffp-127",
        "0x1.fffffep127", "0x1.ffffffp127", "0x1p-1074", "-0x1p-1075", "0x1.0000001p-1075",
        "0x1.ffffffffffffep-1023", "0x1.fffffffffffffp-1023", "0x1.fffffffffffff8p-1023",
        "0x1.fffffffffffffp1023", "-0x1.fffffffffffff8p1023", "2.2250738585072014e-308",
        "4.9406564584124654e-324", "1.7976931348623157e308", "1.7976931348623159e308",
        "3.4028234663852886e38", "1.1754943508222875e-38", "1.401298464324817e-45",
        "9007199254740993", "9007199254740995", "-16777217", "16777219",
        "1.0000000596046447753906250001", "-1.000000178813934326171875"
    };
    for (unsigned i = 0; i < sizeof edges / sizeof edges[0]; ++i)
        check(edges[i]);
    /* 2^-150 + 2^-174 is strictly above the midpoint between zero and
     * the least binary32 subnormal. glibc 2.39 strtof rounds this specific
     * hexadecimal value to zero, so check the exact result independently. */
    for (unsigned sign = 0; sign < 2; ++sign) {
        const char *above = sign ? "-0x1.000001p-150" : "0x1.000001p-150";
        char *end = NULL;
        guest_error = 0;
        assert(binary32(guest_strtof(above, &end)) == ((sign << 31) | 1));
        assert(end == above + strlen(above) && guest_error == ERANGE);
        /* The identical value written in decimal agrees with Linux. */
        char exact[180];
        snprintf(exact, sizeof exact, "%.174f", sign ? -0x1.000001p-150 : 0x1.000001p-150);
        check(exact);
    }
    near_normal();
    long_inputs();
    for (unsigned i = 0; i < 20000; ++i) {
        char text[128];
        uint64_t first = sample(), last = sample();
        const char *sign = i % 3 ? " -" : "+";
        int span = i % 4 < 2 ? 375 : 70;
        int exponent = (int)(sample() % (2 * span)) - span;
        if (i % 2)
            snprintf(text, sizeof text, "%s0x%lx.%016lxp%+d!", sign, first, last, 3 * exponent);
        else
            snprintf(text, sizeof text, "%s%lu.%020lue%+d!", sign, first, last, exponent);
        check(text);
    }
    printf("%u inputs matched Linux for binary32 and binary64, including end pointers and errno.\n", comparisons);
}
