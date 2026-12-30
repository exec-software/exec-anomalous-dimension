// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <cstring>

extern "C" int test_cpp_file() {
    std::FILE *file = std::fopen("input", "rb");
    if (!file || std::getc(file) != 0 || std::fgetc(file) != 'A' ||
        std::ftell(file) != 2 || std::fseek(file, -3, SEEK_END))
        return 28;
    char line[5];
    if (std::fgets(line, sizeof line, file) != line || std::strcmp(line, "Cde") ||
        !std::feof(file) || std::ferror(file))
        return 29;
    std::clearerr(file);
    if (std::feof(file))
        return 30;
    std::rewind(file);
    unsigned char bytes[4];
    std::size_t read = std::fread(bytes, 2, 2, file);
    return read == 2 && bytes[2] == 255 && std::fclose(file) == 0 ? 0 : 30;
}
