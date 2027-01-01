// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include "binary32.hpp"
#include <cstdio>

extern "C" float narrow(double);
extern "C" double widen(float);
extern "C" float from_integer(std::int64_t);

static_assert(sizeof(float) == 4 && std::numeric_limits<float>::is_iec559);

static std::uint32_t bits(float value) {
    std::uint32_t word;
    std::memcpy(&word, &value, sizeof word);
    return word;
}

static float as_float(std::uint32_t word) {
    float value;
    std::memcpy(&value, &word, sizeof value);
    return value;
}

int main() {
    // NIL's reference computes rounding using integer arithmetic. A native
    // cast may retain a NaN payload, so compare the class for NaNs only.
    unsigned encodings = 0;
    unsigned checksum = 0;
    const unsigned fractions[] = {0, 1, 2, 0x3fffff, 0x400000, 0x7ffffe, 0x7fffff};
    for (unsigned exponent = 0; exponent < 256; ++exponent) {
        for (unsigned fraction : fractions) {
            for (unsigned sign = 0; sign < 2; ++sign) {
                unsigned word = (sign << 31) | (exponent << 23) | fraction;
                double wide = widen(as_float(word));
                auto actual = ny::binary32_detail::carrier_bits(wide);
                if (exponent == 255 && fraction) {
                    if ((actual & 0x7fffffffffffffffULL) <= 0x7ff0000000000000ULL ||
                        (bits(narrow(wide)) & 0x7fffffffU) <= 0x7f800000U)
                        return 1;
                } else {
                    if (actual != ny::binary32_detail::carrier_bits(ny::binary32_to_f64(word)) ||
                        bits(narrow(wide)) != word)
                        return 2;
                    checksum = checksum * 33 + word;
                }
                ++encodings;
            }
        }
    }

    // Check ties, carry into the normal range, gradual underflow and signed zero.
    const double boundaries[] = {0x1.000001p0, 0x1.000003p0, 0x1.fffffep127,
                                 0x1.fffffep-127, 0x1p-149, 0x1p-150, -0x1p-150,
                                 0x1.8p-149, 0x1.0000000000001p-150, -0x1p-1074};
    for (double input : boundaries)
        if (bits(narrow(input)) != ny::binary32_from_f64(input))
            return 3;

    // Follow NIL's binary32_tests.cpp sample stream. All sampled doubles are
    // in the finite float range. Volatile reads keep both conversions live.
    std::uint64_t state = 0x782ad1946f05cbe3ULL;
    constexpr unsigned samples = 100000;
    for (unsigned i = 0; i < samples; ++i) {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        auto exponent = 870 + (state >> 32) % 280;
        auto raw = (state & 0x800fffffffffffffULL) | (exponent << 52);
        volatile double input = ny::binary32_detail::carrier_from_bits(raw);
        volatile std::int64_t integer = static_cast<std::int64_t>(state);
        auto decimal = bits(narrow(input));
        auto integral = bits(from_integer(integer));
        if (decimal != ny::binary32_from_f64(input) || integral != ny::binary32_from_i64(integer)) {
            std::printf("conversion mismatch at sample %u\n", i);
            return 4;
        }
        checksum = (checksum * 33 + decimal) * 33 + integral;
    }
    return std::printf("%u encodings, %u doubles, %u integers, checksum %08x\n",
                       encodings, samples, samples, checksum) < 0 ? 5 : 0;
}
