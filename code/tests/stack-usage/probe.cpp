// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <cstdlib>

// Keep the writes in a separate frame. A later console call must not use
// the scratch array as part of its own frame or extend its lifetime.
template<unsigned bytes>
__attribute__((noinline)) static void touch(unsigned char value) {
    volatile unsigned char scratch[bytes];
    for (unsigned i = 0; i < bytes; ++i)
        scratch[i] = value;
    if (scratch[0] != value || scratch[bytes - 1] != value)
        std::abort();
}

#ifndef DEEP
int main() {
    touch<1536>(0x33);
    std::puts("small");
    return 17;
}
#else
// Exercise the initialized-data entry wrapper as well as C++ startup.
static volatile int generation = 41;

struct lifetime {
    int mode;
    lifetime() : mode(std::getchar()) {
        if (generation != 41) std::abort();
        generation = 42;
        if (mode == 'i') touch<12288>(0x33);
        std::puts("init");
    }
    ~lifetime() {
        if (mode == 'd') touch<45056>(0x33);
        std::puts("destroy");
    }
};

static lifetime task;

int main() {
    std::puts("main");
    switch (task.mode) {
    case 'i': return 11;
    case 'm': touch<20480>(0x33); return 65537;
    case 'd': std::exit(-37);
    case 'c': touch<32768>(0xa5); return 23;
    case 'f': touch<49152>(0x33); std::abort();
    case 'r': return 0;
    default: return 99;
    }
}
#endif
