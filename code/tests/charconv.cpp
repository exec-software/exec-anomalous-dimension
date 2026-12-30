// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <charconv>
#include <limits.h>

constexpr bool boundaries() {
    char buffer[65] = {};
    auto written = std::to_chars(buffer, buffer + sizeof buffer, LLONG_MIN, 2);
    if (written.ptr != buffer + sizeof buffer || written.ec != std::errc{} ||
        buffer[0] != '-' || buffer[1] != '1' || buffer[64] != '0')
        return false;
    long long value = 1;
    auto read = std::from_chars(buffer, written.ptr, value, 2);
    if (read.ptr != written.ptr || read.ec != std::errc{} || value != LLONG_MIN)
        return false;
    buffer[64] = '1';
    if (std::from_chars(buffer, written.ptr, value, 2).ec != std::errc::result_out_of_range ||
        value != LLONG_MIN)
        return false;
    auto full = std::to_chars(buffer, buffer, 0);
    auto empty = std::from_chars(buffer, buffer, value);
#if __cplusplus >= 202002L
    if (full != std::to_chars_result{buffer, std::errc::value_too_large} ||
        empty != std::from_chars_result{buffer, std::errc::invalid_argument})
        return false;
#endif
#if __cplusplus > 202302L
    if (!written || !read || full || empty)
        return false;
#endif
    return full.ptr == buffer && full.ec == std::errc::value_too_large &&
           empty.ptr == buffer && empty.ec == std::errc::invalid_argument;
}
static_assert(boundaries());
