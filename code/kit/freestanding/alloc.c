/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * The host installs one arena for the single-threaded vessel. NIL alone
 * advances the shared cursor. Below it, C may reuse only slots it released.
 * Keep the size table in state so a full-arena request still fits.
 */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

extern void *nyrt_alloc(uint64_t size);
extern uint64_t nyrt_heap_used(void);
extern void __real_nyrt_heap_init(void *base, uint64_t size);
extern void __real_nyrt_context_end(void);

/* An expanded allocation can exceed UINT16_MAX. Keep the smaller
 * descriptors on both existing layouts, including their exact budgets. */
#ifdef ANOMALOUS_CONSOLE_EXPANDED
typedef uint32_t slot_size;
enum { capacity = 262144 };
#else
typedef uint16_t slot_size;
#ifdef ANOMALOUS_CONSOLE_LARGE
enum { capacity = 16384 };
#else
enum { capacity = 4096 };
#endif
#endif
enum { stride = 16 };
#define available ((slot_size)-1)
static_assert(capacity < available && capacity % stride == 0);
static unsigned char *region;
/* Both indices fit in the former 64-bit limit field on every layout. */
static uint32_t limit;
/* Every earlier slot is occupied. This bound can lag behind Ny's cursor,
 * but must never skip a hole, even one too small for the last request. */
static uint32_t first_candidate;
/* First slot of a live C block holds its exact byte count. A zero below
 * the cursor belongs to Ny or continues a live C block. */
static slot_size slots[capacity / stride];

#ifdef ANOMALOUS_HEAP_USAGE
/* Track requested payload, excluding padding and direct Ny reservations.
 * At most one allocation per slot is live, bounded by the arena capacity. */
static uint32_t live_bytes, peak_bytes;

static void account(size_t before, size_t after) {
    live_bytes = live_bytes - before + after;
    if (live_bytes > peak_bytes)
        peak_bytes = live_bytes;
}

static void reset_usage(void) {
    live_bytes = peak_bytes = 0;
}

void __dimension_heap_usage(uint32_t *live, uint32_t *peak) {
    *live = live_bytes;
    *peak = peak_bytes;
}
#else
#define account(before, after) ((void)0)
#define reset_usage() ((void)0)
#endif

void __wrap_nyrt_heap_init(void *base, uint64_t size) {
    __real_nyrt_heap_init(base, size);
    reset_usage();
    memset(slots, 0, sizeof slots);
    region = base;
    first_candidate = 0;
    limit = base && (uintptr_t)base % stride == 0 && size <= capacity ? size / stride : 0;
}

void __wrap_nyrt_context_end(void) {
    __real_nyrt_context_end();
    reset_usage();
    memset(slots, 0, sizeof slots);
    first_candidate = 0;
}

static size_t units(size_t bytes) {
    return (bytes + stride - 1) / stride;
}

/* Claim a checked run. Only its fresh suffix needs a NIL reservation.
 * Over-aligned allocations can leave usable padding before their head. */
static void *claim(size_t first, size_t size, size_t high) {
    size_t end = first + units(size);
    if (end > high) {
        if (!nyrt_alloc((end - high) * stride))
            return NULL;
        for (; high < first; ++high)
            slots[high] = available;
    }
    /* On in-place growth the old head is still live. A fresh slot holds
     * zero, and a released slot has the available sentinel. A moving
     * realloc owns both blocks until its copy succeeds and frees the old. */
    account(slots[first] == available ? 0 : slots[first], size);
    slots[first] = (slot_size)size;
    for (size_t i = first + 1; i < end; ++i)
        slots[i] = 0;
    if (first == first_candidate)
        first_candidate = end;
    return region + first * stride;
}

static void *reserve(size_t alignment, size_t size) {
    if (size > capacity)
        return NULL;
    if (!size)
        size = 1;
    const size_t high = units(nyrt_heap_used());
    size_t run = 0;
    for (size_t i = first_candidate; i < limit; ++i) {
        if (i < high && slots[i] != available) {
            if (i == first_candidate)
                ++first_candidate;
            run = 0;
            continue;
        }
        if (!run && ((uintptr_t)(region + i * stride) & (alignment - 1)))
            continue;
        if (++run == units(size))
            return claim(i + 1 - run, size, high);
    }
    return NULL;
}

void *malloc(size_t size) {
    return reserve(stride, size);
}

void *calloc(size_t count, size_t size) {
    if (size && count > SIZE_MAX / size)
        return NULL;
    size_t bytes = count * size;
    void *block = malloc(bytes);
    return block ? memset(block, 0, bytes) : NULL;
}

void *aligned_alloc(size_t alignment, size_t size) {
    if (!alignment || (alignment & (alignment - 1)))
        return NULL;
    return reserve(alignment, size);
}

static size_t block_size(void *pointer) {
    uintptr_t offset = (uintptr_t)pointer - (uintptr_t)region;
    if (offset % stride || offset / stride >= limit)
        return 0;
    slot_size size = slots[offset / stride];
    return size == available ? 0 : size;
}

static void release(size_t first, size_t end) {
    if (first < end && first < first_candidate)
        first_candidate = first;
    for (size_t i = first; i < end; ++i)
        slots[i] = available;
}

void free(void *pointer) {
    size_t bytes = block_size(pointer);
    if (!bytes)
        return;
    size_t first = ((uintptr_t)pointer - (uintptr_t)region) / stride;
    account(bytes, 0);
    release(first, first + units(bytes));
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

void *realloc(void *pointer, size_t size) {
    if (!pointer)
        return malloc(size);
    if (!size) {
        free(pointer);
        return NULL;
    }
    size_t old = block_size(pointer);
    if (!old || size > capacity)
        return NULL;
    size_t first = ((uintptr_t)pointer - (uintptr_t)region) / stride;
    size_t from = first + units(old);
    size_t end = first + units(size);
    if (end <= from) {
        account(old, size);
        slots[first] = (slot_size)size;
        release(end, from);
        return pointer;
    }

    size_t high = units(nyrt_heap_used());
    size_t i = from;
    while (i < end && i < high && slots[i] == available)
        ++i;
    if (end <= limit && (i == end || i >= high))
        return claim(first, size, high);

    void *replacement = malloc(size);
    if (replacement) {
        memcpy(replacement, pointer, old);
        free(pointer);
    }
    return replacement;
}

char *strndup(const char *source, size_t count) {
    size_t length = 0;
    while (length < count && source[length]) {
        if (++length == capacity)
            return NULL; /* Even the terminator must fit in the region. */
    }
    char *copy = malloc(length + 1);
    if (copy) {
        memcpy(copy, source, length);
        copy[length] = '\0';
    }
    return copy;
}

char *strdup(const char *source) {
    return strndup(source, SIZE_MAX);
}
