// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cerrno>
#include <cstdlib>
#include <limits.h>

extern "C" int test_cpp_integer(void) {
    const char text[] = " -0b101!";
    char *end = nullptr;
    errno = EINVAL;
    if (std::strtol(text, &end, 0) != -5 || end != text + 7 || errno != EINVAL ||
        std::strtoll("-0X80", nullptr, 16) != -128 || errno != EINVAL)
        return 1;
    if (std::strtoul("-2", nullptr, 10) != ULONG_MAX - 1 ||
        std::strtoull("18446744073709551616", nullptr, 10) != ULLONG_MAX || errno != ERANGE)
        return 2;
    if (std::atoi("010") != 10 || std::atol("+42x") != 42 ||
        std::atoll("-9223372036854775808") != LLONG_MIN || errno != ERANGE)
        return 3;
    return 0;
}
