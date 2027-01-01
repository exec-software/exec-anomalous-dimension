/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

extern void *nyrt_alloc(uint64_t size);
extern uint64_t nyrt_heap_size(void);

static int in_place(size_t initial, size_t middle, size_t final) {
    unsigned char *block = realloc(NULL, initial);
    if (!block)
        return 1;
    uintptr_t address = (uintptr_t)block;
    block[0] = 42;
    block = realloc(block, middle);
    if ((uintptr_t)block != address || block[0] != 42)
        return 2;
    block = realloc(block, final);
    return (uintptr_t)block != address || block[0] != 42;
}

int main(void) {
    size_t capacity = nyrt_heap_size();
    switch (getchar()) {
    case 's': return in_place(3, 15, 6);   // Same slot throughout.
    case 'g': return in_place(17, 65, 31); // Extend the Ny cursor, then shrink.
    case 'h': return in_place(65, 17, 64); // Grow back into released slots.
    case 'm': {
        unsigned char *block = malloc(17);
        void *barrier = malloc(7);
        if (!block || !barrier)
            return 3;
        uintptr_t address = (uintptr_t)block;
        block[16] = 43;
        block = realloc(block, 49);
        if (!block || (uintptr_t)block == address || block[16] != 43)
            return 4;
        // The old 17 bytes coexist with the barrier and the replacement.
        free_sized(barrier, 7);
        return 0;
    }
    case 'z': {
        void *first = malloc(0);
        void *second = calloc(0, SIZE_MAX);
        void *third = realloc(NULL, 0);
        void *fourth = aligned_alloc(64, 0);
        if (!first || !second || !third || !fourth)
            return 5;
        free(NULL);
        free(second);
        return realloc(third, 0) != NULL;
    }
    case 'p': {
        // Neither the Ny byte nor the gap before the aligned block counts.
        if (!nyrt_alloc(1))
            return 6;
        void *aligned = aligned_alloc(128, 128);
        unsigned char *data = calloc(3, 7);
        if (!aligned || (uintptr_t)aligned % 128 || !data || data[20])
            return 7;
        free_aligned_sized(aligned, 128, 128);
        return 0;
    }
    case 'f': {
        unsigned char *block = malloc(17);
        if (!block || !nyrt_alloc(capacity - 32))
            return 8;
        block[16] = 44;
        if (malloc(1) || calloc(SIZE_MAX, 2) || aligned_alloc(3, 24) ||
            realloc(block, SIZE_MAX) || realloc(block, 49))
            return 9;
        return block[16] != 44;
    }
    case 't': return !malloc(capacity) || malloc(1);
    default: return 10;
    }
}
