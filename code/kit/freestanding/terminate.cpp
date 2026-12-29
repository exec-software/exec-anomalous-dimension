// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// The freestanding GNU headers terminate on failed checked operations.
// Use the vessel's normal failure path without linking an exception runtime.
extern "C" [[noreturn]] void nyrt_fail(const char *reason) noexcept;

namespace std {
    [[noreturn]] void terminate() noexcept {
        nyrt_fail("C++ vessel terminated");
    }
}
