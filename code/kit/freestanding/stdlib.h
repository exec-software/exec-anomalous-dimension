/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Single-threaded vessel allocation. Ny and C/C++ share the same region.
 * Released C blocks can be reused without moving the NIL cursor. Requests
 * use 16-byte slots, including distinct zero-byte allocations. Resizing a
 * non-null block to zero releases it and returns null on this target.
 */
#ifndef ANOMALOUS_FREESTANDING_STDLIB_H
#define ANOMALOUS_FREESTANDING_STDLIB_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#define ANOMALOUS_STDLIB_NOEXCEPT noexcept
#else
#define ANOMALOUS_STDLIB_NOEXCEPT
#endif

void *malloc(size_t size) ANOMALOUS_STDLIB_NOEXCEPT;
void *calloc(size_t count, size_t size) ANOMALOUS_STDLIB_NOEXCEPT;
void *realloc(void *pointer, size_t size) ANOMALOUS_STDLIB_NOEXCEPT;
void *aligned_alloc(size_t alignment, size_t size) ANOMALOUS_STDLIB_NOEXCEPT;
void free(void *pointer) ANOMALOUS_STDLIB_NOEXCEPT;
void free_sized(void *pointer, size_t size) ANOMALOUS_STDLIB_NOEXCEPT;
void free_aligned_sized(void *pointer, size_t alignment, size_t size) ANOMALOUS_STDLIB_NOEXCEPT;

/* Integer conversions in the C locale. A base of zero recognizes
 * octal, decimal, hexadecimal and C23 binary prefixes. Invalid bases
 * set EINVAL. Out-of-range values saturate and set ERANGE. */
long strtol(const char *text, char **end, int base) ANOMALOUS_STDLIB_NOEXCEPT;
unsigned long strtoul(const char *text, char **end, int base) ANOMALOUS_STDLIB_NOEXCEPT;
long long strtoll(const char *text, char **end, int base) ANOMALOUS_STDLIB_NOEXCEPT;
unsigned long long strtoull(const char *text, char **end, int base) ANOMALOUS_STDLIB_NOEXCEPT;
int atoi(const char *text) ANOMALOUS_STDLIB_NOEXCEPT;
long atol(const char *text) ANOMALOUS_STDLIB_NOEXCEPT;
long long atoll(const char *text) ANOMALOUS_STDLIB_NOEXCEPT;

/* The comparison function receives pointers to array elements. In
 * bsearch its first argument is the caller's key. */
void qsort(void *base, size_t count, size_t size, int (*compare)(const void *, const void *));

#if !defined(__cplusplus) || __cplusplus <= 202302L
void *bsearch(const void *key, const void *base, size_t count, size_t size,
              int (*compare)(const void *, const void *));
#endif

#undef ANOMALOUS_STDLIB_NOEXCEPT
#ifdef __cplusplus
}

#if __cplusplus > 202302L
/* C++26 distinguishes mutable and const arrays. Earlier C++ callers
 * can still take the address of the original unqualified function. */
extern "C++" {
void *bsearch(const void *key, void *base, size_t count, size_t size,
              int (*compare)(const void *, const void *)) __asm__("bsearch");
const void *bsearch(const void *key, const void *base, size_t count, size_t size,
                    int (*compare)(const void *, const void *)) __asm__("bsearch");
}
#endif
#elif __STDC_VERSION__ >= 202311L
/* As with memchr, the conditional preserves the base's qualification
 * without evaluating it. (bsearch) names the ordinary C function. */
#define bsearch(key, base, count, size, compare) \
    _Generic(1 ? (base) : (void *)(char *)0, \
             const void *: (const void *)(bsearch)((key), (base), (count), (size), (compare)), \
             default: (bsearch)((key), (base), (count), (size), (compare)))
#endif
#endif
