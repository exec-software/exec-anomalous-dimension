/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

/* Mix stream and descriptor writes to the same file. Flush the hosted
 * stream before switching handles. Exactly 4096 bytes should be saved. */
static int binary(void) {
    unsigned char data[1024];
    char line[1025];
    for (unsigned i = 0; i < sizeof data; ++i) {
        data[i] = (unsigned char)i;
        line[i] = (char)('A' + i % 26);
    }
    line[1024] = 0;
    if (fwrite(data, 16, 64, stdout) != 64 || putchar(0) != 0 ||
        putchar(255) != 255 || fflush(stdout))
        return 10;
    if (write(STDOUT_FILENO, data, sizeof data) != (ssize_t)sizeof data)
        return 11;
    if (fprintf(stdout, "%01021u", 23U) != 1021 || puts(line) < 0 || fflush(stdout))
        return 12;
    if (ftell(stdout) != 4096 || fseek(stdout, 1027, SEEK_SET) ||
        fputs("HDR", stdout) < 0 || ftell(stdout) != 1030 || fflush(stdout))
        return 14;
    if (fputs("binary report\n", stderr) < 0 || fflush(stderr) ||
        write(STDERR_FILENO, "done\n", 5) != 5)
        return 13;
    return 0;
}

#ifdef __ANOMALOUS__
static int overflow(void) {
    if (fprintf(stdout, "%04095d", 1) != 4095)
        return 20;
    errno = 0;
    if (write(STDOUT_FILENO, "xy", 2) != -1 || errno != ENOSPC)
        return 21;
    clearerr(stdout);
    errno = 0;
    if (fwrite("xy", 1, 2, stdout) || errno != ENOSPC || !ferror(stdout))
        return 22;
    clearerr(stdout);
    errno = 0;
    if (puts("Z") != EOF || errno != ENOSPC || !ferror(stdout))
        return 23;
    clearerr(stdout);
    /* The rejected operations must leave the last byte available. */
    if (ftell(stdout) != 4095 || putchar(0) != 0)
        return 24;
    errno = 0;
    if (putchar(1) != EOF || errno != ENOSPC || !ferror(stdout))
        return 25;
    if (fputs("report too large\n", stderr) < 0)
        return 26;
    return 73;
}

static int console(void) {
    errno = 0;
    if (putchar(0) != EOF || errno != EILSEQ || !ferror(stdout))
        return 30;
    clearerr(stdout);
    errno = 0;
    if (fprintf(stdout, "%0512u", 7U) != EOF || errno != EMSGSIZE || !ferror(stdout))
        return 31;
    clearerr(stdout);
    return puts("console") < 0 || fputs("log\n", stderr) < 0;
}
#endif

int main(int argc, char **argv) {
    if (argc != 2)
        return 2;
    if (!strcmp(argv[1], "binary"))
        return binary();
    if (!strcmp(argv[1], "empty"))
        return fputs("no records\n", stderr) < 0;
#ifdef __ANOMALOUS__
    if (!strcmp(argv[1], "console"))
        return console();
    if (!strcmp(argv[1], "overflow"))
        return overflow();
    if (!strcmp(argv[1], "wrapped")) {
        if (puts("do not publish") < 0 || fputs("failed\n", stderr) < 0)
            return 32;
        return 256;
    }
#endif
    return 2;
}
