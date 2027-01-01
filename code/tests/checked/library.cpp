// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include "requests.hpp"
#include <stdexcept>

#if defined(__ANOMALOUS__) && defined(_GLIBCXX_RELEASE)
#error The archive must use the bundled headers
#endif

// Keep container definitions in the caller. Check the shared exception ABI
// both when a callback fails and when the archive raises its own error.
int dispatch(inventory &items, int field, std::size_t index, int &rejected) {
    try {
        return lookup(items, field, index);
    } catch (const std::logic_error &error) {
        if (*error.what()) ++rejected;
        throw;
    }
}

[[noreturn]] void report(int change, const char *message) {
    if (change < 0) throw std::underflow_error(message);
    if (change > 0) throw std::overflow_error(message);
    throw std::range_error(message);
}
