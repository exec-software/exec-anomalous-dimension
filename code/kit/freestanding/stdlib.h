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
#define ANOMALOUS_ALLOC_NOEXCEPT noexcept
#else
#define ANOMALOUS_ALLOC_NOEXCEPT
#endif

void *malloc(size_t size) ANOMALOUS_ALLOC_NOEXCEPT;
void *calloc(size_t count, size_t size) ANOMALOUS_ALLOC_NOEXCEPT;
void *realloc(void *pointer, size_t size) ANOMALOUS_ALLOC_NOEXCEPT;
void *aligned_alloc(size_t alignment, size_t size) ANOMALOUS_ALLOC_NOEXCEPT;
void free(void *pointer) ANOMALOUS_ALLOC_NOEXCEPT;
void free_sized(void *pointer, size_t size) ANOMALOUS_ALLOC_NOEXCEPT;
void free_aligned_sized(void *pointer, size_t alignment, size_t size) ANOMALOUS_ALLOC_NOEXCEPT;

#undef ANOMALOUS_ALLOC_NOEXCEPT
#ifdef __cplusplus
}
#endif
#endif
