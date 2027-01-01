// Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include <fcntl.h>
#include <unistd.h>
#include <cerrno>
#include <cstdio>

static_assert(sizeof(off_t) == 8 && off_t(-1) < 0);

extern "C" int append_block(const char *name, const unsigned char *block) {
    int fd = open(name, O_APPEND | O_RDWR);
    if (fd < 0 || lseek(fd, 0, SEEK_CUR) || lseek(fd, 1, SEEK_SET) != 1 ||
        write(fd, block, 128) != 128 || lseek(fd, 0, SEEK_CUR) != 4096)
        return 15;
    unsigned char last;
    if (lseek(fd, -1, SEEK_END) != 4095 || read(fd, &last, 1) != 1 || last != 127)
        return 16;
#ifdef __ANOMALOUS__
    if (lseek(fd, 7, SEEK_SET) != 7 || write(fd, "!", 1) != -1 ||
        errno != ENOSPC || lseek(fd, 0, SEEK_CUR) != 7)
        return 17;
#endif
    if (close(fd))
        return 18;
    return 0;
}
