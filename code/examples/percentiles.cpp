// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// Nearest-rank percentiles of up to 4,096 little-endian 16-bit readings.
#include <algorithm>
#include <stdint.h>
#include <stdio.h>
#include <vector>

int main() {
    std::vector<uint16_t> values;
    for (;;) {
        const int low = getchar();
        if (low == EOF)
            break;
        const int high = getchar();
        if (high == EOF || values.size() == 4096)
            return 2;
        values.push_back(static_cast<uint16_t>(low | (high << 8)));
    }
    if (ferror(stdin) || values.empty())
        return 1;

    std::sort(values.begin(), values.end());
    const auto percentile = [&values](unsigned percent) {
        const auto rank = (values.size() * percent + 99) / 100;
        return static_cast<unsigned>(values.at(rank - 1));
    };
    return printf("samples=%zu p50=%u p95=%u max=%u\n", values.size(),
                  percentile(50), percentile(95), percentile(100)) < 0 ? 3 : 0;
}
