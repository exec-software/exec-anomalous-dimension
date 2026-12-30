// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>

#ifdef TEST_CXX_ATOMICS
#include <atomic>
static_assert(sizeof(std::atomic<unsigned>) == 4 && std::atomic<unsigned>::is_always_lock_free);
constinit std::atomic<unsigned> total{7};
#endif

extern "C" {
    extern unsigned char table[];
    extern const char title[];
    extern unsigned visits;
    unsigned current_sequence(void);
    int update(int);
    alignas(128) constinit char line[] = "state ?";
}

// Resolve four different destinations across translation units before launch.
struct State {
    const char *label;
    unsigned char *byte;
    unsigned *count;
    int (*apply)(int);
};
constinit State state{title, table, &visits, update};

static void report() {
#ifdef TEST_CXX_ATOMICS
    if (total.load(std::memory_order_relaxed) != 50)
        std::_Exit(90);
#endif
    if (*state.count != 1 || *state.byte != 0x7e || state.apply || std::puts(line) == EOF)
        std::_Exit(91);
}

int main(int argc, char **argv) {
    if (argc != 1 || argv[1] || std::strcmp(argv[0], "data") || std::strcmp(line, "state ?"))
        return 1;
    if (state.label != title || std::strcmp(state.label, "state") ||
        state.byte != table || state.count != &visits || state.apply != update ||
        reinterpret_cast<std::uintptr_t>(table) % 64)
        return 2;
    int ch = std::getchar();
    if (state.apply(ch == EOF ? '-' : ch))
        return 3;
    const unsigned sample = current_sequence();
    if (sample != 42)
        return 4;
#ifdef TEST_CXX_ATOMICS
    // Cross the language boundary with the value, keeping each atomic in its own language.
    unsigned prior = total.fetch_add(sample, std::memory_order_relaxed);
    if (prior != 7 || total.compare_exchange_strong(prior, 0, std::memory_order_relaxed) ||
        prior != 49 || !total.compare_exchange_strong(prior, 50, std::memory_order_relaxed))
        return 5;
#endif
    if (std::atexit(report))
        return 6;
    state.apply = nullptr;
    if (ch == '!')
        std::exit(29);
    return 0;
}
