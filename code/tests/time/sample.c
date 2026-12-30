/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <stdlib.h>
#include <time.h>

/* Expected results arrive through argv independently of the UTC sample.
 * Two arguments give seconds and nanoseconds. One gives the expected error. */
int main(int argc, char **argv) {
    if (argc != 2 && argc != 3)
        return 10;
    struct timespec out = {7, 8};
    if (clock() != -1 || errno != ENOSYS)
        return 11;
    for (int id = CLOCK_MONOTONIC; id <= CLOCK_THREAD_CPUTIME_ID; ++id) {
        errno = 0;
        if (clock_gettime(id, &out) != -1 || errno != ENOSYS)
            return 12;
    }
    if (timespec_get(&out, 0) || errno != EINVAL || clock_gettime(-1, &out) != -1 || errno != EINVAL)
        return 13;
    if (timespec_getres(&out, TIME_UTC) || errno != ENOSYS || clock_getres(CLOCK_REALTIME, NULL) != -1)
        return 14;
    if (out.tv_sec != 7 || out.tv_nsec != 8)
        return 15;
    time_t stored = 123;
    errno = 0;
    if (argc == 2) {
        int error = atoi(argv[1]);
        if (time(&stored) != -1 || stored != -1 || errno != error)
            return 16;
        errno = 0;
        if (timespec_get(&out, TIME_UTC) || errno != error || out.tv_sec != 7 || out.tv_nsec != 8)
            return 17;
        return 0;
    }
    time_t seconds = atol(argv[1]);
    long nanos = atol(argv[2]);
    if (time(&stored) != seconds || stored != seconds || time(NULL) != seconds || errno)
        return 18;
    if (timespec_get(&out, TIME_UTC) != TIME_UTC || out.tv_sec != seconds || out.tv_nsec != nanos)
        return 19;
    out = (struct timespec){0};
    if (clock_gettime(CLOCK_REALTIME, &out) || out.tv_sec != seconds || out.tv_nsec != nanos)
        return 20;
    return 0;
}
