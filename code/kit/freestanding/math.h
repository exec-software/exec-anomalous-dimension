/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Scalar math for the x86-64 console profile with x87 and SSE2 state.
 */
#ifndef ANOMALOUS_FREESTANDING_MATH_H
#define ANOMALOUS_FREESTANDING_MATH_H
#ifndef __ANOMALOUS_X87_SSE2__
#error "Anomalous math requires --x87-sse2"
#endif

typedef float float_t;
typedef double double_t;

#define HUGE_VALF (__builtin_huge_valf())
#define HUGE_VAL (__builtin_huge_val())
#define HUGE_VALL (__builtin_huge_vall())
#define INFINITY (__builtin_inff())
#define NAN (__builtin_nanf(""))
#define FP_NAN 0
#define FP_INFINITE 1
#define FP_ZERO 2
#define FP_SUBNORMAL 3
#define FP_NORMAL 4
#define MATH_ERRNO 1
#define MATH_ERREXCEPT 2
#define math_errhandling MATH_ERRNO

#ifdef __cplusplus
extern "C" {
#define ANOMALOUS_MATH_NOEXCEPT noexcept
#else
#define ANOMALOUS_MATH_NOEXCEPT
#endif

#define ANOMALOUS_MATH_DECL(type, suffix) \
    type fabs##suffix(type) ANOMALOUS_MATH_NOEXCEPT; \
    type copysign##suffix(type, type) ANOMALOUS_MATH_NOEXCEPT; \
    type sqrt##suffix(type) ANOMALOUS_MATH_NOEXCEPT; \
    type floor##suffix(type) ANOMALOUS_MATH_NOEXCEPT; \
    type ceil##suffix(type) ANOMALOUS_MATH_NOEXCEPT; \
    type trunc##suffix(type) ANOMALOUS_MATH_NOEXCEPT; \
    type round##suffix(type) ANOMALOUS_MATH_NOEXCEPT; \
    type fmin##suffix(type, type) ANOMALOUS_MATH_NOEXCEPT; \
    type fmax##suffix(type, type) ANOMALOUS_MATH_NOEXCEPT
ANOMALOUS_MATH_DECL(float, f);
ANOMALOUS_MATH_DECL(double, );
ANOMALOUS_MATH_DECL(long double, l);
#undef ANOMALOUS_MATH_DECL
#undef ANOMALOUS_MATH_NOEXCEPT

#ifdef __cplusplus
}

extern "C++" {
// Mixed calls use double for integer arguments. Keep two floats in
// binary32 and preserve extended precision when either argument needs it.
namespace anomalous_math_detail {
    constexpr float promote(float x) noexcept { return x; }
    constexpr long double promote(long double x) noexcept { return x; }
    template<class T> constexpr double promote(T x) noexcept { return static_cast<double>(x); }
}

#define ANOMALOUS_MATH_UNARY(name) \
    inline float name(float x) noexcept { return name##f(x); } \
    inline long double name(long double x) noexcept { return name##l(x); } \
    template<class T> inline double name(T x) noexcept { return name(static_cast<double>(x)); }
ANOMALOUS_MATH_UNARY(fabs)
ANOMALOUS_MATH_UNARY(sqrt)
ANOMALOUS_MATH_UNARY(floor)
ANOMALOUS_MATH_UNARY(ceil)
ANOMALOUS_MATH_UNARY(trunc)
ANOMALOUS_MATH_UNARY(round)
#undef ANOMALOUS_MATH_UNARY

#define ANOMALOUS_MATH_BINARY(name) \
    inline float name(float x, float y) noexcept { return name##f(x, y); } \
    inline long double name(long double x, long double y) noexcept { return name##l(x, y); } \
    template<class T, class U> inline auto name(T x, U y) noexcept \
        -> decltype(anomalous_math_detail::promote(x) + anomalous_math_detail::promote(y)) { \
        using result = decltype(anomalous_math_detail::promote(x) + anomalous_math_detail::promote(y)); \
        return name(static_cast<result>(x), static_cast<result>(y)); \
    }
ANOMALOUS_MATH_BINARY(fmin)
ANOMALOUS_MATH_BINARY(fmax)
ANOMALOUS_MATH_BINARY(copysign)
#undef ANOMALOUS_MATH_BINARY

template<class T> constexpr int fpclassify(T x) noexcept {
    return __builtin_fpclassify(FP_NAN, FP_INFINITE, FP_NORMAL, FP_SUBNORMAL, FP_ZERO,
                                anomalous_math_detail::promote(x));
}
#define ANOMALOUS_MATH_CLASSIFY(name) \
    template<class T> constexpr bool name(T x) noexcept { \
        return __builtin_##name(anomalous_math_detail::promote(x)); \
    }
ANOMALOUS_MATH_CLASSIFY(isfinite)
ANOMALOUS_MATH_CLASSIFY(isinf)
ANOMALOUS_MATH_CLASSIFY(isnan)
ANOMALOUS_MATH_CLASSIFY(isnormal)
ANOMALOUS_MATH_CLASSIFY(signbit)
#undef ANOMALOUS_MATH_CLASSIFY

#define ANOMALOUS_MATH_COMPARE(name) \
    template<class T, class U> constexpr bool name(T x, U y) noexcept { \
        return __builtin_##name(anomalous_math_detail::promote(x), anomalous_math_detail::promote(y)); \
    }
ANOMALOUS_MATH_COMPARE(isgreater)
ANOMALOUS_MATH_COMPARE(isgreaterequal)
ANOMALOUS_MATH_COMPARE(isless)
ANOMALOUS_MATH_COMPARE(islessequal)
ANOMALOUS_MATH_COMPARE(islessgreater)
ANOMALOUS_MATH_COMPARE(isunordered)
#undef ANOMALOUS_MATH_COMPARE
}
#else
#define fpclassify(x) __builtin_fpclassify(FP_NAN, FP_INFINITE, FP_NORMAL, FP_SUBNORMAL, FP_ZERO, (x))
#define isfinite(x) __builtin_isfinite(x)
#define isinf(x) __builtin_isinf(x)
#define isnan(x) __builtin_isnan(x)
#define isnormal(x) __builtin_isnormal(x)
#define signbit(x) __builtin_signbit(x)
#define isgreater(x, y) __builtin_isgreater((x), (y))
#define isgreaterequal(x, y) __builtin_isgreaterequal((x), (y))
#define isless(x, y) __builtin_isless((x), (y))
#define islessequal(x, y) __builtin_islessequal((x), (y))
#define islessgreater(x, y) __builtin_islessgreater((x), (y))
#define isunordered(x, y) __builtin_isunordered((x), (y))
#endif
#endif
