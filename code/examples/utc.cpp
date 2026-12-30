// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <ctime>

int main() {
    std::timespec stamp{};
    if (std::timespec_get(&stamp, TIME_UTC) != TIME_UTC) {
        std::puts("UTC unavailable");
        return 1;
    }
    std::tm *utc = std::gmtime(&stamp.tv_sec);
    char date[32], week[16];
    if (!utc || !std::strftime(date, sizeof date, "%FT%T", utc)
        || !std::strftime(week, sizeof week, "%G-W%V-%u", utc)) {
        std::puts("UTC outside calendar range");
        return 2;
    }
    return std::printf("%s.%09ldZ %s\n", date, stamp.tv_nsec, week) < 0 ? 3 : 0;
}
