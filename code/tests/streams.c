/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <anomalous.rite/vessel.h>
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

static_assert(STDIN_FILENO == 0 && STDOUT_FILENO == 1 && STDERR_FILENO == 2);
#define input_tag INT64_C(0x31504e4900000000)
/* A previous failing operation must not supply the expected errno. */
#define FAILS(call, result, error) ((errno = 0), (call) == (result) && errno == (error))

__attribute__((used, section(".test_input")))
static const unsigned char snapshot[] = {'A', 'B', 0, 255, 'C', '\r', '\n', 'D', 'E', 'F'};
static int64_t mode;
static char output[1024];
static size_t used, calls;
static enum { accept, refuse, partial } reply;

int64_t anomalous_vessel_mode(void) {
    return mode;
}

int64_t anomalous_rite_console_write(const char *text) {
    ++calls;
    size_t size = strlen(text);
    if (reply == refuse || size >= sizeof output - used)
        return -1;
    if (reply == partial)
        return (int64_t)size - 1;
    memcpy(output + used, text, size + 1);
    used += size;
    return (int64_t)size;
}

extern int test_cpp_streams(void);

static int check_empty(bool present) {
    mode = present ? input_tag : 0;
    char byte = 'x';
    if (read(STDIN_FILENO, &byte, 1) != 0 || byte != 'x' ||
        getchar() != EOF || !feof(stdin) || ferror(stdin))
        return 1;
    clearerr(stdin);
    if (feof(stdin) || fread(&byte, 1, 1, stdin) || !feof(stdin) || ferror(stdin))
        return 2;
    FILE *file = fopen("input", "rb");
    if (present)
        return file && fgetc(file) == EOF && feof(file) && !ferror(file) && !fclose(file) ? 0 : 3;
    return !file && errno == ENOENT ? 0 : 4;
}

static int check_input(void) {
    unsigned char bytes[4];
    char line[8];
    if (stdin == stdout || stdin == stderr || stdout == stderr)
        return 5;
    if (getchar() != 'A' || read(STDIN_FILENO, bytes, 2) != 2 ||
        bytes[0] != 'B' || bytes[1] || ftell(stdin) != 3 || getc(stdin) != 255)
        return 6;
    FILE *other[4];
    for (size_t i = 0; i < 4; ++i) {
        other[i] = fopen("input", "rb");
        if (!other[i] || other[i] == stdin || fgetc(other[i]) != 'A')
            return 7;
    }
    if (fopen("input", "r") || errno != EMFILE || ftell(stdin) != 4)
        return 8;
    if (fgets(line, sizeof line, stdin) != line || strcmp(line, "C\r\n") ||
        fread(bytes, 2, 1, stdin) != 1 || memcmp(bytes, "DE", 2) ||
        read(STDIN_FILENO, bytes, sizeof bytes) != 1 || bytes[0] != 'F' ||
        getchar() != EOF || !feof(stdin) || ferror(stdin))
        return 9;
    if (fseek(stdin, -3, SEEK_END) || feof(stdin) || read(STDIN_FILENO, bytes, 3) != 3 ||
        memcmp(bytes, "DEF", 3) || ftell(stdin) != 10)
        return 10;
    rewind(stdin);
    if (read(STDIN_FILENO, bytes, 0) || getchar() != 'A')
        return 11;
    for (size_t i = 0; i < 4; ++i)
        if (ftell(other[i]) != 1 || fgetc(other[i]) != 'B' || fclose(other[i]))
            return 12;
    if (!FAILS(fread(bytes, SIZE_MAX, 2, stdin), 0, EOVERFLOW) || !ferror(stdin) ||
        ftell(stdin) != 1 || fseek(stdin, 0, SEEK_SET) || !ferror(stdin))
        return 13;
    rewind(stdin);
    if (ferror(stdin) || feof(stdin) || ftell(stdin))
        return 14;
    return 0;
}

static int check_output(void) {
    /* The two-byte character spans two fwrite elements but only one rite. */
    if (fwrite("A\xce\xbb!", 2, 2, stdout) != 2 || calls != 1 || strcmp(output, "A\xce\xbb!"))
        return 15;
    if (fputc('b', stderr) != 'b' || putc('c', stdout) != 'c' ||
        fputs("%s", stderr) < 0 || fprintf(stdout, ":%04d", 7) != 5 ||
        write(STDERR_FILENO, "xy", 2) != 2 || write(STDOUT_FILENO, "Z", 1) != 1 ||
        calls != 7 || strcmp(output, "A\xce\xbb!bc%s:0007xyZ"))
        return 16;
    if (fflush(stdout) || fflush(stderr) || fflush(NULL) ||
        fwrite("x", SIZE_MAX, 0, stderr) || fwrite("x", 0, SIZE_MAX, stdout) || calls != 7)
        return 17;
    int result = test_cpp_streams();
    if (result)
        return result;
    if (strcmp(output, "A\xce\xbb!bc%s:0007xyZC++:ok 12?"))
        return 18;
    return 0;
}

static int check_errors(void) {
    char block[512];
    memset(block, 'x', sizeof block);
    size_t before = calls;
    if (!FAILS(fprintf(stderr, "%2147483647d!", 0), EOF, EOVERFLOW) || !ferror(stderr) || calls != before)
        return 37;
    clearerr(stderr);
    if (!FAILS(fwrite(block, SIZE_MAX, 2, stdout), 0, EOVERFLOW) ||
        !ferror(stdout) || ferror(stderr))
        return 19;
    if (!FAILS(fwrite(block, 1, sizeof block, stderr), 0, EMSGSIZE) || !ferror(stderr))
        return 20;
    clearerr(stdout);
    if (ferror(stdout) || !ferror(stderr) || !FAILS(fwrite("a\0b", 1, 3, stdout), 0, EILSEQ) ||
        !ferror(stdout))
        return 21;
    clearerr(stderr);
    if (!FAILS(fputs("\xc0\x80", stderr), EOF, EILSEQ) || !ferror(stderr) ||
        !FAILS(fputc(0, stdout), EOF, EILSEQ) || calls != before)
        return 22;
    if (fwrite(block, 1, 511, stdout) != 511 || !ferror(stdout) || calls != before + 1)
        return 23;
    clearerr(stdout);
    clearerr(stderr);
    reply = refuse;
    if (!FAILS(fputs("denied", stderr), EOF, EACCES) || !ferror(stderr) || ferror(stdout))
        return 24;
    reply = partial;
    if (!FAILS(fwrite("abcd", 2, 2, stdout), 0, EIO) || !ferror(stdout) || calls != before + 3)
        return 25;
    reply = accept;
    clearerr(stdout);
    clearerr(stderr);
    return 0;
}

static int check_direction(void) {
    size_t before = calls;
    char byte;
    if (!FAILS(fgetc(stdout), EOF, EBADF) || !ferror(stdout) || ferror(stderr))
        return 26;
    if (!FAILS(fputc('x', stdin), EOF, EBADF) || !ferror(stdin))
        return 27;
    rewind(stdin);
    if (ferror(stdin) || !FAILS(fflush(stdin), EOF, EBADF))
        return 28;
    if (!FAILS(fseek(stderr, 0, SEEK_SET), -1, ESPIPE) || !FAILS(ftell(stdout), -1L, ESPIPE) ||
        !FAILS(fwrite("x", 1, 1, stdin), 0, EBADF) || !FAILS(read(STDIN_FILENO, NULL, 1), -1, EFAULT))
        return 29;
    if (!FAILS(read(STDOUT_FILENO, &byte, 1), -1, EBADF) ||
        !FAILS(read(STDERR_FILENO, &byte, 1), -1, EBADF) ||
        !FAILS(write(STDIN_FILENO, "x", 1), -1, EBADF) || calls != before)
        return 30;
    clearerr(stdin);
    clearerr(stdout);
    clearerr(stderr);
    return 0;
}

static int check_close(void) {
    char byte;
    if (fclose(stdin) || !FAILS(getchar(), EOF, EBADF) ||
        !FAILS(read(STDIN_FILENO, &byte, 1), -1, EBADF))
        return 31;
    size_t before = calls;
    if (fclose(stdout) || !FAILS(putchar('x'), EOF, EBADF) ||
        !FAILS(write(STDOUT_FILENO, "x", 1), -1, EBADF) ||
        fputs("still open", stderr) < 0 || calls != before + 1)
        return 32;
    if (fclose(stderr) || !FAILS(fputs("x", stderr), EOF, EBADF) ||
        !FAILS(write(STDERR_FILENO, "x", 1), -1, EBADF) || calls != before + 1)
        return 33;
    return 0;
}

int test_main(int argc) {
    if (argc != 1)
        return check_empty(argc == 3);
    mode = input_tag + sizeof snapshot;
    int result = check_input();
    if (!result)
        result = check_output();
    if (!result)
        result = check_errors();
    if (!result)
        result = check_direction();
    return result ? result : check_close();
}
