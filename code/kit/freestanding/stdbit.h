/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 * C23 bit and byte utilities for the x86-64 vessel.
 */
#ifndef ANOMALOUS_FREESTANDING_STDBIT_H
#define ANOMALOUS_FREESTANDING_STDBIT_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#define __STDC_VERSION_STDBIT_H__ 202311L
#define __STDC_ENDIAN_LITTLE__ __ORDER_LITTLE_ENDIAN__
#define __STDC_ENDIAN_BIG__ __ORDER_BIG_ENDIAN__
#define __STDC_ENDIAN_NATIVE__ __BYTE_ORDER__

/* Clang 18's count builtins stop at unsigned long long. Splitting the
 * extended type also keeps the zero argument away from clz and ctz.
 * Inlining removes the high-half path for every standard unsigned type. */
static inline unsigned int __anomalous_bit_width(__uint128_t value) {
    uint64_t high = (uint64_t)(value >> 64);
    if (high)
        return 128u - (unsigned int)__builtin_clzll(high);
    return value ? 64u - (unsigned int)__builtin_clzll((uint64_t)value) : 0u;
}

static inline unsigned int __anomalous_trailing_zeros(__uint128_t value, unsigned int width) {
    uint64_t low = (uint64_t)value;
    if (low)
        return (unsigned int)__builtin_ctzll(low);
    return value ? 64u + (unsigned int)__builtin_ctzll((uint64_t)(value >> 64)) : width;
}

static inline unsigned int __anomalous_count_ones(__uint128_t value) {
    return (unsigned int)(__builtin_popcountll((uint64_t)value) +
                          __builtin_popcountll((uint64_t)(value >> 64)));
}

/* Cast complements back to their original width after integer promotion.
 * Each public suffix is an addressable function, including at -O0. */
#define __ANOMALOUS_STDBIT_FUNCTIONS(prefix, suffix, type, width)                  \
    static inline unsigned int prefix##leading_zeros_##suffix(type value) {        \
        return width - __anomalous_bit_width(value);                               \
    }                                                                              \
    static inline unsigned int prefix##leading_ones_##suffix(type value) {         \
        return prefix##leading_zeros_##suffix((type)~value);                       \
    }                                                                              \
    static inline unsigned int prefix##trailing_zeros_##suffix(type value) {       \
        return __anomalous_trailing_zeros(value, width);                           \
    }                                                                              \
    static inline unsigned int prefix##trailing_ones_##suffix(type value) {        \
        return prefix##trailing_zeros_##suffix((type)~value);                      \
    }                                                                              \
    static inline unsigned int prefix##first_leading_one_##suffix(type value) {    \
        return value ? prefix##leading_zeros_##suffix(value) + 1u : 0u;            \
    }                                                                              \
    static inline unsigned int prefix##first_leading_zero_##suffix(type value) {   \
        return prefix##first_leading_one_##suffix((type)~value);                   \
    }                                                                              \
    static inline unsigned int prefix##first_trailing_one_##suffix(type value) {   \
        return value ? prefix##trailing_zeros_##suffix(value) + 1u : 0u;           \
    }                                                                              \
    static inline unsigned int prefix##first_trailing_zero_##suffix(type value) {  \
        return prefix##first_trailing_one_##suffix((type)~value);                  \
    }                                                                              \
    static inline unsigned int prefix##count_ones_##suffix(type value) {           \
        return __anomalous_count_ones(value);                                      \
    }                                                                              \
    static inline unsigned int prefix##count_zeros_##suffix(type value) {          \
        return width - __anomalous_count_ones(value);                              \
    }                                                                              \
    static inline bool prefix##has_single_bit_##suffix(type value) {               \
        return value && !(value & (value - 1u));                                   \
    }                                                                              \
    static inline unsigned int prefix##bit_width_##suffix(type value) {            \
        return __anomalous_bit_width(value);                                       \
    }                                                                              \
    static inline type prefix##bit_floor_##suffix(type value) {                    \
        return value ? (type)((type)1 << (__anomalous_bit_width(value) - 1u)) : 0; \
    }                                                                              \
    static inline type prefix##bit_ceil_##suffix(type value) {                     \
        if (value <= 1)                                                            \
            return 1;                                                              \
        unsigned int shift = __anomalous_bit_width(value - 1u);                    \
        return shift == width ? 0 : (type)((type)1 << shift);                      \
    }

__ANOMALOUS_STDBIT_FUNCTIONS(stdc_, uc, unsigned char, 8u)
__ANOMALOUS_STDBIT_FUNCTIONS(stdc_, us, unsigned short, 16u)
__ANOMALOUS_STDBIT_FUNCTIONS(stdc_, ui, unsigned int, 32u)
__ANOMALOUS_STDBIT_FUNCTIONS(stdc_, ul, unsigned long, 64u)
__ANOMALOUS_STDBIT_FUNCTIONS(stdc_, ull, unsigned long long, 64u)
__ANOMALOUS_STDBIT_FUNCTIONS(__anomalous_, u128, __uint128_t, 128u)

#ifndef __cplusplus
/* _Generic selects the function without evaluating the expression.
 * The floor and ceiling results retain the caller's bit-precise type. */
#if __STDC_VERSION__ >= 202311L
__ANOMALOUS_STDBIT_FUNCTIONS(__anomalous_, b8, unsigned _BitInt(8), 8u)
__ANOMALOUS_STDBIT_FUNCTIONS(__anomalous_, b16, unsigned _BitInt(16), 16u)
__ANOMALOUS_STDBIT_FUNCTIONS(__anomalous_, b32, unsigned _BitInt(32), 32u)
__ANOMALOUS_STDBIT_FUNCTIONS(__anomalous_, b64, unsigned _BitInt(64), 64u)
__ANOMALOUS_STDBIT_FUNCTIONS(__anomalous_, b128, unsigned _BitInt(128), 128u)
#define __ANOMALOUS_BITINT_CASES(name)              \
    unsigned _BitInt(8): __anomalous_##name##_b8,   \
    unsigned _BitInt(16): __anomalous_##name##_b16, \
    unsigned _BitInt(32): __anomalous_##name##_b32, \
    unsigned _BitInt(64): __anomalous_##name##_b64, \
    unsigned _BitInt(128): __anomalous_##name##_b128,
#else
#define __ANOMALOUS_BITINT_CASES(name)
#endif

#define __ANOMALOUS_BIT_CALL(name, value)      \
    _Generic((value),                          \
        __ANOMALOUS_BITINT_CASES(name)         \
        unsigned char: stdc_##name##_uc,       \
        unsigned short: stdc_##name##_us,      \
        unsigned int: stdc_##name##_ui,        \
        unsigned long: stdc_##name##_ul,       \
        unsigned long long: stdc_##name##_ull, \
        __uint128_t: __anomalous_##name##_u128)((value))

#define stdc_leading_zeros(x)       __ANOMALOUS_BIT_CALL(leading_zeros, x)
#define stdc_leading_ones(x)        __ANOMALOUS_BIT_CALL(leading_ones, x)
#define stdc_trailing_zeros(x)      __ANOMALOUS_BIT_CALL(trailing_zeros, x)
#define stdc_trailing_ones(x)       __ANOMALOUS_BIT_CALL(trailing_ones, x)
#define stdc_first_leading_zero(x)  __ANOMALOUS_BIT_CALL(first_leading_zero, x)
#define stdc_first_leading_one(x)   __ANOMALOUS_BIT_CALL(first_leading_one, x)
#define stdc_first_trailing_zero(x) __ANOMALOUS_BIT_CALL(first_trailing_zero, x)
#define stdc_first_trailing_one(x)  __ANOMALOUS_BIT_CALL(first_trailing_one, x)
#define stdc_count_zeros(x)         __ANOMALOUS_BIT_CALL(count_zeros, x)
#define stdc_count_ones(x)          __ANOMALOUS_BIT_CALL(count_ones, x)
#define stdc_has_single_bit(x)      __ANOMALOUS_BIT_CALL(has_single_bit, x)
#define stdc_bit_width(x)           __ANOMALOUS_BIT_CALL(bit_width, x)
#define stdc_bit_floor(x)           __ANOMALOUS_BIT_CALL(bit_floor, x)
#define stdc_bit_ceil(x)            __ANOMALOUS_BIT_CALL(bit_ceil, x)
#endif
#undef __ANOMALOUS_STDBIT_FUNCTIONS

#endif
