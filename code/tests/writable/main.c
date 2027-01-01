/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int check_scratch(void);
static const char path[] = "report.bin";

/* The last byte must reach the host whether main returns or calls exit. */
static void finish(void) {
    FILE *out = fopen(path, "a");
    if (!out || putc('!', out) != '!' || fclose(out))
        _Exit(12);
}

static int create(void) {
    FILE *out = fopen(path, "wbx");
    if (!out)
        return 20;
    unsigned char data[256];
    for (unsigned i = 0; i < sizeof data; ++i)
        data[i] = (unsigned char)i;
    if (fwrite(data, 16, 16, out) != 16 || fseek(out, 370, SEEK_SET) ||
        fputc(0xa5, out) != 0xa5 || fclose(out))
        return 21;
    errno = 0;
    if (fopen(path, "wbx") || errno != EEXIST)
        return 22;
    if (atexit(finish) || puts("created") < 0)
        return 23;
    return 0;
}

static int update(void) {
    FILE *file = fopen(path, "r+b");
    FILE *reader = fopen(path, "rb");
    if (!file || !reader || fseek(file, -2, SEEK_END) || ftell(file) != 370 ||
        fgetc(file) != 0xa5 || fgetc(file) != '!' || ftell(reader) != 0)
        return 30;
    if (fseek(file, 256, SEEK_SET) || fprintf(file, "page %03d\n", 7) != 9 ||
        fflush(file) || fseek(reader, 256, SEEK_SET))
        return 31;
    char line[16];
    if (!fgets(line, sizeof line, reader) || strcmp(line, "page 007\n") ||
        fgetc(reader) != 0 || ftell(file) != 265 || fclose(reader) || fclose(file))
        return 32;

    /* Append always uses the current end even after an explicit rewind. */
    FILE *out = fopen(path, "a+b");
    if (!out || fseek(out, 0, SEEK_SET) || fputs("tail", out) < 0 || fflush(out) ||
        ftell(out) != 376)
        return 33;
    unsigned char bytes[4095 - 376];
    for (unsigned i = 0; i < sizeof bytes; ++i)
        bytes[i] = (unsigned char)(i * 37 + 11);
    if (fwrite(bytes, 1, sizeof bytes, out) != sizeof bytes || fflush(out))
        return 34;
#ifdef __ANOMALOUS__
    /* The bounded target rejects an oversized request as a whole. */
    errno = 0;
    if (fwrite("xy", 1, 2, out) || errno != ENOSPC || !ferror(out))
        return 35;
    clearerr(out);
    if (ferror(out) || fseek(out, 0, SEEK_END) || ftell(out) != 4095)
        return 36;
#endif
    if (fclose(out) || atexit(finish) || puts("updated") < 0)
        return 37;
    exit(0);
}

int main(int argc, char **argv) {
    if (argc != 2)
        return 2;
    if (!strcmp(argv[1], "create")) {
        int status = check_scratch();
        if (status)
            return status;
#ifdef __ANOMALOUS__
        errno = 0;
        if (fopen("other.bin", "w") || errno != EROFS)
            return 3;
#endif
        return create();
    }
    if (!strcmp(argv[1], "update"))
        return update();
    if (!strcmp(argv[1], "truncate")) {
        FILE *out = fopen(path, "w+b");
        if (!out || fgetc(out) != EOF || !feof(out) || fclose(out))
            return 4;
        return puts("empty") < 0;
    }
    if (!strcmp(argv[1], "fail") || !strcmp(argv[1], "early")) {
        FILE *out = fopen(path, "wb");
        if (!out || fputs("abandoned", out) < 0 || fclose(out))
            return 5;
        if (!strcmp(argv[1], "early"))
            _Exit(0);
        return 42;
    }
#ifdef __ANOMALOUS__
    if (!strcmp(argv[1], "missing"))
        return 0;
    if (!strcmp(argv[1], "readonly")) {
        errno = 0;
        if (fopen(path, "rb+") || errno != EROFS)
            return 6;
        FILE *in = fopen(path, "r");
        if (!in || fgetc(in) != 'R' || fclose(in))
            return 7;
        return puts("read-only") < 0;
    }
#endif
    return 2;
}
