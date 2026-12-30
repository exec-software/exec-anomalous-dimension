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
    // Use more than a full region of each kind of storage. Failure must
    // return control to this test even if a delete stops releasing bytes.
    for (unsigned i = 0; i < 320; ++i) {
        auto *value = new (std::nothrow) item;
        auto *array = new (std::nothrow) item[3];
        auto *lines = new (std::nothrow) line[2];
        observed = value;
        observed = array;
        observed = lines;
        if (!value || !array || !lines || reinterpret_cast<uintptr_t>(lines) % 64 ||
                value->value != 42 || array[2].value != 42 || lines[1].value != 43)
            return 19;
        delete[] array;
        delete value;
        delete[] lines;
    }
    if (destroyed != 5 + 320 * 4)
        return 22;

    // GNU's freestanding <cstdlib> omits the allocation names. The C
    // entry points remain available through <stdlib.h> in either profile.
#ifdef ANOMALOUS_FREESTANDING_CSTDLIB
    auto *raw = static_cast<unsigned char *>(std::calloc(3, sizeof(unsigned char)));
    void *empty = std::malloc(0);
    if (!raw || raw[2] || !empty)
        return 20;
    raw[2] = 77;
    raw = static_cast<unsigned char *>(std::realloc(raw, 67));
    if (!raw || raw[2] != 77)
        return 23;
    std::free(raw);
    std::free(empty);
    void *buffer = std::aligned_alloc(64, 64);
    if (!buffer || reinterpret_cast<uintptr_t>(buffer) % 64)
        return 21;
    std::free(buffer);
    for (unsigned i = 0; i < 128; ++i) {
        void *sized = ::operator new(64, std::nothrow);
        if (!sized)
            return 24;
        ::operator delete(sized, std::size_t{64});
        void *aligned_array = ::operator new[](128, std::align_val_t{64}, std::nothrow);
        if (!aligned_array)
            return 25;
        ::operator delete[](aligned_array, std::size_t{128}, std::align_val_t{64});
    }
#else
    void *raw = ::malloc(3);
    if (!raw)
        return 20;
    ::free(raw);
#endif
    observed = nullptr;
    nyrt_context_end();
    nyrt_context_begin(0, nullptr);
    void *page = ::operator new(sizeof region, std::nothrow);
    if (!page || ::operator new(1, std::nothrow) ||
            ::operator new[](64, std::align_val_t{64}, std::nothrow) ||
            nyrt_heap_used() != sizeof region)
        return 26;
    ::operator delete(page);
    page = ::operator new[](sizeof region, std::nothrow);
    if (!page)
        return 27;
    ::operator delete[](page);
    nyrt_context_end();
    nyrt_heap_init(nullptr, 0);
    return 0;
}
