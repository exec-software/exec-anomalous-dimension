/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdint.h>
#include <stdlib.h>

/* The host installs the page-aligned region before the Ny entry runs.
 * NIL returns distinct, zero-filled blocks with 16-byte alignment. */
extern void *nyrt_alloc(uint64_t size);

void *malloc(size_t size) {
    return nyrt_alloc(size);
}

void *calloc(size_t count, size_t size) {
    if (size && count > SIZE_MAX / size)
        return NULL;
    return nyrt_alloc(count * size);
}

void *aligned_alloc(size_t alignment, size_t size) {
    if (!alignment || (alignment & (alignment - 1)))
        return NULL;
    if (alignment <= 16)
        return nyrt_alloc(size);

    /* Reserve the maximum padding before advancing the shared cursor.
     * A 16-byte-aligned address needs at most alignment - 16 bytes. */
    const size_t padding = alignment - 16;
    if (!size)
        size = 1;
    if (size > SIZE_MAX - padding)
        return NULL;
    unsigned char *block = nyrt_alloc(size + padding);
    if (!block)
        return NULL;
    return block + (-(uintptr_t)block & (alignment - 1));
}

/* Never rewind the shared region. Ny can own later allocations. */
void free(void *pointer) {
    (void)pointer;
}

void free_sized(void *pointer, size_t size) {
    (void)size;
    free(pointer);
}

void free_aligned_sized(void *pointer, size_t alignment, size_t size) {
    (void)alignment;
    (void)size;
    free(pointer);
}
