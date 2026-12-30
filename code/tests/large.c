/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Force a second state page independently of the allocator's metadata.
static volatile unsigned char state[4608];

int main(void) {
    for (size_t i = 0; i < sizeof state; ++i) {
        if (state[i])
            return 1;
        state[i] = 0x75;
    }
    const size_t capacity = 16384;
    unsigned char *block = malloc(capacity);
    if (!block || malloc(1) || realloc(block, capacity + 1))
        return 2;
    memset(block, 0x5a, capacity);
    for (size_t i = 0; i < capacity; ++i)
        if (block[i] != 0x5a)
            return 3;
    free(block);
    block = calloc(4, 4096);
    if (!block)
        return 4;
    for (size_t i = 0; i < capacity; ++i)
        if (block[i])
            return 5;

    // Optional data follows the mailbox. Exercise all sixteen input pages
    // while the entire arena is live, including the last byte of each.
    unsigned count = 0;
    while (fread(block, 1, capacity, stdin) == capacity) {
        if (block[0] != 'A' + count || block[capacity - 1] != 'A' + count)
            return 6;
        ++count;
    }
    if (ferror(stdin) || !feof(stdin) || (count != 0 && count != 4))
        return 7;
    if (printf("16 KiB arena, %u blocks\n", count) < 0)
        return 8;
    if (state[sizeof state - 1] != 0x75 || (count && block[capacity - 1] != 'D'))
        return 9;
    free(block);
    return 0;
}
