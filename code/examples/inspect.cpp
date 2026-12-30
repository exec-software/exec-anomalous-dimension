// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
// Count every byte, including NUL. An empty file and a missing file differ.
#include <anomalous.rite/vessel.h>
#include <cerrno>
#include <cstdio>

int32_t anomalous_main(void) {
    std::FILE *input = std::fopen("input", "rb");
    if (!input)
        return errno == ENOENT && std::puts("No input") >= 0 ? 0 : 1;

    unsigned char block[128];
    unsigned bytes = 0;
    unsigned sum = 0;
    while (auto n = std::fread(block, 1, sizeof block, input)) {
        bytes += n;
        for (std::size_t i = 0; i < n; ++i)
            sum += block[i];
    }
    bool complete = std::feof(input) && !std::ferror(input);
    if (std::fclose(input) || !complete)
        return 2;
    return std::printf("Read %u bytes, sum = %u\n", bytes, sum) < 0 ? 3 : 0;
}
