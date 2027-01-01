// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <typeinfo>
#include <stdlib.h>
#include <new>
#include "cxxabi.h"
#include "cxa_handlers.h"
#include "fallback_malloc.h"

extern "C" [[noreturn]] void nyrt_fail(const char *) noexcept;

namespace std {
    // Each console task has its own zero-initialized state and one thread.
    static terminate_handler handler;
    static bool terminating;
    static void default_terminate() { nyrt_fail("C++ vessel terminated"); }
    terminate_handler get_terminate() noexcept { return handler ? handler : default_terminate; }
    terminate_handler set_terminate(terminate_handler next) noexcept {
        auto previous = get_terminate();
        handler = next;
        return previous;
    }
    void __terminate(terminate_handler selected) noexcept {
        if (!terminating && selected) {
            terminating = true;
            try { selected(); } catch (...) {}
        }
        nyrt_fail("C++ vessel terminated");
    }
    [[noreturn]] void terminate() noexcept { __terminate(get_terminate()); }
    // libc++abi saves this legacy slot even in C++23 programs.
    unexpected_handler get_unexpected() noexcept { return terminate; }
    void __unexpected(unexpected_handler) { terminate(); }
    int uncaught_exceptions() noexcept { return __cxxabiv1::__cxa_uncaught_exceptions(); }
}

namespace __cxxabiv1 {
    // Throwing bad_alloc must still work when the shared arena is full.
    // Keep two small slots outside it for nested failures. Larger objects
    // and further exhaustion take libc++abi's normal terminate path.
    struct alignas(16) slot { unsigned char data[512]; bool used; };
    static slot emergency[2];

    void *__aligned_malloc_with_fallback(size_t size) {
        if (void *block = aligned_alloc(16, size)) return block;
        for (auto &item : emergency) {
            if (!item.used && size <= sizeof(item.data)) {
                item.used = true;
                return item.data;
            }
        }
        return nullptr;
    }
    void __aligned_free_with_fallback(void *ptr) {
        for (auto &item : emergency) {
            if (ptr == item.data) {
                item.used = false;
                return;
            }
        }
        free(ptr);
    }
}

extern "C" void __cxa_throw_bad_array_new_length() {
    throw std::bad_array_new_length();
}
