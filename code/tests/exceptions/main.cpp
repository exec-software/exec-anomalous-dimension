// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include "probe.h"
#include <cstdio>
#include <cstdlib>
#include <exception>
#include <new>
#include <typeinfo>

#if !defined(__cpp_exceptions) || !defined(__cpp_rtti)
#error This test needs both exception handling and RTTI
#endif

static int cleanup() {
    trace normal;
    if (outer(normal, false) != 42 || normal.order != 21 || normal.depths || normal.destroyed)
        return 10;

    trace thrown;
    detail *saved = nullptr;
    try {
        try {
            outer(thrown, true);
            return 11;
        } catch (detail &base) {
            if (thrown.order != 21 || thrown.depths != 11 || thrown.destroyed || std::uncaught_exceptions())
                return 12;
            if (typeid(base) != typeid(fault) || base.read() != 23 || base.value != 19)
                return 13;
            saved = &base;
            base.value = 29;
            throw;
        }
    } catch (const fault &again) {
        if (saved != static_cast<const detail *>(&again) ||
            static_cast<const void *>(saved) == static_cast<const void *>(&again) ||
            again.value != 29 || thrown.destroyed || std::uncaught_exceptions())
            return 14;
    }
    if (thrown.destroyed != 1 || std::uncaught_exceptions())
        return 15;
    return std::printf("cleanup %d/%d %d/%d rethrow %d\n", normal.order, normal.depths,
                       thrown.order, thrown.depths, thrown.destroyed) < 0 ? 16 : 0;
}

static int failed_rtti() {
    detail value;
    detail *object = source(&value);
    detail *empty = source(nullptr);
    try {
        (void)dynamic_cast<fault &>(*object);
        return 20;
    } catch (const std::bad_cast &) {
    }
    try {
        (void)typeid(*empty);
        return 21;
    } catch (const std::bad_typeid &) {
    }
    if (std::uncaught_exceptions())
        return 22;
    return std::puts("caught bad_cast bad_typeid") < 0 ? 23 : 0;
}

static int reject(const void *, const void *) { throw 37; }

static int callbacks() {
    int values[] = {3, 1, 2};
    try {
        std::qsort(values, 3, sizeof(int), reject);
        return 71;
    } catch (int error) {
        if (error != 37 || std::uncaught_exceptions())
            return 72;
    }

    // An interrupted sort leaves the array in an unspecified order. Use a
    // separate sorted input and respect hosts that declare bsearch noexcept.
    const int sorted[] = {1, 2, 3};
    const int key = 2;
    if constexpr (!noexcept(std::bsearch(&key, sorted, 3, sizeof(int), reject))) {
        try {
            (void)std::bsearch(&key, sorted, 3, sizeof(int), reject);
            return 73;
        } catch (int error) {
            if (error != 37 || std::uncaught_exceptions())
                return 74;
        }
    }
    return 0;
}

static int reuse() {
    // The thrown payloads alone exceed the expanded vessel's 256 KiB arena.
    constexpr int count = 257;
    for (int n = 0; n < count; ++n) {
        try {
            issue(n);
            return 30;
        } catch (const ticket &item) {
            if (item.number != n || std::uncaught_exceptions())
                return 31;
        }
    }
    try {
        issue(-1);
        return 32;
    } catch (const detail &) {
        return 33;
    } catch (...) {
        if (std::uncaught_exceptions())
            return 34;
    }
    return std::printf("reused %d and caught unknown\n", count) < 0 ? 35 : 0;
}

static int cached(int &attempts) {
    static int value = [&] {
        if (++attempts == 1)
            issue(51);
        return attempts;
    }();
    return value;
}

static int retry() {
    int attempts = 0;
    try {
        cached(attempts);
        return 50;
    } catch (const ticket &item) {
        if (item.number != 51)
            return 51;
    }
    if (cached(attempts) != 2 || cached(attempts) != 2 || attempts != 2)
        return 52;
    return std::printf("static initialized in %d attempts\n", attempts) < 0 ? 53 : 0;
}

static void *request() {
#ifdef __ANOMALOUS__
    return ::operator new(1);
#else
    // Exercise the same nested handlers without exhausting the Linux host.
    throw std::bad_alloc();
#endif
}

static int exhaustion() {
#ifdef __ANOMALOUS__
    void *arena = ::operator new(256 * 1024, std::nothrow);
    if (!arena) return 60;
#endif
    // Keep both exceptions live, then repeat to check that both slots return.
    for (int pass = 0; pass < 2; ++pass) {
        try {
            ::operator delete(request());
            return 61;
        } catch (const std::bad_alloc &first) {
            try {
                ::operator delete(request());
                return 62;
            } catch (const std::bad_alloc &second) {
                if (&first == &second || std::uncaught_exceptions())
                    return 63;
            }
        }
    }
#ifdef __ANOMALOUS__
    ::operator delete(arena);
#endif
    return std::puts("caught nested bad_alloc twice") < 0 ? 64 : 0;
}

static void forbidden() noexcept { issue(-2); }

int main() {
    switch (std::getchar()) {
    case 'm':
        issue(-3);
        return 40;
    case 'n':
        try {
            forbidden();
        } catch (...) {
            return 41;
        }
        return 42;
    }
    if (int error = cleanup()) return error;
    if (int error = failed_rtti()) return error;
    if (int error = callbacks()) return error;
    if (int error = retry()) return error;
    if (int error = exhaustion()) return error;
    return reuse();
}
