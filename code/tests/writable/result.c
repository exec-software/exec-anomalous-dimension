/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static unsigned char block[512];

static void finish(void) {
    int fd = open("report", O_WRONLY | O_APPEND);
    if (fd < 0 || write(fd, "!", 1) != 1 || close(fd))
        _Exit(9);
}

int main(int argc, char **argv) {
    if (argc == 1)
        return puts("plain") < 0;
    if (!strcmp(argv[1], "late"))
        return 256;
    if (!strcmp(argv[1], "early"))
        _Exit(0);
    if (!strcmp(argv[1], "empty"))
        return 0;
    for (size_t i = 0; i < sizeof block; ++i)
        block[i] = (unsigned char)i;
    if (!strcmp(argv[1], "chunk") || !strcmp(argv[1], "partial")) {
        size_t n = !strcmp(argv[1], "chunk") ? sizeof block : sizeof block - 1;
        return fwrite(block, 1, n, stdout) != n;
    }
    if (!strcmp(argv[1], "full")) {
        // All 15 console writes remain available, including legacy markers.
        if (fputs("DMO1=0000", stderr) < 0)
            return 1;
        for (int i = 0; i < 14; ++i)
            if (fputs("DMO1+log\n", stderr) < 0)
                return 2;
        for (int i = 0; i < 128; ++i)
            if (fwrite(block, sizeof block, 1, stdout) != 1)
                return 3;
#ifdef __ANOMALOUS__
        if (write(1, "x", 1) != -1 || errno != ENOSPC || ftell(stdout) != 65536)
            return 4;
#endif
        return 0;
    }
    if (strcmp(argv[1], "update"))
        return 5;
    int fd = open("report", O_RDWR);
    unsigned char end;
    if (fd < 0 || lseek(fd, -1, SEEK_END) != 49151 || read(fd, &end, 1) != 1 || end != 255)
        return 6;
    if (lseek(fd, 65023, SEEK_SET) != 65023 || write(fd, block, sizeof block) != sizeof block ||
        close(fd) || atexit(finish))
        return 7;
    exit(0);
}
