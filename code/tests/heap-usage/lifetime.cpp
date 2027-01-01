// Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <cstdlib>
#include <new>

// Make each allocation observable even in an optimized build.
static void *volatile observed;

struct lifetime {
    unsigned char *held;
    lifetime() : held(new unsigned char[17]) {
        observed = held;
        std::puts("init");
    }
    ~lifetime() {
        delete[] held;
        std::puts("destroy");
    }
};
static lifetime task;

static void normal() {
    // Registered after task, so all 17 constructor bytes are still live.
    observed = ::operator new(41);
    std::puts("normal");
}

static void quick() {
    observed = new (std::nothrow) unsigned char[53];
    if (!observed)
        std::_Exit(91);
    std::puts("quick");
}

int main() {
    struct triple { unsigned char bytes[3]; };
    auto *small = new triple;
    observed = small;
    delete small;
    if (::operator new(262145, std::nothrow) || std::atexit(normal) || std::at_quick_exit(quick))
        return 92;
    std::puts("main");
    switch (std::getchar()) {
    case 'r': return 0;
    case 'e': std::exit(-37);
    case 'q': std::quick_exit(42);
    case 'x': std::_Exit(65537);
    case 'a': std::abort();
    default: return 93;
    }
}
