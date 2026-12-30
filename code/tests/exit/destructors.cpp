// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <cstdlib>

struct Local {
    ~Local() { std::puts("C++ automatic"); }
};

static void normal() { std::puts("C++ normal"); }

static void quick() {
    std::puts("C++ quick");
    std::fflush(stdout);
}

int main() {
    Local local;
    if (std::atexit(normal) || std::at_quick_exit(quick))
        return 97;

    switch (std::getchar()) {
    case 'r': return EXIT_SUCCESS;
    case 'e': std::exit(EXIT_FAILURE);
    case 'q': std::quick_exit(23);
    case 'x': std::_Exit(24);
    case 'a': std::abort();
    default: return 98;
    }
}
