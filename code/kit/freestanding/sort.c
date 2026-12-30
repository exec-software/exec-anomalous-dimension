/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdint.h>
#include <stdlib.h>

typedef int (*comparison)(const void *, const void *);

/* Byte swaps work for unaligned and odd-sized records. Never pass a
 * temporary copy to the comparator, even while restoring the heap. */
static void swap(unsigned char *a, unsigned char *b, size_t size) {
    for (size_t i = 0; i < size; ++i) {
        unsigned char temp = a[i];
        a[i] = b[i];
        b[i] = temp;
    }
}

static void sift(unsigned char *base, size_t count, size_t size, comparison compare, size_t root) {
    while (root < count / 2) {
        size_t child = 2 * root + 1;
        if (child + 1 < count && compare(base + child * size, base + (child + 1) * size) < 0)
            ++child;
        if (compare(base + root * size, base + child * size) >= 0)
            break;
        swap(base + root * size, base + child * size, size);
        root = child;
    }
}

/* Iterative heapsort keeps both stack and scratch space independent of
 * the number and size of records. The largest element goes to the end. */
void qsort(void *base, size_t count, size_t size, comparison compare) {
    if (!size || count > SIZE_MAX / size)
        return;
    unsigned char *data = base;
    for (size_t root = count / 2; root; --root)
        sift(data, count, size, compare, root - 1);
    while (count > 1) {
        --count;
        swap(data, data + count * size, size);
        sift(data, count, size, compare, 0);
    }
}

void *(bsearch)(const void *key, const void *base, size_t count, size_t size, comparison compare) {
    if (!size || count > SIZE_MAX / size)
        return NULL;
    const unsigned char *data = base;
    size_t first = 0, last = count;
    while (first < last) {
        size_t middle = first + (last - first) / 2;
        const unsigned char *item = data + middle * size;
        int order = compare(key, item);
        if (order < 0)
            last = middle;
        else if (order > 0)
            first = middle + 1;
        else
            return (void *)item;
    }
    return NULL;
}
