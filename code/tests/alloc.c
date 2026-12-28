/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdint.h>
#include <stdlib.h>

extern void nyrt_context_begin(int argc, const char *const *argv);
extern void nyrt_context_end(void);
extern void nyrt_heap_init(void *base, uint64_t size);
extern uint64_t nyrt_heap_used(void);
extern void *nyrt_alloc(uint64_t size);

int test_alloc(void) {
    alignas(16) static unsigned char region[4096];
    nyrt_heap_init(NULL, 0);
    if (malloc(1) || calloc(1, 2) || aligned_alloc(64, 64))
        return 1;

    for (size_t i = 0; i < sizeof region; ++i)
        region[i] = 0xee;
    nyrt_heap_init(region, sizeof region);
    nyrt_context_begin(0, NULL);
    void *first = malloc(0);
    void *second = calloc(0, SIZE_MAX);
    if (!first || !second || first == second || ((uintptr_t)first | (uintptr_t)second) % 16)
        return 2;

    unsigned char *data = calloc(17, 3);
    if (!data)
        return 3;
    for (size_t i = 0; i < 51; ++i)
        if (data[i] != 0)
            return 4;

    unsigned char *aligned = aligned_alloc(64, 128);
    if (!aligned || (uintptr_t)aligned % 64)
        return 5;
    aligned[127] = 42;
    unsigned char *ny = nyrt_alloc(16);
    if (!ny || *ny || aligned[127] != 42)
        return 6;
    ny[15] = 43;
    const uint64_t used = nyrt_heap_used();
    if (calloc(SIZE_MAX / 2 + 1, 2) || malloc(SIZE_MAX) ||
            aligned_alloc(64, SIZE_MAX) || aligned_alloc(3, 24) || aligned_alloc(0, 0))
        return 7;
    free(NULL);
    free(first);
    free(second);
    free_sized(data, 51);
    free_aligned_sized(aligned, 64, 128);
    if (nyrt_heap_used() != used || ny[15] != 43)
        return 8;

    nyrt_context_end();
    nyrt_context_begin(0, NULL);
    unsigned char *page = calloc(1, sizeof region);
    if (!page || nyrt_heap_used() != sizeof region || malloc(1) || calloc(0, 1))
        return 9;
    for (size_t i = 0; i < sizeof region; ++i)
        if (page[i] != 0)
            return 10;
    free(page);
    if (malloc(1))
        return 11;
    nyrt_context_end();
    nyrt_heap_init(NULL, 0);
    return 0;
}
