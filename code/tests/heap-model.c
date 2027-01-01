/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdint.h>
#include <stdlib.h>

extern void nyrt_heap_init(void *, uint64_t);
extern void nyrt_context_begin(int, const char *const *);
extern void nyrt_context_end(void);
extern void *nyrt_alloc(uint64_t);
extern uint64_t nyrt_heap_used(void);
extern void __dimension_heap_usage(uint32_t *, uint32_t *);

static _Alignas(256) unsigned char region[HEAP_BYTES];
static uint32_t seed = 37;

static uint32_t sample(void) {
    seed = seed * 1664525u + 1013904223u;
    return seed >> 8;
}

static int check(size_t expected, size_t highest) {
    uint32_t live, peak;
    __dimension_heap_usage(&live, &peak);
    return live == expected && peak == highest && highest <= nyrt_heap_used();
}

/* Compute the expected totals from returned pointers and requests only.
 * Overlapping old and new blocks during a moving resize count together. */
static int exercise(size_t capacity) {
    enum { count = 48 };
    void *addresses[count] = {};
    size_t sizes[count] = {};
    size_t highest = 0;
    nyrt_heap_init(region, capacity);
    nyrt_context_begin(0, NULL);
    if (!check(0, 0))
        return 1;
    for (unsigned i = 0; i < 4096; ++i) {
        unsigned slot = sample() % count;
        size_t request = sample() % (capacity / 20);
        if (i % 31 == 0)
            request = 0;
        if (i % 97 == 0)
            request = capacity + 1;
        void *old = addresses[slot];
        uintptr_t before = (uintptr_t)old;
        size_t old_size = sizes[slot];
        size_t overlap = 0;
        if (i % 43 == 0) {
            (void)nyrt_alloc(sample() % 27 + 1);
        } else if (old && sample() % 3 == 0) {
            free(old);
            addresses[slot] = NULL;
            sizes[slot] = 0;
        } else if (old) {
            void *next = realloc(old, request);
            if (next || !request) {
                if (next && (uintptr_t)next != before)
                    overlap = old_size;
                addresses[slot] = next;
                sizes[slot] = request;
            }
        } else {
            void *next;
            switch (sample() % 3) {
            case 0: next = malloc(request); break;
            case 1: next = calloc(request, 1); break;
            default:
                request = (request + 63) & ~(size_t)63;
                next = aligned_alloc(64, request);
                break;
            }
            if (next) {
                addresses[slot] = next;
                sizes[slot] = request ? request : 1;
            }
        }
        size_t total = 0;
        for (unsigned j = 0; j < count; ++j)
            total += sizes[j];
        if (total + overlap > highest)
            highest = total + overlap;
        if (!check(total, highest))
            return 2;
    }

    /* Reinstall the same buffer with outstanding objects, then end a
     * second allocation epoch while a C object is still live. */
    nyrt_heap_init(region, capacity);
    if (!check(0, 0) || !malloc(19) || !check(19, 19))
        return 3;
    nyrt_context_end();
    return check(0, 0) ? 0 : 4;
}

int test_main(void) {
    for (unsigned i = 0; i < 4; ++i) {
        int code = exercise(sizeof region);
        if (code)
            return code;
    }
    return 0;
}
