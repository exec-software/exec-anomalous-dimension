// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <stddef.h>
#include <stdint.h>
#include <cstring>
#include <new>
#if __has_include(<span>)
#include <span>
#endif

// C++23's uz suffix gives the loop index the same type as the extent.
// The first difference can be the terminator of the shorter string.
static constexpr bool equal_bytes(const char *left, const char *right, size_t extent) {
#if __has_include(<span>)
    // Only the snapshot has a known extent. Stop at the first difference
    // before reading beyond a shorter, NUL-terminated right operand.
    for (char value : std::span{left, extent}) {
        if (value != *right++)
            return false;
    }
#else
    for (auto index = 0uz; index < extent; ++index) {
        if (left[index] != right[index])
            return false;
    }
#endif
    return true;
}

static_assert(equal_bytes("", "", 1));
static_assert(!equal_bytes("hell", "hello", 5));
static_assert(!equal_bytes("hello", "hell", 6));

extern "C" int64_t anomalous_compare_bytes(const char *left, const char *right, size_t extent) {
    // Demonstrate owning a copy of the borrowed receive buffer inside the
    // shared NIL region. Each deletion releases its slots for the next call.
    auto *snapshot = new (std::nothrow) char[extent];
    if (!snapshot)
        return 0;
    std::memcpy(snapshot, left, extent);
    const bool same = equal_bytes(snapshot, right, extent);
    std::memset_explicit(snapshot, 0, extent);
    delete[] snapshot;
    return same;
}
