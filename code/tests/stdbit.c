/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdbit.h>

static_assert(__STDC_VERSION_STDBIT_H__ == 202311L);
static_assert(__STDC_ENDIAN_NATIVE__ == __STDC_ENDIAN_LITTLE__);
static_assert(__STDC_ENDIAN_LITTLE__ != __STDC_ENDIAN_BIG__);
static_assert(_Generic(stdc_has_single_bit(1u), bool: 1, default: 0));
static_assert(_Generic(stdc_count_ones((uint8_t)1), unsigned int: 1, default: 0));

/* Reference each bit position directly. In particular an absent bit
 * has index zero and a one-byte ceiling may overflow the result type. */
static int check_byte(uint8_t value) {
    unsigned int first_low[2] = {0, 0};
    unsigned int first_high[2] = {0, 0};
    unsigned int ones = 0;
    for (unsigned int i = 0; i < 8; ++i) {
        unsigned int bit = (value >> i) & 1u;
        if (!first_low[bit])
            first_low[bit] = i + 1;
        first_high[bit] = 8 - i;
        ones += bit;
    }
    unsigned int width = first_high[1] ? 9 - first_high[1] : 0;
    unsigned int floor = width ? 1u << (width - 1u) : 0u;
    unsigned int ceil = 1;
    while (ceil < value)
        ceil *= 2;
    return stdc_first_leading_zero(value) == first_high[0] &&
           stdc_first_leading_one(value) == first_high[1] &&
           stdc_first_trailing_zero(value) == first_low[0] &&
           stdc_first_trailing_one(value) == first_low[1] &&
           stdc_leading_zeros(value) == 8 - width &&
           stdc_leading_ones(value) == (first_high[0] ? first_high[0] - 1 : 8) &&
           stdc_trailing_zeros(value) == (first_low[1] ? first_low[1] - 1 : 8) &&
           stdc_trailing_ones(value) == (first_low[0] ? first_low[0] - 1 : 8) &&
           stdc_count_ones(value) == ones && stdc_count_zeros(value) == 8 - ones &&
           stdc_has_single_bit(value) == (ones == 1) &&
           stdc_bit_width(value) == width && stdc_bit_floor(value) == floor &&
           stdc_bit_ceil(value) == (uint8_t)ceil;
}

#define CHECK_WIDTH(type, width)                                                           \
    do {                                                                                   \
        static_assert(_Generic(stdc_bit_floor((type)3), type: 1, default: 0));             \
        static_assert(_Generic(stdc_bit_ceil((type)3), type: 1, default: 0));              \
        volatile type high = (type)((type)1 << (width - 1));                               \
        volatile type full = (type)~(type)0;                                               \
        if (stdc_bit_width(high) != width || stdc_trailing_zeros(high) != width - 1 ||     \
            stdc_bit_ceil(high) != high || stdc_bit_ceil(full) != 0 ||                     \
            stdc_bit_floor(full) != high || stdc_count_ones(full) != width ||              \
            stdc_leading_ones(full) != width || stdc_first_trailing_zero(full) ||          \
            stdc_leading_zeros((type)0) != width || stdc_trailing_zeros((type)0) != width) \
            return 2;                                                                      \
    } while (0)

int test_stdbit(void) {
    for (size_t i = 0; i <= UINT8_MAX; ++i) {
        if (!check_byte((uint8_t)i))
            return 1;
    }
    CHECK_WIDTH(unsigned char, 8);
    CHECK_WIDTH(unsigned short, 16);
    CHECK_WIDTH(unsigned int, 32);
    CHECK_WIDTH(unsigned long, 64);
    CHECK_WIDTH(unsigned long long, 64);
    CHECK_WIDTH(__uint128_t, 128);
    CHECK_WIDTH(unsigned _BitInt(8), 8);
    CHECK_WIDTH(unsigned _BitInt(16), 16);
    CHECK_WIDTH(unsigned _BitInt(32), 32);
    CHECK_WIDTH(unsigned _BitInt(64), 64);
    CHECK_WIDTH(unsigned _BitInt(128), 128);

    unsigned int (*count)(unsigned char) = &stdc_count_ones_uc;
    if (count(0xf0) != 4 || stdc_bit_floor_us(511) != 256 || stdc_first_leading_one_ui(1) != 32 ||
        stdc_trailing_zeros_ul(0) != 64 || stdc_bit_ceil_ull(1ull << 63) != 1ull << 63)
        return 3;
    volatile uint_least16_t next = 5;
    if (stdc_bit_ceil(next++) != 8 || next != 6 || stdc_bit_floor(next++) != 4 || next != 7 ||
        stdc_first_leading_one(next++) != 14 || next != 8 || !stdc_has_single_bit(next++) || next != 9)
        return 4;
    struct { unsigned int tag : 8; } bits = {9};
    if (stdc_bit_floor(bits.tag) != 8 || stdc_bit_ceil(bits.tag) != 16)
        return 5;
    return 0;
}
