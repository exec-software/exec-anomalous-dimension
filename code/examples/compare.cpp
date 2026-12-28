// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <stddef.h>
#include <stdint.h>

// C++23's uz suffix gives the loop index the same type as the extent.
// The first difference can be the terminator of the shorter string.
static constexpr bool equal_bytes(const char *left, const char *right, size_t extent) {
    for (auto index = 0uz; index < extent; ++index) {
        if (left[index] != right[index])
            return false;
    }
    return true;
}

static_assert(equal_bytes("", "", 1));
static_assert(!equal_bytes("hell", "hello", 5));
static_assert(!equal_bytes("hello", "hell", 6));

extern "C" int64_t anomalous_compare_bytes(const char *left, const char *right, size_t extent) {
    return equal_bytes(left, right, extent);
}
