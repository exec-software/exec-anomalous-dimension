// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// The freestanding GNU headers terminate on failed checked operations.
// Use the vessel's normal failure path without linking an exception runtime.
extern "C" [[noreturn]] void nyrt_fail(const char *reason) noexcept;

#ifndef __cpp_exceptions
namespace std {
    [[noreturn]] void terminate() noexcept {
        nyrt_fail("C++ vessel terminated");
    }
}

#endif

extern "C" [[noreturn]] void __cxa_pure_virtual() {
    nyrt_fail("C++ pure virtual call");
}

extern "C" [[noreturn]] void __cxa_deleted_virtual() {
    nyrt_fail("C++ deleted virtual call");
}
