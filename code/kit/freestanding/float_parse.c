/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * C locale, round to nearest with ties to even. Build the requested
 * encoding directly so strtof never rounds through a binary64 value.
 */
#include <errno.h>
#include <stdint.h>
#include <stdlib.h>

static_assert(sizeof(float) == 4 && __FLT_MANT_DIG__ == 24 && __FLT_MAX_EXP__ == 128);
static_assert(sizeof(double) == 8 && __DBL_MANT_DIG__ == 53 && __DBL_MAX_EXP__ == 1024);

/* Every binary64 rounding breakpoint has fewer than 800 significant
 * decimal digits. After that prefix only nonzero trailing data matters.
 * An 800-digit coefficient needs at most 2658 bits. For decimal orders
 * -324 through 308 the largest denominator, 5^1123, needs 2608 bits.
 * Aligning operands by their top bits and doubling a remainder needs at
 * most one more bit. Hexadecimal needs only 16 significant nibbles. */
enum { decimal_digits = 800, hex_digits = 16, words = 84 };
struct integer {
    uint32_t limb[words];
    int used;
};

static void multiply_add(struct integer *n, uint32_t factor, uint32_t carry) {
    for (int i = 0; i < n->used; ++i) {
        uint64_t v = (uint64_t)n->limb[i] * factor + carry;
        n->limb[i] = (uint32_t)v;
        carry = (uint32_t)(v >> 32);
    }
    if (carry)
        n->limb[n->used++] = carry;
}

static void scale_decimal(struct integer *n, int count) {
    while (count >= 13) {
        multiply_add(n, 1220703125, 0); /* 5^13 fits one limb. */
        count -= 13;
    }
    while (count--)
        multiply_add(n, 5, 0);
}

static void shift_left(struct integer *n, int shift) {
    while (shift >= 31) {
        multiply_add(n, 1u << 31, 0);
        shift -= 31;
    }
    if (shift)
        multiply_add(n, 1u << shift, 0);
}

static int width(const struct integer *n) {
    return 32 * n->used - __builtin_clz(n->limb[n->used - 1]);
}

static int compare(const struct integer *a, const struct integer *b) {
    if (a->used != b->used)
        return a->used - b->used;
    for (int i = a->used - 1; i >= 0; --i)
        if (a->limb[i] != b->limb[i])
            return a->limb[i] > b->limb[i] ? 1 : -1;
    return 0;
}

/* Precondition: a >= b. A negative limb difference wraps into the high
 * half of uint64_t, so its top bit supplies exactly the next borrow. */
static void subtract(struct integer *a, const struct integer *b) {
    uint64_t borrow = 0;
    for (int i = 0; i < a->used; ++i) {
        uint64_t v = (uint64_t)a->limb[i] - borrow - (i < b->used ? b->limb[i] : 0);
        a->limb[i] = (uint32_t)v;
        borrow = v >> 63;
    }
    while (a->used && a->limb[a->used - 1] == 0)
        --a->used;
}

static uint64_t range_error(uint64_t result) {
    errno = ERANGE;
    return result;
}

/* Convert numerator / denominator * 2^power to an unsigned IEEE encoding. */
static uint64_t encode(struct integer *numerator, struct integer *denominator,
                       int power, int fraction_bits, int bias, bool sticky) {
    uint64_t unit = UINT64_C(1) << fraction_bits;
    uint64_t infinity = (2 * bias + 1) * unit;
    int minimum = 1 - bias;
    int shift = width(numerator) - width(denominator);
    if (shift >= 0)
        shift_left(denominator, shift);
    else
        shift_left(numerator, -shift);
    power += shift;
    if (compare(numerator, denominator) < 0) {
        multiply_add(numerator, 2, 0);
        --power;
    }

    /* The ratio is in [1, 2). Subnormal results keep fewer leading
     * bits. Exactly zero iterations still distinguishes a tie at zero. */
    if (power > bias)
        return range_error(infinity);
    int bits = fraction_bits + 1 + (power < minimum ? power - minimum : 0);
    if (bits < 0)
        return range_error(0);
    uint64_t significand = 0;
    while (bits--) {
        significand <<= 1;
        if (compare(numerator, denominator) >= 0) {
            subtract(numerator, denominator);
            ++significand;
        }
        multiply_add(numerator, 2, 0);
    }

    /* The numerator now holds twice the remainder. Tininess is tested
     * after precision rounding with an unbounded exponent. In the final
     * subnormal interval the top quarter would round to the first normal
     * even at that precision. Exact subnormals do not report ERANGE. */
    int halfway = compare(numerator, denominator);
    if (power < minimum && (numerator->used || sticky)) {
        bool tiny = true;
        if (significand == unit - 1 && halfway >= 0) {
            subtract(numerator, denominator);
            multiply_add(numerator, 2, 0);
            tiny = compare(numerator, denominator) < 0;
        }
        if (tiny)
            errno = ERANGE;
    }
    if (halfway > 0 || (halfway == 0 && (sticky || (significand & 1))))
        ++significand;
    /* Adding the leading bit to the biased exponent also propagates
     * rounding carries across normal bins and out of the subnormals. */
    if (power >= minimum)
        significand += (power - minimum) * unit;
    return significand == infinity ? range_error(infinity) : significand;
}

static unsigned digit(char c) {
    if (c >= '0' && c <= '9')
        return c - '0';
    if ((c | 32) >= 'a' && (c | 32) <= 'f')
        return (c | 32) - 'a' + 10;
    return 16;
}

static bool starts_with(const char *p, const char *lower) {
    while (*lower)
        if ((*p++ | 32) != *lower++)
            return false;
    return true;
}

static uint64_t nan_payload(const char **cursor) {
    const char *p = *cursor;
    if (*p != '(')
        return 0;
    const char *tag = ++p;
    while ((*p >= '0' && *p <= '9') || ((*p | 32) >= 'a' && (*p | 32) <= 'z') || *p == '_')
        ++p;
    if (*p != ')')
        return 0;
    *cursor = p + 1;
    if (!(*tag >= '0' && *tag <= '9'))
        return 0;
    int base = *tag != '0' ? 10 : (tag[1] | 32) == 'x' ? 16 : 8;
    char *end;
    uint64_t payload = strtoull(tag, &end, base);
    return end == p ? payload : 0;
}

/* Do not consume the marker or sign unless a decimal digit follows.
 * Saturate only beyond any possible displacement in an x86-64 string. */
static long exponent(const char **cursor) {
    const char *p = *cursor + 1;
    bool negative = *p == '-';
    if (negative || *p == '+')
        ++p;
    if (digit(*p) >= 10)
        return 0;
    long value = 0;
    do {
        if (value < (1L << 59))
            value = value * 10 + (*p - '0');
        ++p;
    } while (digit(*p) < 10);
    *cursor = p;
    return negative ? -value : value;
}

static uint64_t parse(const char *text, char **end, int fraction_bits, int bias) {
    if (end)
        *end = (char *)text;
    const char *p = text;
    while (*p == ' ' || (*p >= '\t' && *p <= '\r'))
        ++p;
    bool negative = *p == '-';
    if (negative || *p == '+')
        ++p;
    uint64_t unit = UINT64_C(1) << fraction_bits;
    uint64_t infinity = (2 * bias + 1) * unit;
    uint64_t sign = negative ? infinity + unit : 0;
    if (starts_with(p, "inf")) {
        p += 3;
        if (starts_with(p, "inity"))
            p += 5;
        if (end)
            *end = (char *)p;
        return sign | infinity;
    }
    if (starts_with(p, "nan")) {
        p += 3;
        uint64_t payload = nan_payload(&p);
        if (end)
            *end = (char *)p;
        return sign | infinity | (unit >> 1) | (payload & (unit - 1));
    }

    /* A malformed hexadecimal prefix still converts its initial zero. */
    bool hex = p[0] == '0' && (p[1] | 32) == 'x' && digit(p[p[2] == '.' ? 3 : 2]) < 16;
    if (hex)
        p += 2;
    unsigned radix = hex ? 16 : 10;
    int limit = hex ? hex_digits : decimal_digits;
    struct integer numerator = {.used = 0};
    long scale = 0;
    int kept = 0;
    bool point = false, any = false, sticky = false;
    for (;; ++p) {
        if (*p == '.' && !point) {
            point = true;
            continue;
        }
        unsigned d = digit(*p);
        if (d >= radix)
            break;
        any = true;
        if (kept < limit) {
            if (point)
                --scale;
            if (kept || d) {
                multiply_add(&numerator, radix, d);
                ++kept;
            }
        } else {
            if (!point)
                ++scale;
            sticky |= d != 0;
        }
    }
    if (!any)
        return 0;
    if (hex)
        scale *= 4;
    if ((*p | 32) == (hex ? 'p' : 'e'))
        scale += exponent(&p);
    if (end)
        *end = (char *)p;
    if (!kept)
        return sign;

    struct integer denominator = {.limb = {1}, .used = 1};
    if (hex) {
        if (scale > 1023)
            return range_error(sign | infinity);
        if (scale < -1075 - 4 * hex_digits)
            return range_error(sign);
    } else {
        long order = kept - 1 + scale;
        if (order > 308)
            return range_error(sign | infinity);
        if (order < -324)
            return range_error(sign);
        if (scale < 0)
            scale_decimal(&denominator, (int)-scale);
        else
            scale_decimal(&numerator, (int)scale);
    }
    return sign | encode(&numerator, &denominator, (int)scale, fraction_bits, bias, sticky);
}

double strtod(const char *text, char **end) {
    uint64_t bits = parse(text, end, 52, 1023);
    double value;
    __builtin_memcpy(&value, &bits, sizeof value);
    return value;
}

float strtof(const char *text, char **end) {
    uint32_t bits = (uint32_t)parse(text, end, 23, 127);
    float value;
    __builtin_memcpy(&value, &bits, sizeof value);
    return value;
}

double atof(const char *text) {
    return strtod(text, NULL);
}
