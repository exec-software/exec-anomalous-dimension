/* Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <unistd.h>

int main(void) {
    int fd = open("input", O_RDONLY);
    unsigned char byte;
    if (fd < 0 || lseek(fd, -1, SEEK_END) != 65535 || read(fd, &byte, 1) != 1 ||
        byte != 255 || read(fd, &byte, 1) || lseek(fd, 0, SEEK_CUR) != 65536)
        return 1;
#ifdef __ANOMALOUS__
    if (lseek(fd, LONG_MAX, SEEK_SET) != LONG_MAX || lseek(fd, 1, SEEK_CUR) != -1 ||
        errno != EOVERFLOW || lseek(fd, 0, SEEK_CUR) != LONG_MAX ||
        open("input", O_RDWR) != -1 || errno != EROFS)
        return 2;
#endif
    return close(fd);
}
