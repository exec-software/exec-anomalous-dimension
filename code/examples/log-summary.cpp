// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// Summarize up to 6 KiB of [LEVEL] message records without copying fields.
#include <stdio.h>
#include <string_view>

static_assert(std::string_view("anomalous").contains("mal"));

int main() {
    static char input[6144 + 1];
    const auto size = fread(input, 1, sizeof input, stdin);
    if (ferror(stdin) || size == sizeof input)
        return 1;
    std::string_view log(input, size);
    if (log.contains('\0'))
        return 2;

    unsigned info = 0, warnings = 0, errors = 0;
    while (!log.empty()) {
        auto line = log.substr(0, log.find('\n'));
        log.remove_prefix(line.size() + (line.size() < log.size()));
        if (line.ends_with('\r'))
            line.remove_suffix(1);
        if (line.empty() || line.starts_with('#'))
            continue;
        const auto end = line.find("] ");
        if (line[0] != '[' || end == std::string_view::npos || end + 2 == line.size())
            return 2;
        const auto level = line.substr(1, end - 1);
        if (level == "INFO")
            ++info;
        else if (level == "WARN")
            ++warnings;
        else if (level == "ERROR")
            ++errors;
        else
            return 2;
    }
    return printf("info=%u warnings=%u errors=%u\n", info, warnings, errors) < 0 ? 3 : 0;
}
