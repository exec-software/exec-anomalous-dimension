// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <cstdlib>

extern "C" int test_sort();
static int descending(const void *left, const void *right) {
    const int a = *static_cast<const int *>(left), b = *static_cast<const int *>(right);
    return (a < b) - (a > b);
}

int main() {
    if (int result = test_sort())
        return result;
    int values[] = {3, -5, 9, 3, 0};
    const int *view = values;
    const int key = 3;
    std::qsort(values, 5, sizeof(int), descending);
#if __cplusplus > 202302L
    using Result = const void *;
#else
    using Result = void *;
#endif
    static_assert(__is_same(decltype(std::bsearch(&key, view, 5, sizeof(int), descending)), Result));
    static_assert(__is_same(decltype(::bsearch(&key, values, 5, sizeof(int), descending)), void *));
    using Compare = int (*)(const void *, const void *);
    Result (*find)(const void *, const void *, std::size_t, std::size_t, Compare) = std::bsearch;
    auto result = static_cast<int *>(std::bsearch(&key, values, 5, sizeof(int), descending));
    if ((result != values + 1 && result != values + 2) || *result != key ||
        values[0] != 9 || values[1] != 3 || values[2] != 3 || values[3] || values[4] != -5)
        return 5;
    const int last = -5;
    if (find(&last, view, 5, sizeof(int), descending) != view + 4)
        return 6;
    return std::puts("C and C++ sort and search passed") < 0 ? 7 : 0;
}
