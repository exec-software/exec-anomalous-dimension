// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include "counter.h"
#include <cstdio>

int main() {
    auto *input = std::fopen("input", "rb");
    if (!input)
        return 1;
    counts result{};
    unsigned char block[128];
    while (auto n = std::fread(block, 1, sizeof block, input))
        count_block(&result, block, n);
    bool complete = std::feof(input) && !std::ferror(input);
    if (std::fclose(input) || !complete)
        return 2;
    return std::printf("%u lines, %u words, %u bytes\n", result.lines, result.words, result.bytes) < 0 ? 3 : 0;
}
