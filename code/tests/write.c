/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <anomalous.rite/vessel.h>
#include <errno.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include <sys/types.h>
#include <unistd.h>

static_assert(sizeof(ssize_t) == sizeof(size_t) && (ssize_t)-1 < 0);
static_assert(STDOUT_FILENO == 1);

static char received[512];
static unsigned calls;
static int64_t reply;

int64_t anomalous_rite_console_write(const char *text) {
    ++calls;
    size_t length = 0;
    while (length < sizeof received && text[length])
        ++length;
    if (length == sizeof received)
        return -1;
    memcpy(received, text, length + 1);
    return reply;
}

static int rejected(int fd, const void *data, size_t count, int error) {
    errno = 0;
    return write(fd, data, count) == -1 && errno == error;
}

int test_write(void) {
    // The first record is not terminated, and contains a literal format.
    const char data[] = {'%', 's', '\xc3', '\xa9', '!'};
    ssize_t (*send)(int, const void *, size_t) = write;
    errno = ERANGE;
    if (send(STDOUT_FILENO, NULL, 0) != 0 || calls || errno != ERANGE)
        return 1;
    if (!rejected(0, data, 2, EBADF) || !rejected(3, data, 2, EBADF) ||
        !rejected(-1, NULL, 0, EBADF) || !rejected(1, NULL, 1, EFAULT))
        return 2;
    if (!rejected(1, data, 3, EILSEQ) || !rejected(1, "a\0b", 3, EILSEQ) ||
        !rejected(1, "\xc0\x80", 2, EILSEQ) || !rejected(1, "\xed\xa0\x80", 3, EILSEQ) ||
        !rejected(1, "\xf4\x90\x80\x80", 4, EILSEQ) || calls)
        return 3;

    char line[512];
    memset(line, 'x', sizeof line);
    if (!rejected(1, line, sizeof line, EMSGSIZE) || !rejected(1, line, SIZE_MAX, EMSGSIZE) || calls)
        return 4;
    errno = ERANGE;
    reply = 4;
    if (send(1, data, 4) != 4 || strcmp(received, "%s\xc3\xa9") || calls != 1 || errno != ERANGE)
        return 5;
    reply = 511;
    if (send(1, line, 511) != 511 || calls != 2 || memcmp(received, line, 511) || received[511])
        return 6;

    reply = -1;
    if (!rejected(1, "xy", 2, EACCES) || calls != 3)
        return 7;
    const int invalid[] = {-2, 0, 1, 3};
    for (unsigned i = 0; i < sizeof invalid / sizeof invalid[0]; ++i) {
        reply = invalid[i];
        if (!rejected(1, "xy", 2, EIO) || calls != 4 + i)
            return 8;
    }
    return 0;
}
