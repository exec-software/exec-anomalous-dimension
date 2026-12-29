/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Compare the actual guest object with the host library. Only this
 * executable uses Linux headers, state and diagnostics.
 */
#include <assert.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef int (*comparison)(const void *, const void *);
extern void guest_qsort(void *, size_t, size_t, comparison);
extern void *guest_bsearch(const void *, const void *, size_t, size_t, comparison);

static unsigned char data[32768], expected[sizeof data], probe[8193];
static size_t width, count, calls;
static unsigned cases, searches;
static int reverse;

static unsigned next(void) {
    static unsigned state = 17;
    state = state * 1664525u + 1013904223u;
    return state >> 16;
}

/* Test arbitrary comparison results, including ones unsafe to negate. */
static int order(const void *a, const void *b) {
    int cmp = reverse ? memcmp(b, a, width) : memcmp(a, b, width);
    return cmp == 0 ? 0 : cmp < 0 ? INT_MIN : INT_MAX;
}

static void check_element(const void *item) {
    uintptr_t offset = (uintptr_t)item - (uintptr_t)(data + 1);
    assert(offset < width * count && offset % width == 0);
}

static int by_record(const void *a, const void *b) {
    ++calls;
    check_element(a);
    check_element(b);
    return order(a, b);
}

static int by_key(const void *key, const void *item) {
    ++calls;
    assert(key == probe);
    check_element(item);
    return order(key, item);
}

static void check_search(void) {
    ++searches;
    calls = 0;
    const void *reference = bsearch(probe, expected + 1, count, width, order);
    const void *found = guest_bsearch(probe, data + 1, count, width, by_key);
    assert((found == NULL) == (reference == NULL));
    if (found) {
        check_element(found);
        assert(!memcmp(found, reference, width));
    }
    size_t limit = 0;
    for (size_t n = count; n; n /= 2)
        ++limit;
    assert(calls <= limit);
}

static void check_sort(void) {
    ++cases;
    const size_t bytes = width * count;
    data[0] = 42;
    data[bytes + 1] = 89;
    memcpy(expected, data, bytes + 2);
    calls = 0;
    qsort(expected + 1, count, width, order);
    guest_qsort(data + 1, count, width, by_record);
    assert(count > 1 || calls == 0);
    assert(!memcmp(expected, data, bytes + 2));
    if (count) {
        for (size_t i = 0; i < 3; ++i) {
            size_t index = i == 0 ? 0 : i == 1 ? count - 1 : next() % count;
            memcpy(probe, data + 1 + index * width, width);
            check_search();
        }
    }
    memset(probe, 0, width);
    check_search();
    memset(probe, 255, width);
    check_search();
    for (size_t i = 0; i < width; ++i)
        probe[i] = (unsigned char)next();
    check_search();
    assert(!memcmp(expected, data, bytes + 2));
}

int main(void) {
    const size_t widths[] = {1, 2, 3, 7, 8, 16, 31, 257, sizeof probe};
    for (size_t i = 0; i < sizeof widths / sizeof widths[0]; ++i) {
        width = widths[i];
        for (count = 0; count <= 257 && count * width + 2 <= sizeof data; ++count) {
            for (size_t j = 0; j < width * count; ++j)
                data[1 + j] = (unsigned char)next();
            reverse = 0;
            check_sort();
            check_sort();  /* Already sorted. */
            reverse = 1;
            check_sort();  /* Opposite order. */
            memset(data + 1, 1, width * count);
            check_sort();  /* Every key compares equal. */
        }
    }
    printf("%u guest sorts and %u binary searches matched libc.\n", cases, searches);
}
