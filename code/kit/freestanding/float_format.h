/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Private to the floating-point build of stdio.c. All arithmetic after
 * extracting the binary64 bits is integral and rounds to nearest, ties even.
 */
static_assert(sizeof(double) == 8 && __DBL_MANT_DIG__ == 53 && __DBL_MAX_EXP__ == 1024);

/* An exact finite value is an integer coefficient times a power of ten.
 * The longest coefficient is below 2^53 * 5^1074 < 10^768. At the other
 * extreme the integer part has at most 309 digits. */
enum { fp_base = 1000000000, fp_words = (768 + 8) / 9 };
struct fp_decimal {
    uint32_t word[fp_words]; /* Least significant group first. */
    int digits, significant, exponent;
};

static const uint32_t fp_power[] = {1, 10, 100, 1000, 10000, 100000, 1000000, 10000000, 100000000};

static unsigned fp_digit(const struct fp_decimal *d, int index) {
    int position = d->digits - 1 - index;
    return d->word[position / 9] / fp_power[position % 9] % 10;
}

static void fp_decode(struct fp_decimal *d, uint64_t fraction, int biased) {
    uint64_t mantissa = fraction | (biased ? UINT64_C(1) << 52 : 0);
    if (!mantissa) {
        d->digits = d->significant = d->exponent = 0;
        return;
    }
    int binary = (biased ? biased : 1) - 1023 - 52;
    int used = 0;
    do {
        d->word[used++] = mantissa % fp_base;
        mantissa /= fp_base;
    } while (mantissa);
    /* Replace 2^-k by 5^k * 10^-k. Both chunk factors fit in one word,
     * so the product plus its carry always fits in 64 bits. */
    int remaining = binary < 0 ? -binary : binary;
    while (remaining) {
        unsigned factor;
        if (binary < 0 && remaining >= 12) {
            factor = 244140625; /* 5^12 */
            remaining -= 12;
        } else if (binary > 0 && remaining >= 29) {
            factor = 1U << 29;
            remaining -= 29;
        } else {
            factor = binary < 0 ? 5 : 2;
            --remaining;
        }
        uint64_t carry = 0;
        for (int i = 0; i < used; ++i) {
            uint64_t product = (uint64_t)d->word[i] * factor + carry;
            d->word[i] = product % fp_base;
            carry = product / fp_base;
        }
        if (carry)
            d->word[used++] = (uint32_t)carry;
    }
    d->digits = (used - 1) * 9;
    for (uint32_t top = d->word[used - 1]; top; top /= 10)
        ++d->digits;
    d->exponent = d->digits - 1 + (binary < 0 ? binary : 0);
    d->significant = d->digits;
    while (fp_digit(d, d->significant - 1) == 0)
        --d->significant;
}

/* Round once, before deciding between decimal and scientific notation.
 * Dropping trailing nines implements the carry without moving the limbs. */
static void fp_round(struct fp_decimal *d, int64_t keep) {
    if (keep >= d->significant)
        return;
    int cut = keep > 0 ? (int)keep : 0;
    unsigned next = keep < 0 ? 0 : fp_digit(d, cut);
    if (next > 5 || (next == 5 && (cut + 1 < d->significant || (cut && fp_digit(d, cut - 1) % 2)))) {
        while (cut && fp_digit(d, cut - 1) == 9)
            --cut;
        if (!cut) {
            d->word[0] = 1;
            d->digits = d->significant = 1;
            ++d->exponent;
            return;
        }
        int position = d->digits - cut;
        d->word[position / 9] += fp_power[position % 9];
    } else {
        while (cut && fp_digit(d, cut - 1) == 0)
            --cut;
        if (!cut)
            d->exponent = 0;
    }
    d->significant = cut;
}

struct fp_output {
    char *text;
    size_t room, count;
};

static void fp_fill(struct fp_output *out, char ch, size_t n) {
    if (n && out->count < out->room) {
        size_t fit = out->room - out->count;
        memset(out->text + out->count, ch, n < fit ? n : fit);
    }
    out->count += n;
}

static void fp_write_digits(struct fp_output *out, const struct fp_decimal *d, int start, size_t n) {
    /* Only significant digits need individual writes. Count long padding
     * runs in constant time when a sizing call or a short buffer truncates. */
    while (n && start < d->significant) {
        char ch = start < 0 ? '0' : (char)('0' + fp_digit(d, start));
        fp_fill(out, ch, 1);
        ++start;
        --n;
    }
    fp_fill(out, '0', n);
}

static size_t fp_format(char *text, size_t room, size_t count, double value,
                        char field, size_t precision, size_t width, bool zero) {
    uint64_t bits;
    __builtin_memcpy(&bits, &value, sizeof bits);
    bool negative = bits >> 63;
    int biased = (int)((bits >> 52) & 2047);
    uint64_t fraction = bits & ((UINT64_C(1) << 52) - 1);
    bool upper = field >= 'A' && field <= 'Z';
    if (upper)
        field += 'a' - 'A';
    struct fp_output out = {text, room, count};
    if (biased == 2047) {
        const char *word = fraction ? (upper ? "NAN" : "nan") : (upper ? "INF" : "inf");
        size_t length = 3 + negative;
        if (width > length)
            fp_fill(&out, ' ', width - length);
        if (negative)
            fp_fill(&out, '-', 1);
        for (int i = 0; i < 3; ++i)
            fp_fill(&out, word[i], 1);
        return out.count;
    }

    struct fp_decimal d;
    fp_decode(&d, fraction, biased);
    if (field == 'g' && !precision)
        precision = 1;
    int64_t keep = (int64_t)precision;
    if (field == 'e')
        ++keep;
    if (field == 'f')
        keep += d.exponent + 1;
    fp_round(&d, keep);
    bool scientific = field == 'e' || (field == 'g' && (d.exponent < -4 || d.exponent >= (int64_t)precision));
    int point = scientific ? 1 : d.exponent + 1;
    int before = point > 1 ? point : 1;
    if (field == 'g')
        precision = d.significant > point ? (size_t)(d.significant - point) : 0;
    int exponent = d.exponent < 0 ? -d.exponent : d.exponent;
    size_t length = negative + before + (precision != 0) + precision;
    if (scientific)
        length += exponent < 100 ? 4 : 5;
    size_t padding = width > length ? width - length : 0;
    if (!zero)
        fp_fill(&out, ' ', padding);
    if (negative)
        fp_fill(&out, '-', 1);
    if (zero)
        fp_fill(&out, '0', padding);
    fp_write_digits(&out, &d, point - before, before);
    if (precision) {
        fp_fill(&out, '.', 1);
        fp_write_digits(&out, &d, point, precision);
    }
    if (scientific) {
        fp_fill(&out, upper ? 'E' : 'e', 1);
        fp_fill(&out, d.exponent < 0 ? '-' : '+', 1);
        if (exponent >= 100)
            fp_fill(&out, '0' + exponent / 100, 1);
        fp_fill(&out, '0' + exponent / 10 % 10, 1);
        fp_fill(&out, '0' + exponent % 10, 1);
    }
    return out.count;
}
