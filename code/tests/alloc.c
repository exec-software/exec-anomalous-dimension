/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

extern void nyrt_context_begin(int argc, const char *const *argv);
extern void nyrt_context_end(void);
extern void nyrt_heap_init(void *base, uint64_t size);
extern uint64_t nyrt_heap_used(void);
extern void *nyrt_alloc(uint64_t size);

/* Fill the region. A larger replacement can only fit if the two released
 * blocks are combined. Neither the intervening Ny bytes nor the shared
 * high-water mark may be disturbed by a free or a failed resize. */
static int test_resize(void) {
    unsigned char *original = realloc(NULL, 32);
    unsigned char *ny = nyrt_alloc(64);
    void *left = malloc(1024);
    void *right = malloc(1024);
    unsigned char *tail = nyrt_alloc(4096 - 32 - 64 - 2048);
    if (!original || !ny || !left || !right || !tail || nyrt_heap_used() != 4096)
        return 20;
    for (size_t i = 0; i < 32; ++i)
        original[i] = (unsigned char)(i + 1);
    ny[0] = 42;
    ny[63] = 43;
    tail[0] = 44;
    free_sized(left, 1024);
    if (realloc(original, 2048) || realloc(original, SIZE_MAX))
        return 21;
    for (size_t i = 0; i < 32; ++i)
        if (original[i] != i + 1)
            return 22;
    free(right);
    unsigned char *grown = realloc(original, 2048);
    if (!grown)
        return 23;
    for (size_t i = 0; i < 32; ++i)
        if (grown[i] != i + 1)
            return 24;
    for (size_t i = 32; i < 2048; ++i)
        grown[i] = 0x55;
    unsigned char *small = realloc(grown, 1024);
    unsigned char *other = calloc(32, 32);
    if (!small || !other || small[0] != 1 || small[1023] != 0x55)
        return 25;
    for (size_t i = 0; i < 1024; ++i)
        if (other[i] != 0)
            return 26;
    free(other);
    if (realloc(small, 0) != NULL)
        return 27;
    void *whole = malloc(2048);
    if (!whole || nyrt_heap_used() != 4096 || ny[0] != 42 || ny[63] != 43 || tail[0] != 44)
        return 28;
    free(whole);
    return 0;
}

/* Deterministic mixed-size churn with a distinct byte pattern per live
 * allocation. Check both successful resizes and preserved failed ones. */
static int test_churn(void) {
    struct slot {
        unsigned char *data;
        size_t size;
    } slots[16] = {};
    unsigned char *ny = nyrt_alloc(256);
    if (!ny)
        return 30;
    for (unsigned i = 0; i < 256; ++i)
        ny[i] = (unsigned char)i;
    uint32_t state = 17;
    unsigned successes = 0;
    for (unsigned step = 0; step < 2048; ++step) {
        state = state * 1664525u + 1013904223u;
        const unsigned index = (state >> 16) % 16;
        struct slot *slot = &slots[index];
        if ((state & 3u) == 0) {
            free(slot->data);
            slot->data = NULL;
            slot->size = 0;
        } else {
            const size_t size = 1 + (state >> 8) % 511;
            unsigned char *block = realloc(slot->data, size);
            if (block) {
                if ((uintptr_t)block % 16)
                    return 31;
                for (size_t i = slot->size; i < size; ++i)
                    block[i] = (unsigned char)(index + 1);
                slot->data = block;
                slot->size = size;
                ++successes;
            }
        }
        for (unsigned k = 0; k < 16; ++k)
            for (size_t i = 0; i < slots[k].size; ++i)
                if (slots[k].data[i] != k + 1)
                    return 32;
    }
    for (unsigned i = 0; i < 16; ++i)
        free(slots[i].data);
    for (unsigned i = 0; i < 256; ++i)
        if (ny[i] != i)
            return 33;
    return successes > 256 ? 0 : 34;
}

static int test_owned_strings(void) {
    unsigned char *ny = nyrt_alloc(17);
    if (!ny)
        return 37;
    ny[0] = 42;
    ny[16] = 43;
    const char bytes[] = {'o', 'k'};
    char *word = strdup("message");
    char *pair = strndup(bytes, sizeof bytes);
    char *empty = strndup(bytes, 0);
    char *shorter = strndup("hi", SIZE_MAX);
    if (!word || !pair || !empty || !shorter || strcmp(word, "message") ||
            strcmp(pair, "ok") || *empty || strcmp(shorter, "hi"))
        return 35;
    word[0] = 'M';
    free(pair);
    free(empty);
    free(shorter);

    /* After the odd-sized Ny allocation, the first aligned C slot is
     * 32 bytes in. Only a mix of released and fresh slots can fit. */
    uintptr_t start = (uintptr_t)word;
    char *page = realloc(word, 4096 - 32);
    if (!page || (uintptr_t)page != start || start != (uintptr_t)ny + 32 ||
            ny[0] != 42 || ny[16] != 43 || strcmp(page, "Message") ||
            nyrt_heap_used() != 4096 || strdup("") || strndup(bytes, 1))
        return 36;
    free(page);
    return 0;
}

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
    for (size_t i = 0; i < sizeof region; ++i)
        page[i] = 0xaa;
    free(page);
    for (unsigned i = 0; i < 256; ++i) {
        unsigned char *block = aligned_alloc(64, 128);
        if (!block || (uintptr_t)block % 64)
            return 11;
        block[127] = 0xff;
        free_aligned_sized(block, 64, 128);
    }
    page = calloc(1, sizeof region);
    if (!page)
        return 12;
    for (size_t i = 0; i < sizeof region; ++i)
        if (page[i])
            return 13;
    free(page);

    /* An identical address and bump cursor must not resurrect old holes.
     * Exercise both context teardown and direct heap reinstallation. */
    nyrt_context_end();
    nyrt_context_begin(0, NULL);
    if (!nyrt_alloc(sizeof region) || malloc(1))
        return 14;
    nyrt_heap_init(region, sizeof region);
    page = malloc(sizeof region);
    if (!page)
        return 15;
    free(page);
    nyrt_heap_init(region, sizeof region);
    if (!nyrt_alloc(sizeof region) || malloc(1))
        return 16;
    nyrt_context_end();
    nyrt_context_begin(0, NULL);
    int result = test_resize();
    nyrt_context_end();
    nyrt_context_begin(0, NULL);
    if (!result)
        result = test_churn();
    nyrt_context_end();
    nyrt_context_begin(0, NULL);
    if (!result)
        result = test_owned_strings();
    nyrt_context_end();
    nyrt_heap_init(NULL, 0);
    return result;
}
