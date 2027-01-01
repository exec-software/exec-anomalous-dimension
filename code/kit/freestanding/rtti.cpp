// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <typeinfo>

static_assert(sizeof(std::type_info) == 2 * sizeof(void *));
extern "C" [[noreturn]] void nyrt_fail(const char *reason) noexcept;

#ifndef __cpp_exceptions
namespace std {
    exception::~exception() noexcept = default;
    const char *exception::what() const noexcept { return "std::exception"; }
}

// Only the failed task terminates in the RTTI-only profile.
extern "C" [[noreturn]] void __cxa_bad_cast() {
    nyrt_fail("C++ bad_cast");
}

extern "C" [[noreturn]] void __cxa_bad_typeid() {
    nyrt_fail("C++ bad_typeid");
}

#else
extern "C" [[noreturn]] void __cxa_bad_cast() { throw std::bad_cast(); }
extern "C" [[noreturn]] void __cxa_bad_typeid() { throw std::bad_typeid(); }
#endif

extern "C" [[noreturn]] void __abort_message(const char *, ...) {
    nyrt_fail("C++ ABI assertion failed");
}
