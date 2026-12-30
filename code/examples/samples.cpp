// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// Compute the trimmed sum of four integer readings using GNU headers.
#include <anomalous.rite/vessel.h>
#include <algorithm>
#include <array>
#include <limits>
#include <numeric>
#include <span>

static_assert(std::numeric_limits<int32_t>::digits == 31);

static int32_t trimmed_sum(std::span<int32_t, 4> readings) {
    std::sort(readings.begin(), readings.end());
    const auto middle = readings.subspan<1, 2>();
    return std::accumulate(middle.begin(), middle.end(), int32_t{0});
}

int32_t anomalous_main() {
    // Keep the library calls exercised at run time in the example test.
    volatile int32_t sample = 17;
    std::array<int32_t, 4> readings{25, -100, sample, 200};
    const auto sum = trimmed_sum(readings);
    return sum == 42 && readings.front() == -100 && readings.back() == 200 ? 0 : 1;
}
