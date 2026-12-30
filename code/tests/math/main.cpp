// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cmath>
#include <cstdio>

extern "C" int classify();

static_assert(__is_same(decltype(std::sqrt(1)), double));
static_assert(__is_same(decltype(std::sqrt(1.0f)), float));
static_assert(__is_same(decltype(std::fmin(1.f, 2)), double));
static_assert(__is_same(decltype(std::copysign(1.f, 2.L)), long double));
static_assert(__is_same(decltype(std::fmax(1.f, 2.f)), float));

template<class T> bool check(T x) {
    T minus_zero = std::copysign(T(0), x);
    T nan = NAN;
    return std::signbit(minus_zero) && std::signbit(std::round(minus_zero)) &&
           std::signbit(std::ceil(T(-0.125))) && std::signbit(std::trunc(T(-0.125))) &&
           std::fabs(x) == T(2.5) && std::abs(x) == T(2.5) && std::floor(x) == -3 &&
           std::ceil(x) == -2 && std::trunc(x) == -2 && std::round(x) == -3 &&
           std::round(-x) == 3 && std::round(T(0.5)) == 1 && std::round(T(-0.5)) == -1 &&
           std::fmin(x, nan) == x && std::fmax(nan, x) == x && std::isnan(std::fmax(nan, nan)) &&
           std::isunordered(x, nan) && std::isless(x, 2) && std::isfinite(x) &&
           std::fpclassify(x) == FP_NORMAL && std::sqrt(x * x) == -x;
}

int main() {
    if (int error = classify())
        return error;
    volatile long double x = -2.5L;
    if (!check<float>(x) || !check<double>(x) || !check<long double>(x))
        return 10;
    volatile long double edge = 0x1.fffffffffffffffep62L;
    if (std::round(edge) != 0x1p63L || std::floor(edge) != 0x1p63L - 1)
        return 11;
    if (std::sqrt(2.0f) != 0x1.6a09e6p0f || std::sqrt(2) != 0x1.6a09e667f3bcdp0 ||
        std::sqrt(2.0L) != 0x1.6a09e667f3bcc908p0L)
        return 12;
    if (std::abs(-42) != 42 || std::fmax(1.0f, 16777217) != 16777217.0 ||
        std::fmin(9007199254740993.0L, 9007199254740994.0) != 9007199254740993.0L)
        return 13;
    // A scaled sum of square roots exercises actual guest arithmetic.
    unsigned total = 0;
    for (unsigned n = 1; n <= 1000; ++n)
        total += static_cast<unsigned>(std::round(100.0 * std::sqrt(n)));
    return std::printf("sum of 1000 rounded roots %u\n", total) < 0 ? 14 : 0;
}
