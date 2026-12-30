// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <cstdio>
#include <unistd.h>

static int formatted(std::FILE *stream, const char *format, ...) {
    std::va_list args;
    va_start(args, format);
    int result = std::vfprintf(stream, format, args);
    va_end(args);
    return result;
}

extern "C" int test_cpp_streams() {
    std::rewind(stdin);
    char byte;
    if (std::getchar() != 'A' || read(STDIN_FILENO, &byte, 1) != 1 || byte != 'B' ||
        std::fgetc(stdin) != 0 || std::getc(stdin) != 255 || std::ftell(stdin) != 4)
        return 34;
    if (std::fputc('C', stdout) != 'C' || std::putc('+', stderr) != '+' ||
        std::fwrite("+: ", 1, 2, stdout) != 2 || std::fputs("ok", stderr) < 0 ||
        formatted(stdout, " %d", 12) != 3 || std::fprintf(stderr, "%c", '?') != 1)
        return 35;
    return std::fflush(nullptr) || std::ferror(stdout) || std::ferror(stderr) ? 36 : 0;
}
