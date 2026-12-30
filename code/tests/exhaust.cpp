// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <new>
#include <stdint.h>

extern "C" void nyrt_context_begin(int argc, const char *const *argv) noexcept;
extern "C" void nyrt_heap_init(void *base, uint64_t size) noexcept;

extern "C" int test_main(void) {
    alignas(16) static unsigned char region[4096];
    nyrt_heap_init(region, sizeof region);
    nyrt_context_begin(0, nullptr);

    // A new expression may be elided. Call the actual allocation function
    // indirectly so even an optimized test must pass through nyrt_fail.
    void *(*volatile allocate)(std::size_t) = &::operator new;
    return allocate(sizeof region + 1) ? 1 : 2;
}
