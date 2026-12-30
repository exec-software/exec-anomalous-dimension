// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <string.h>

constexpr std::uint8_t combine_bytes() {
    std::byte value{0x13};
    value <<= 3;
    value |= std::byte{0x05};
    value &= ~std::byte{0x80};
    value ^= std::byte{0x01};
    value >>= 1;
    return std::to_integer<std::uint8_t>(value);
}
static_assert(combine_bytes() == 14);
static_assert(sizeof(std::uintptr_t) == sizeof(void *));

extern "C" int test_cpp_strings() {
    char text[] = "prefix.suffix";
    const char *view = text;
    static_assert(__is_same(decltype(std::memchr(view, '.', 6)), const void *));
    static_assert(__is_same(decltype(std::memchr(text, '.', 6)), void *));
    static_assert(__is_same(decltype(std::strchr(view, '.')), const char *));
    static_assert(__is_same(decltype(std::strrchr(view, '.')), const char *));
    static_assert(__is_same(decltype(std::strpbrk(view, ".")), const char *));
    static_assert(__is_same(decltype(std::strstr(view, ".")), const char *));
    char *(*find)(char *, int) = std::strchr;
    const char *(*find_const)(const char *, int) = ::strchr;
    if (find(text, '.') != text + 6 || find_const(view, '.') != text + 6 ||
        std::memchr(view, '.', sizeof text) != text + 6 ||
        std::strstr(view, "suffix") != text + 7)
        return 1;
    char *dot = std::strpbrk(text, ".:");
    if (dot != text + 6 || std::strrchr(text, 'x') != text + 12)
        return 2;
    *dot = 0;
    char buffer[14]{};
    std::size_t limit = sizeof buffer - 1;
    if (std::strncpy(buffer, text, limit) != buffer || std::strlen(buffer) != 6 ||
        std::strncmp(buffer, "prefix", 7) != 0)
        return 3;
    return std::strcat(buffer, dot + 1) == buffer && !std::strcmp(buffer, "prefixsuffix") ? 0 : 4;
}
