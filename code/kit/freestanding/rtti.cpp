// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <typeinfo>
#include <string.h>
#include "private_typeinfo.h"

static_assert(sizeof(std::type_info) == 2 * sizeof(void *));
extern "C" [[noreturn]] void nyrt_fail(const char *reason) noexcept;

namespace std {
    bool type_info::same_incomplete_pointer(const type_info &other) const noexcept {
        // P and M are the Itanium encodings for pointers and member pointers.
        // Both descriptors extend type_info with libc++abi's pointer flags.
        using pointer = __cxxabiv1::__pbase_type_info;
        if ((*type_name != 'P' && *type_name != 'M') || *type_name != *other.type_name)
            return false;
        const auto flags = static_cast<const pointer &>(*this).__flags |
                           static_cast<const pointer &>(other).__flags;
        if (!(flags & (pointer::__incomplete_mask | pointer::__incomplete_class_mask)))
            return false;
        // Never join same-spelling types from different anonymous namespaces
        // or from functions with internal linkage.
        const char *base = type_name;
        while (*base && strchr("PMKVr", *base)) ++base;
        return strncmp(base, "ZL", 2) && !strstr(type_name, "12_GLOBAL__N_1") &&
               !strcmp(type_name, other.type_name);
    }

    size_t type_info::hash_code() const noexcept {
        // Complete and incomplete views of the same pointer must hash alike.
        size_t value = 0;
        for (const unsigned char *p = reinterpret_cast<const unsigned char *>(type_name); *p; ++p)
            value = 31 * value + *p;
        return value;
    }

    bool type_info::before(const type_info &other) const noexcept {
        if (this == &other) return false;
        if (int order = strcmp(type_name, other.type_name)) return order < 0;
        return !same_incomplete_pointer(other) &&
               reinterpret_cast<size_t>(this) < reinterpret_cast<size_t>(&other);
    }
}

#ifndef __cpp_exceptions
// Only the failed task terminates in the RTTI-only profile.
extern "C" [[noreturn]] void __cxa_bad_cast() {
    nyrt_fail("C++ bad_cast");
}

extern "C" [[noreturn]] void __cxa_bad_typeid() {
    nyrt_fail("C++ bad_typeid");
}

#else
extern "C" [[noreturn]] void __cxa_bad_cast() { throw std::bad_cast(); }
extern "C" [[noreturn]] void __cxa_bad_typeid() { throw std::bad_typeid(); }
#endif

extern "C" [[noreturn]] void __abort_message(const char *, ...) {
    nyrt_fail("C++ ABI assertion failed");
}
