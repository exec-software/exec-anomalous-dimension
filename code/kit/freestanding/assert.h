/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#ifndef ANOMALOUS_FREESTANDING_ASSERT_H
#define ANOMALOUS_FREESTANDING_ASSERT_H

#ifdef __cplusplus
extern "C"
#endif
void __anomalous_assert_fail(const char *, const char *, const char *)
    __attribute__((__noreturn__, __nothrow__));

#define __ANOMALOUS_ASSERT_STRING(line) #line
#define __ANOMALOUS_ASSERT_FAILURE(text, line) \
    __anomalous_assert_fail(__FILE__ ":" __ANOMALOUS_ASSERT_STRING(line) ": ", \
                            __builtin_FUNCTION(), text)

#if !defined(__cplusplus) && __STDC_VERSION__ >= 202311L
#define __STDC_VERSION_ASSERT_H__ 202311L
#elif !defined(__cplusplus) && __STDC_VERSION__ >= 201112L
#define static_assert _Static_assert
#endif
#endif

/* Re-read NDEBUG on every inclusion, including through <cassert>. */
#undef assert
#if (defined(__cplusplus) && __cplusplus > 202302L) || \
    (!defined(__cplusplus) && __STDC_VERSION__ >= 202311L)
#ifdef NDEBUG
#define assert(...) ((void)0)
#elif defined(__cplusplus)
#define assert(...) (__VA_OPT__(bool(__VA_ARGS__)) ? (void)0 : \
    __ANOMALOUS_ASSERT_FAILURE(#__VA_ARGS__, __LINE__))
#else
/* An unevaluated call accepts commas in a compound literal while requiring
 * exactly one scalar argument. Only the conditional evaluates it. */
#define assert(...) ((void)sizeof(((int (*)(bool))0)(__VA_ARGS__)), \
    (__VA_ARGS__) ? (void)0 : __ANOMALOUS_ASSERT_FAILURE(#__VA_ARGS__, __LINE__))
#endif
#elif defined(NDEBUG)
#define assert(expression) ((void)0)
#else
#define assert(expression) ((expression) ? (void)0 : \
    __ANOMALOUS_ASSERT_FAILURE(#expression, __LINE__))
#endif
