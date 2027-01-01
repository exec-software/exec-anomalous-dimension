/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

extern int append_block(const char *name, const unsigned char *block);
#define FAILS(call, error) ((errno = 0), (call) == -1 && errno == (error))

static int create(void) {
    unsigned char data[256];
    const char *path = "report.bin";
    if (!FAILS(open(path, O_WRONLY), ENOENT))
        return 10;
    int out = open(path, O_WRONLY | O_CREAT | O_EXCL, (mode_t)0600);
    // A second open can truncate existing bytes without creating another
    // file. This must leave the original descriptor's position unchanged.
    if (out < 0 || write(out, "old", 3) != 3)
        return 3;
    int reset = open(path, O_RDWR | O_TRUNC);
    if (reset < 0 || lseek(out, 0, SEEK_CUR) != 3 || lseek(out, 0, SEEK_END) ||
        close(reset) || !FAILS(write(reset, "", 0), EBADF))
        return 4;
    int in = open("source", O_RDONLY | O_CLOEXEC);
    FILE *other = fopen("source", "rb");
    FILE *scratch = tmpfile();
    if (in < 0 || !other || !scratch || fileno(other) == in ||
        !FAILS(read(out, data, 1), EBADF) || !FAILS(write(in, "!", 1), EBADF) ||
        read(in, data, sizeof data) != 256 || data[0] || data[255] != 255 ||
        write(out, data, sizeof data) != 256)
        return 11;
#ifdef __ANOMALOUS__
    // Admission must precede truncation even if every slot is occupied.
    if (!FAILS(open(path, O_WRONLY | O_TRUNC), EMFILE) || lseek(out, 0, SEEK_END) != 256 ||
        !FAILS(open("source", O_WRONLY), EROFS) || !FAILS(open("other", O_CREAT, 0600), EROFS) ||
        !FAILS(open(path, O_EXCL), EINVAL) || !FAILS(open(path, -1), EINVAL) ||
        !FAILS(open(path, O_RDONLY | O_TRUNC), EINVAL) || !FAILS(read(in, NULL, 1), EFAULT) ||
        !FAILS(write(out, NULL, 1), EFAULT))
        return 12;
#endif
    // Both interfaces use the same cursor. A separate open starts at zero.
    unsigned char first = 0xff;
    if (read(fileno(other), &first, 1) != 1 || first || fgetc(other) != 1 ||
        lseek(in, 0, SEEK_CUR) != 256 || write(fileno(scratch), data, 256) != 256 ||
        fseek(scratch, -1, SEEK_END) || fgetc(scratch) != 255 || fclose(scratch) || fclose(other))
        return 13;
    if (!FAILS(open(path, O_WRONLY | O_CREAT | O_EXCL, 0600), EEXIST) ||
        !FAILS(lseek(out, -257, SEEK_CUR), EINVAL) || lseek(out, 0, SEEK_CUR) != 256 ||
        lseek(out, 3967, SEEK_SET) != 3967 || write(out, "!", 1) != 1 ||
        close(out) || !FAILS(close(out), EBADF) || close(in))
        return 14;
    return append_block(path, data);
}

static int redirect(void) {
    if (fileno(stdin) != STDIN_FILENO || fileno(stdout) != STDOUT_FILENO ||
        fileno(stderr) != STDERR_FILENO || write(STDOUT_FILENO, "A\0B", 3) != 3 ||
        lseek(STDOUT_FILENO, -1, SEEK_END) != 2 || write(STDOUT_FILENO, "C", 1) != 1 ||
        close(STDOUT_FILENO) || !FAILS(write(STDOUT_FILENO, "!", 1), EBADF) ||
        close(STDIN_FILENO) || !FAILS(lseek(STDIN_FILENO, 0, SEEK_SET), EBADF))
        return 20;
    return 0;
}

int main(int argc, char **argv) {
    if (argc != 2)
        return 2;
    if (!strcmp(argv[1], "create"))
        return create();
    if (!strcmp(argv[1], "redirect"))
        return redirect();
#ifdef __ANOMALOUS__
    if (!strcmp(argv[1], "readonly")) {
        int in = open("report.bin", O_RDONLY);
        char c;
        if (in < 0 || read(in, &c, 1) != 1 || c != 'R' || close(in) ||
            !FAILS(open("report.bin", O_RDWR), EROFS) ||
            !FAILS(open("ungranted", O_RDONLY), ENOENT) ||
            !FAILS(lseek(STDOUT_FILENO, 0, SEEK_SET), ESPIPE) ||
            !FAILS(lseek(INT_MIN, 0, SEEK_SET), EBADF) || !FAILS(close(INT_MAX), EBADF))
            return 30;
        return 0;
    }
#endif
    return 2;
}
