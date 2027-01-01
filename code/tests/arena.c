/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <anomalous.rite/vessel.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern void *nyrt_alloc(uint64_t size);
extern uint64_t nyrt_heap_used(void);
extern uint64_t nyrt_heap_size(void);

static int check_bytes(const unsigned char *p, size_t size, unsigned char value) {
    for (size_t i = 0; i < size; ++i)
        if (p[i] != value)
            return 0;
    return 1;
}

/* Release only the suffix of a full allocation. Refill every slot, then
 * return with all allocations live. The next task must start empty. */
static int fill(size_t capacity) {
    unsigned char *all = malloc(capacity);
    if (!all || malloc(1))
        return 10;
    unsigned char *head = realloc(all, 1);
    if (!head)
        return 11;
    *head = 93;
    for (size_t i = 16; i < capacity; i += 16) {
        unsigned char *next = malloc(1);
        if ((uintptr_t)next != (uintptr_t)head + i)
            return 12;
        *next = 41;
    }
    return *head != 93 || malloc(1) || nyrt_alloc(1) ? 13 : 0;
}

/* A 17-byte Ny allocation leaves an odd cursor. Alignment must leave
 * the 224 bytes between the first complete slot and offset 256 reusable. */
static int padding(size_t capacity) {
    unsigned char *ny = nyrt_alloc(17);
    if (!ny || (uintptr_t)ny % 256)
        return 20;
    memset(ny, 42, 17);
    void *block = aligned_alloc(256, 256);
    void *tail = malloc(capacity - 512);
    if ((uintptr_t)block != (uintptr_t)ny + 256 || !tail || malloc(225))
        return 21;
    unsigned char *gap = malloc(224);
    if ((uintptr_t)gap != (uintptr_t)ny + 32 || malloc(1))
        return 22;
    memset(gap, 55, 224);
    free(block);
    unsigned char *grown = realloc(gap, 480);
    if (!grown || !check_bytes(grown, 224, 55) || malloc(1))
        return 23;
    free(grown);
    free(tail);
    unsigned char *rest = calloc(capacity - 32, 1);
    if (!rest || !check_bytes(rest, capacity - 32, 0) || !check_bytes(ny, 17, 42))
        return 24;
    return 0;
}

/* Sandwich the only possible destination between live Ny allocations.
 * On expanded, even the source needs a size wider than 16 bits. */
static int move(size_t capacity) {
    const size_t q = capacity / 4;
    unsigned char *source = malloc(q + 1);
    unsigned char *ny = nyrt_alloc(17);
    void *destination = malloc(2 * q);
    unsigned char *tail = nyrt_alloc(q - 48);
    if (!source || !ny || !destination || !tail || nyrt_heap_used() != capacity)
        return 30;
    memset(source, 91, q + 1);
    memset(ny, 37, 17);
    memset(tail, 53, q - 48);
    if (realloc(source, 2 * q) || !check_bytes(source, q + 1, 91))
        return 31;
    uintptr_t target = (uintptr_t)destination;
    free(destination);
    unsigned char *grown = realloc(source, 2 * q);
    if ((uintptr_t)grown != target || !check_bytes(grown, q + 1, 91))
        return 32;
    unsigned char *clear = calloc(q + 1, 1);
    if (!clear || !check_bytes(clear, q + 1, 0) || malloc(1))
        return 33;
    if (!check_bytes(grown, q + 1, 91) || !check_bytes(ny, 17, 37) ||
        !check_bytes(tail, q - 48, 53))
        return 34;
    return 0;
}

int main(void) {
    size_t capacity = nyrt_heap_size();
    if (nyrt_heap_used() || (capacity != 4096 && capacity != 16384 && capacity != 262144))
        return 1;
    int status;
    int mode = getchar();
    switch (mode) {
    case 'f': status = fill(capacity); break;
    case 'p': status = padding(capacity); break;
    case 'm': status = move(capacity); break;
    default: return 2;
    }
    if (status)
        return status;
    char tag[2] = { (char)mode, 0 };
    if (nyrt_heap_used() != capacity || anomalous_rite_console_write(tag) != 1)
        return 3;
    const char *report = capacity == 4096 ? "4096\n" : capacity == 16384 ? "16384\n" : "262144\n";
    return anomalous_rite_console_write(report) < 0;
}
