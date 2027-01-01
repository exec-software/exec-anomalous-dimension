// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <typeinfo>

static_assert(sizeof(std::type_info) == 2 * sizeof(void *));
extern "C" [[noreturn]] void nyrt_fail(const char *reason) noexcept;

namespace std {
    exception::~exception() noexcept = default;
    const char *exception::what() const noexcept { return "std::exception"; }
}

// The target has no C++ unwinder. Only the failed task terminates.
extern "C" [[noreturn]] void __cxa_bad_cast() {
    nyrt_fail("C++ bad_cast");
}

extern "C" [[noreturn]] void __cxa_bad_typeid() {
    nyrt_fail("C++ bad_typeid");
}

extern "C" [[noreturn]] void __abort_message(const char *, ...) {
    nyrt_fail("C++ ABI assertion failed");
}
