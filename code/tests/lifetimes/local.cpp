// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <cstdlib>

// Exercise the guard ABI directly for the recursion check. Recursively
// initializing a C++ function-local static is undefined in the language.
extern "C" int __cxa_guard_acquire(unsigned long long *);
extern "C" void __cxa_guard_abort(unsigned long long *);

static int created, destroyed;
struct item {
    item() { ++created; }
    ~item() { ++destroyed; }
};

template<int n> static void fill() {
    static item value;
    if constexpr (n > 1)
        fill<n - 1>();
}

static void report() { std::printf("items %d %d\n", created, destroyed); }
static void empty() {}

int main() {
    if (std::atexit(report))
        return 1;
    for (int i = 1; i < 32; ++i)
        if (std::atexit(empty))
            return 2;
    if (!std::atexit(empty))
        return 3;
    fill<32>();
    fill<32>();
    switch (std::getchar()) {
    case 'd':
        fill<33>();
        return 4;
    case 'g': {
        unsigned long long guard = 0;
        if (!__cxa_guard_acquire(&guard))
            return 5;
        __cxa_guard_abort(&guard);
        if (!__cxa_guard_acquire(&guard))
            return 6;
        return __cxa_guard_acquire(&guard);
    }
    default:
        return created == 32 ? 0 : 7;
    }
}
