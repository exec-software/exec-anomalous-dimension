// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <stdlib.h>
#include <new>

static_assert(__STDCPP_DEFAULT_NEW_ALIGNMENT__ == 16);
const std::nothrow_t std::nothrow{};
extern "C" [[noreturn]] void nyrt_fail(const char *reason) noexcept;

// The target disables exceptions. Ordinary new reports exhaustion through
// the vessel failure hook. Only std::nothrow overloads return a null pointer.
static void *require_storage(void *pointer) {
    if (!pointer)
        nyrt_fail("C++ vessel allocation failed");
    return pointer;
}

void *operator new(size_t size) {
    return require_storage(malloc(size));
}

void *operator new[](size_t size) {
    return require_storage(malloc(size));
}

void *operator new(size_t size, const std::nothrow_t &) noexcept {
    return malloc(size);
}

void *operator new[](size_t size, const std::nothrow_t &) noexcept {
    return malloc(size);
}

void *operator new(size_t size, std::align_val_t alignment) {
    return require_storage(aligned_alloc(static_cast<size_t>(alignment), size));
}

void *operator new[](size_t size, std::align_val_t alignment) {
    return require_storage(aligned_alloc(static_cast<size_t>(alignment), size));
}

void *operator new(size_t size, std::align_val_t alignment, const std::nothrow_t &) noexcept {
    return aligned_alloc(static_cast<size_t>(alignment), size);
}

void *operator new[](size_t size, std::align_val_t alignment, const std::nothrow_t &) noexcept {
    return aligned_alloc(static_cast<size_t>(alignment), size);
}

// Delete expressions still destroy each object. All storage in this
// single-threaded region is reclaimed together at nyrt_context_end.
void operator delete(void *) noexcept {}
void operator delete[](void *) noexcept {}
void operator delete(void *, size_t) noexcept {}
void operator delete[](void *, size_t) noexcept {}
void operator delete(void *, const std::nothrow_t &) noexcept {}
void operator delete[](void *, const std::nothrow_t &) noexcept {}
void operator delete(void *, std::align_val_t) noexcept {}
void operator delete[](void *, std::align_val_t) noexcept {}
void operator delete(void *, size_t, std::align_val_t) noexcept {}
void operator delete[](void *, size_t, std::align_val_t) noexcept {}
void operator delete(void *, std::align_val_t, const std::nothrow_t &) noexcept {}
void operator delete[](void *, std::align_val_t, const std::nothrow_t &) noexcept {}
