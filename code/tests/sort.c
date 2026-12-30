/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdlib.h>

struct record {
    unsigned char key;
    unsigned char tag[2];
};

static int by_key(const void *left, const void *right) {
    const struct record *a = left, *b = right;
    return a->key - b->key;
}

/* Search with an integer key rather than a complete record. */
static int lookup(const void *key, const void *element) {
    const struct record *item = element;
    return *(const int *)key - item->key;
}

int test_sort(void) {
    struct record items[] = {{8, {'C', 'c'}}, {3, {'A', 'a'}}, {5, {'B', 'b'}}};
    const struct record *records = items;
    int key = 5;
    size_t count = 3, size = sizeof *items;
    int (*compare)(const void *, const void *) = lookup;
    void *(*find)(const void *, const void *, size_t, size_t,
                  int (*)(const void *, const void *)) = bsearch;
#if __STDC_VERSION__ >= 202311L
    static_assert(_Generic(bsearch(&key, items, count, size, lookup), void *: 1, default: 0));
    static_assert(_Generic(bsearch(&key, records, count, size, lookup), const void *: 1, default: 0));
    static_assert(_Generic((bsearch)(&key, records, count, size, lookup), void *: 1, default: 0));
#else
    _Static_assert(_Generic(bsearch(&key, records, count, size, lookup), void *: 1, default: 0),
                   "C17 uses the ordinary function");
#endif
    qsort(items, count, size, by_key);
    if (items[0].key != 3 || items[0].tag[1] != 'a' ||
        items[1].key != 5 || items[1].tag[0] != 'B' ||
        items[2].key != 8 || items[2].tag[1] != 'c')
        return 1;
    const int *keys = &key;
    if (bsearch(keys++, records++, count++, size++, compare) != items + 1 ||
        keys != &key + 1 || records != items + 1 || count != 4 || size != sizeof *items + 1)
        return 2;
    key = 8;
    if (find(&key, items, 3, sizeof *items, lookup) != items + 2)
        return 3;
    key = 7;
    return bsearch(&key, items, 3, sizeof *items, lookup) ? 4 : 0;
}
