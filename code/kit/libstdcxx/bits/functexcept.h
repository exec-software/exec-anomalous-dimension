// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#pragma once
#include <bits/c++config.h>
#if defined(__cpp_exceptions) && !_GLIBCXX_HOSTED && (_GLIBCXX_RELEASE == 13 || _GLIBCXX_RELEASE == 14)
// The freestanding GNU functions call terminate even with exceptions enabled.
// Dispatch to the kit's out-of-line helpers without including string or
// container headers while the vendor is still defining their prerequisites.
#include <bits/exception_defines.h>
namespace std {
    [[noreturn]] void __throw_bad_alloc();
    [[noreturn]] void __throw_bad_array_new_length();
    [[noreturn]] void __throw_invalid_argument(const char *);
    [[noreturn]] void __throw_length_error(const char *);
    [[noreturn]] void __throw_logic_error(const char *);
    [[noreturn]] void __throw_out_of_range(const char *);
    [[noreturn]] void __throw_out_of_range_fmt(const char *, ...) __attribute__((format(printf, 1, 2)));
    [[noreturn]] void __throw_runtime_error(const char *);
    [[noreturn]] void __throw_overflow_error(const char *);
}
#else
#include_next <bits/functexcept.h>
#endif
