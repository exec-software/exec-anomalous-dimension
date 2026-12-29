/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <hag/memory/allocator.h>
#include <stdalign.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

enum { alignment = alignof(long double), payload = 13 };

int main(void) {
    for (unsigned pass = 0; pass < 320; ++pass) {
        // Five odd-sized objects force three blocks of two aligned slots.
        HagSlabAllocator slab;
        if (hagSlabInit(&slab, payload, 2))
            return 1;
        unsigned char *slots[5];
        for (unsigned i = 0; i < 5; ++i) {
            slots[i] = hagSlabAlloc(&slab);
            if (!slots[i] || (uintptr_t)slots[i] % alignment)
                return 2;
            memset(slots[i], pass + i, payload);
        }
        if (slab.allocatedCount != 5 || slab.freeCount != 1)
            return 3;
        hagSlabFree(&slab, slots[2]);
        if (hagSlabAlloc(&slab) != slots[2])
            return 4;
        memset(slots[2], pass + 2, payload);
        for (unsigned i = 0; i < 5; ++i) {
            for (unsigned j = 0; j < payload; ++j)
                if (slots[i][j] != (unsigned char)(pass + i))
                    return 5;
            hagSlabFree(&slab, slots[i]);
        }
        if (slab.allocatedCount || slab.freeCount != 6)
            return 6;
        hagSlabDestroy(&slab);
        if (hagSlabInit(&slab, SIZE_MAX, 2) == 0 || slab.blocks)
            return 7;

        // A failed oversized request must preserve the first byte and cursor.
        HagArenaAllocator arena;
        if (hagArenaInit(&arena, 4 * alignment))
            return 8;
        unsigned char *first = hagArenaAlloc(&arena, 1);
        if (!first || (uintptr_t)first % alignment)
            return 9;
        *first = (unsigned char)pass;
        if (hagArenaAlloc(&arena, SIZE_MAX - (alignment - 1)) || hagArenaGetOffset(&arena) != 1)
            return 10;
        unsigned char *tail = hagArenaAlloc(&arena, 3 * alignment);
        if (tail != first + alignment)
            return 11;
        memset(tail, 0xa5, 3 * alignment);
        if (hagArenaAlloc(&arena, 1) || hagArenaGetOffset(&arena) != 4 * alignment ||
            *first != (unsigned char)pass || tail[3 * alignment - 1] != 0xa5)
            return 12;
        hagArenaReset(&arena);
        if (hagArenaAlloc(&arena, 1) != first)
            return 13;
        hagArenaDestroy(&arena);
    }
    return puts("HAG allocator completed 320 slab and arena cycles") < 0 ? 14 : 0;
}
