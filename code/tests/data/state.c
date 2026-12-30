/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdatomic.h>
#include <stdint.h>

#ifdef LARGE_TABLE
enum { capacity = 4097 };
#else
enum { capacity = 67 };
#endif

/* The last byte and offsets crossing a page must survive the copy. */
alignas(64) unsigned char table[capacity] = {0x81, [33] = 7, [capacity - 1] = 0xfe};
const char title[] = "state";
unsigned visits;
extern char line[];
char *cursor = line + 6;

static_assert(sizeof(atomic_uint) == 4 && ATOMIC_INT_LOCK_FREE == 2);
static atomic_uint sequence = 40;

unsigned current_sequence(void) {
    return atomic_load_explicit(&sequence, memory_order_relaxed);
}

int update(int ch) {
    if (cursor != line + 6 || visits || (uintptr_t)line % 128)
        return 1;
    unsigned prior = atomic_fetch_add_explicit(&sequence, 1, memory_order_relaxed);
    /* The first comparison must fail and refresh prior for the retry. */
    if (prior != 40 || atomic_compare_exchange_strong_explicit(
            &sequence, &prior, 0, memory_order_relaxed, memory_order_relaxed) ||
        prior != 41 || !atomic_compare_exchange_strong_explicit(
            &sequence, &prior, 42, memory_order_relaxed, memory_order_relaxed))
        return 3;
    for (unsigned i = 0; i < capacity; ++i) {
        unsigned char value = i == 0 ? 0x81 : i == 33 ? 7 : i == capacity - 1 ? 0xfe : 0;
        if (table[i] != value)
            return 2;
        table[i] ^= 0xff;
    }
    *cursor++ = (char)ch;
    ++visits;
    return 0;
}
