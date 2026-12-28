// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <stdint.h>
#include <stdlib.h>
#include <cstdlib>
#include <new>

extern "C" void nyrt_context_begin(int argc, const char *const *argv) noexcept;
extern "C" void nyrt_context_end() noexcept;
extern "C" void nyrt_heap_init(void *base, uint64_t size) noexcept;
extern "C" uint64_t nyrt_heap_used() noexcept;

static unsigned destroyed;
struct item {
    unsigned value = 42;
    ~item() { ++destroyed; }
};
struct alignas(64) line {
    unsigned value = 43;
};

// Escape pointers across allocation and deletion to exercise the actual
// runtime even when Clang can fold the values and destructor side effects.
static const void *volatile observed;

extern "C" int test_cpp_alloc() {
    alignas(16) static unsigned char region[4096];
    nyrt_heap_init(region, sizeof region);
    nyrt_context_begin(0, nullptr);
    destroyed = 0;
    auto *one = new item;
    observed = one;
    if (one->value != 42 || reinterpret_cast<uintptr_t>(one) % 16)
        return 12;
    delete one;
    auto *many = new item[3];
    observed = many;
    if (many[2].value != 42)
        return 13;
    delete[] many;
    if (destroyed != 4)
        return 14;

    auto *aligned = new line[2];
    observed = aligned;
    if (reinterpret_cast<uintptr_t>(aligned) % 64 || aligned[1].value != 43)
        return 15;
    const auto used = nyrt_heap_used();
    delete[] aligned;
    if (!used || nyrt_heap_used() != used)
        return 16;

    auto *block = new (std::nothrow) line;
    observed = block;
    if (!block || reinterpret_cast<uintptr_t>(block) % 64 || block->value != 43)
        return 17;
    delete block;
    alignas(item) unsigned char bytes[sizeof(item)];
    auto *placed = new (bytes) item;
    placed->~item();
    if (destroyed != 5)
        return 18;
    const auto before = nyrt_heap_used();
    if (::operator new(sizeof region, std::nothrow) ||
            ::operator new[](sizeof region, std::align_val_t{64}, std::nothrow) ||
            nyrt_heap_used() != before)
        return 19;

    // GNU's freestanding <cstdlib> omits the allocation names. The C
    // entry points remain available through <stdlib.h> in either profile.
#ifdef ANOMALOUS_FREESTANDING_CSTDLIB
    auto *raw = static_cast<unsigned char *>(std::calloc(3, sizeof(unsigned char)));
    void *empty = std::malloc(0);
    if (!raw || raw[2] || !empty)
        return 20;
    std::free(raw);
    std::free(empty);
    void *buffer = std::aligned_alloc(64, 64);
    if (!buffer || reinterpret_cast<uintptr_t>(buffer) % 64)
        return 21;
    std::free(buffer);
    void *sized = ::operator new(3);
    ::operator delete(sized, std::size_t{3});
#else
    void *raw = ::malloc(3);
    if (!raw)
        return 20;
    ::free(raw);
#endif
    observed = nullptr;
    nyrt_context_end();
    nyrt_heap_init(nullptr, 0);
    return 0;
}
