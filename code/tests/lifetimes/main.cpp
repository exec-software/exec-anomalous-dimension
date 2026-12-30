// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <cstdlib>

extern "C" int register_handlers(void);
const char *open_cache();

constinit int sequence = 40;

struct start {
    start() { std::printf("start %d\n", ++sequence); }
    ~start() { std::puts("finish"); }
};
static start first;

struct scope {
    ~scope() { std::puts("leave main"); }
};

int main(int argc, char **argv) {
    std::puts("main");
    scope owner;
    if (argc != 2 || register_handlers())
        return 91;
    // The C callback must run between the local and global destructors.
    const char *name = open_cache();
    if (open_cache() != name || sequence != 43)
        return 92;
    std::puts(name);
    std::fflush(stdout);
    switch (argv[1][0]) {
    case 'e': std::exit(17);
    case 'q': std::quick_exit(18);
    case 'x': std::_Exit(19);
    default: return 0;
    }
}
