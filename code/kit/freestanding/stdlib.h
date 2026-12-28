/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Single-threaded vessel allocation. Ny and C/C++ share the same region.
 * Freeing a block ends its lifetime. NIL reclaims all storage together
 * when the entry context ends, so repeated allocate/free loops can exhaust
 * the region. A zero-byte request still consumes one byte if it succeeds.
 */
#ifndef ANOMALOUS_FREESTANDING_STDLIB_H
#define ANOMALOUS_FREESTANDING_STDLIB_H

#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#define ANOMALOUS_ALLOC_NOEXCEPT noexcept
#else
#define ANOMALOUS_ALLOC_NOEXCEPT
#endif

void *malloc(size_t size) ANOMALOUS_ALLOC_NOEXCEPT;
void *calloc(size_t count, size_t size) ANOMALOUS_ALLOC_NOEXCEPT;
void *aligned_alloc(size_t alignment, size_t size) ANOMALOUS_ALLOC_NOEXCEPT;
void free(void *pointer) ANOMALOUS_ALLOC_NOEXCEPT;
void free_sized(void *pointer, size_t size) ANOMALOUS_ALLOC_NOEXCEPT;
void free_aligned_sized(void *pointer, size_t alignment, size_t size) ANOMALOUS_ALLOC_NOEXCEPT;

#undef ANOMALOUS_ALLOC_NOEXCEPT
#ifdef __cplusplus
}
#endif
#endif
