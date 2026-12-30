// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// Summarize whitespace-separated measurements in one pass.
#include <cctype>
#include <cerrno>
#include <cmath>
#include <cstdio>
#include <cstdlib>

int main() {
    std::size_t count = 0;
    long double mean = 0, squares = 0;
    double low = INFINITY, high = -INFINITY;
    int ch;
    while ((ch = std::getchar()) != EOF) {
        if (std::isspace(ch))
            continue;
        char field[96];
        std::size_t length = 0;
        do {
            if (!ch || length == sizeof field - 1) {
                std::puts("invalid measurement");
                return 2;
            }
            field[length++] = static_cast<char>(ch);
            ch = std::getchar();
        } while (ch != EOF && !std::isspace(ch));
        field[length] = '\0';
        char *end;
        errno = 0;
        double value = std::strtod(field, &end);
        if (end != field + length) {
            std::puts("invalid measurement");
            return 2;
        }
        if (errno == ERANGE || !std::isfinite(value)) {
            std::puts("measurement out of range");
            return 3;
        }

        // Welford's recurrence avoids subtracting two large sums. Extended
        // precision keeps even the square of a finite double in range.
        long double delta = value - mean;
        mean += delta / ++count;
        squares += delta * (value - mean);
        low = std::fmin(low, value);
        high = std::fmax(high, value);
    }
    if (std::ferror(stdin))
        return 4;
    if (!count) {
        std::puts("no measurements");
        return 1;
    }
    double deviation = static_cast<double>(std::sqrt(squares / count));
    return std::printf("count=%zu min=%.17g max=%.17g mean=%.17g sd=%.17g\n",
                       count, low, high, static_cast<double>(mean), deviation) < 0 ? 4 : 0;
}
