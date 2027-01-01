// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#pragma once
#include <bits/stl_algobase.h>
// The GNU freestanding profile omits the allocator declarations and three
// failure functions the container headers require. When exceptions are
// enabled, bits/functexcept.h selects the throwing versions instead.
namespace std {
    template<class T> class allocator;
    template<> class allocator<void>;
#ifndef __cpp_exceptions
    [[noreturn]] inline void __throw_bad_array_new_length() { std::__terminate(); }
    [[noreturn]] inline void __throw_bad_alloc() { std::__terminate(); }
    [[noreturn]] inline void __throw_length_error(const char*) { std::__terminate(); }
#endif
}
#include <bits/allocator.h>
