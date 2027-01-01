/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdint.h>
#include <stdlib.h>

extern uint64_t nyrt_heap_size(void);

int main(void) {
    /* The two allocations reserve 48 and half the arena plus 16 bytes.
     * Reuse all three slots of the first block, then release every byte.
     * Neither operation should change the final Ny cursor. */
    void *first = malloc(33);
    void *tail = malloc(nyrt_heap_size() / 2 + 1);
    if (!first || !tail)
        return 1;
    uintptr_t hole = (uintptr_t)first;
    free(first);
    void *left = malloc(32);
    void *right = malloc(1);
    if ((uintptr_t)left != hole || (uintptr_t)right != hole + 32)
        return 2;
    free(left);
    free(right);
    free(tail);
    return 0;
}
