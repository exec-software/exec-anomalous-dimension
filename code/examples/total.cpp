// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// Sum a short document of whitespace-separated signed decimal integers.
#include <anomalous.rite/vessel.h>
#include <cctype>
#include <charconv>
#include <cstdio>

int32_t anomalous_main(void) {
    std::FILE *file = std::fopen("input", "rb");
    if (!file)
        return 1;
    char data[257];
    auto count = std::fread(data, 1, sizeof data, file);
    bool complete = std::feof(file) && !std::ferror(file);
    if (std::fclose(file) || !complete || count == sizeof data)
        return 2;

    // Even 128 signed 32-bit integers fit in a 64-bit sum.
    long long sum = 0;
    const char *p = data, *end = data + count;
    while (p != end) {
        if (std::isspace(static_cast<unsigned char>(*p))) {
            ++p;
            continue;
        }
        int value;
        auto result = std::from_chars(p, end, value);
        if (result.ec != std::errc{})
            return 3;
        p = result.ptr;
        if (p != end && !std::isspace(static_cast<unsigned char>(*p)))
            return 3;
        sum += value;
    }

    char line[32] = "Total = ";
    auto output = std::to_chars(line + 8, line + sizeof line - 1, sum);
    if (output.ec != std::errc{})
        return 4;
    *output.ptr = '\0';
    return std::puts(line) < 0 ? 4 : 0;
}
