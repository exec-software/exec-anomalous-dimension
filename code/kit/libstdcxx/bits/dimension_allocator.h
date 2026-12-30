// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#pragma once
#include <bits/stl_algobase.h>
// The GNU freestanding profile omits the allocator declarations and three
// failure functions the container headers require. Match its other checked
// operations, which use the vessel's non-returning termination hook.
namespace std {
    template<class T> class allocator;
    template<> class allocator<void>;
    [[noreturn]] inline void __throw_bad_array_new_length() { std::__terminate(); }
    [[noreturn]] inline void __throw_bad_alloc() { std::__terminate(); }
    [[noreturn]] inline void __throw_length_error(const char*) { std::__terminate(); }
}
#include <bits/allocator.h>
