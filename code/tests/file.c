/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#define input_tag INT64_C(0x31504e4900000000)

/* The static test link places this fixture at the task's snapshot address.
 * Only the mode cell is simulated. Accesses go through the real adapter. */
__attribute__((used, section(".test_input")))
static const unsigned char snapshot[65536] = {
    0, 'A', 0xff, '\n', 'B', '\r', '\n', 'C', 'd', 'e', [65535] = 0x7a
};

static int64_t mode;
int64_t anomalous_vessel_mode(void) {
    return mode;
}

extern int test_cpp_file(void);

static int check_open(void) {
    const int64_t invalid[] = {0, 1, -1, input_tag - 1, input_tag + 65537, input_tag + (1LL << 32)};
    for (size_t i = 0; i < sizeof invalid / sizeof invalid[0]; ++i) {
        mode = invalid[i];
        errno = 0;
        if (fopen("input", "rb") || errno != ENOENT)
            return 1;
    }
    mode = input_tag;
    FILE *empty = fopen("input", "r");
    if (!empty || feof(empty) || fgetc(empty) != EOF || !feof(empty) || ferror(empty) ||
        ftell(empty) != 0 || fclose(empty))
        return 2;
    mode = input_tag + 10;
    const char *names[] = {"", "Input", "input2", "input.txt", "./input", "../input", "/input"};
    for (size_t i = 0; i < sizeof names / sizeof names[0]; ++i) {
        errno = 0;
        if (fopen(names[i], "r") || errno != ENOENT)
            return 3;
    }
    const char *writes[] = {"w", "ab", "r+", "rb+", "r+b", "w+x"};
    for (size_t i = 0; i < sizeof writes / sizeof writes[0]; ++i) {
        errno = 0;
        if (fopen("input", writes[i]) || errno != EROFS)
            return 4;
    }
    if (fopen("input", "") || errno != EINVAL || fopen("input", "b") || errno != EINVAL ||
        fopen("input", "rbb") || errno != EINVAL || fopen("input", "r ") || errno != EINVAL)
        return 5;

    FILE *files[FOPEN_MAX];
    static_assert(FOPEN_MAX >= 2);
    for (size_t i = 0; i < FOPEN_MAX; ++i) {
        files[i] = fopen("input", "rb");
        if (!files[i] || fgetc(files[i]) != 0 || ftell(files[i]) != 1)
            return 6;
    }
    if (fopen("input", "r") || errno != EMFILE)
        return 7;
    if (fgetc(files[0]) != 'A' || fgetc(files[0]) != 255 || ftell(files[1]) != 1)
        return 8;
    if (fclose(files[0]))
        return 9;
    files[0] = fopen("input", "r");
    if (!files[0] || ftell(files[0]) != 0 || feof(files[0]) || ferror(files[0]))
        return 10;
    for (size_t i = 0; i < FOPEN_MAX; ++i)
        if (fclose(files[i]))
            return 11;
    return 0;
}

static int check_blocks(void) {
    FILE *file = fopen("input", "rb");
    unsigned char out[12] = {0};
    if (!file || fread(out, 0, SIZE_MAX, file) || fread(out, SIZE_MAX, 0, file) ||
        ftell(file) || feof(file) || ferror(file))
        return 12;
    if (fread(out, 2, 5, file) != 5 || feof(file) || ftell(file) != 10 ||
        memcmp(out, "\0A\xff\nB\r\nCde", 10) || getc(file) != EOF || !feof(file))
        return 13;
    rewind(file);
    if (feof(file) || ftell(file))
        return 14;
    memset(out, 0x55, sizeof out);
    if (fread(out, 4, 3, file) != 2 || !feof(file) || ferror(file) ||
        ftell(file) != 10 || memcmp(out, "\0A\xff\nB\r\nCde", 10) || out[10] != 0x55)
        return 15;
    clearerr(file);
    if (feof(file) || ftell(file) != 10 || fread(out, 1, 1, file) || !feof(file))
        return 16;
    if (fseek(file, 2, SEEK_SET) || feof(file) || fread(out, 2, SIZE_MAX, file) ||
        errno != EOVERFLOW || !ferror(file) || feof(file) || ftell(file) != 2)
        return 17;
    if (fseek(file, -1, SEEK_END) || !ferror(file) || fgetc(file) != 'e')
        return 18;
    rewind(file);
    if (ferror(file) || feof(file) || ftell(file))
        return 19;
    if (fseek(file, -1, SEEK_CUR) == 0 || errno != EINVAL ||
        fseek(file, LONG_MIN, SEEK_END) == 0 || errno != EINVAL ||
        fseek(file, 3, 99) == 0 || errno != EINVAL || ftell(file))
        return 20;
    if (fseek(file, LONG_MAX, SEEK_SET) || getc(file) != EOF || !feof(file) ||
        fread(out, 1, 1, file) || fseek(file, 1, SEEK_CUR) == 0 ||
        errno != EOVERFLOW || ftell(file) != LONG_MAX || !feof(file))
        return 21;
    if (fseek(file, -LONG_MAX, SEEK_CUR) || feof(file) || fgetc(file) != 0 || fclose(file))
        return 22;
    return 0;
}

static int check_lines(void) {
    FILE *file = fopen("input", "r");
    char line[16];
    if (!file || fgets(line, 0, file) || errno != EINVAL || !ferror(file) || ftell(file))
        return 23;
    clearerr(file);
    if (ferror(file) || fgets(line, 1, file) != line || line[0] || ftell(file))
        return 24;
    if (fgets(line, sizeof line, file) != line || memcmp(line, "\0A\xff\n", 4) || line[4])
        return 25;
    if (fgets(line, 3, file) != line || strcmp(line, "B\r") ||
        fgets(line, sizeof line, file) != line || strcmp(line, "\n") || feof(file))
        return 26;
    if (fgets(line, sizeof line, file) != line || strcmp(line, "Cde") || !feof(file) ||
        fgets(line, sizeof line, file) || strcmp(line, "Cde") || ferror(file) || fclose(file))
        return 27;
    return 0;
}

int test_main(void) {
    int result = check_open();
    if (!result)
        result = check_blocks();
    if (!result)
        result = check_lines();
    if (!result)
        result = test_cpp_file();
    if (result)
        return result;

    mode = input_tag + sizeof snapshot;
    FILE *file = fopen("input", "rb");
    if (!file || fseek(file, -1, SEEK_END) || ftell(file) != 65535 ||
        fgetc(file) != 0x7a || feof(file) || fgetc(file) != EOF ||
        !feof(file) || ftell(file) != 65536 || fclose(file))
        return 31;
    return 0;
}
