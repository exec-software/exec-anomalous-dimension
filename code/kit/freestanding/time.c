/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <limits.h>
#include <stdlib.h>
#include <time.h>

static int fail(int error) {
    errno = error;
    return -1;
}

/* ANOMALOUS_UTC is an explicit, frozen launch sample. Parse the magnitude
 * before applying its sign so LONG_MIN and negative fractions both work.
 * Never publish a partially parsed result. */
static int sample(struct timespec *out) {
    const char *text = getenv("ANOMALOUS_UTC");
    if (!text)
        return fail(ENOSYS);
    bool negative = *text == '-';
    if (negative || *text == '+')
        ++text;
    if (*text < '0' || *text > '9')
        return fail(EINVAL);
    unsigned long seconds = 0, limit = (unsigned long)LONG_MAX + negative;
    do {
        unsigned digit = *text++ - '0';
        if (seconds > (limit - digit) / 10)
            return fail(EOVERFLOW);
        seconds = seconds * 10 + digit;
    } while (*text >= '0' && *text <= '9');

    long nanos = 0;
    if (*text == '.') {
        ++text;
        if (*text < '0' || *text > '9')
            return fail(EINVAL);
        for (long place = 100000000; place && *text >= '0' && *text <= '9'; place /= 10)
            nanos += (*text++ - '0') * place;
    }
    if (*text)
        return fail(EINVAL);
    if (negative && nanos) {
        if (seconds == limit)
            return fail(EOVERFLOW);
        ++seconds;
        nanos = 1000000000 - nanos;
    }
    long whole = negative && seconds ? -1 - (long)(seconds - 1) : (long)seconds;
    *out = (struct timespec){whole, nanos};
    return 0;
}

time_t time(time_t *result) {
    struct timespec value;
    time_t seconds = sample(&value) == 0 ? value.tv_sec : -1;
    if (result)
        *result = seconds;
    return seconds;
}

int clock_gettime(clockid_t id, struct timespec *result) {
    if (!result)
        return fail(EINVAL);
    if (id == CLOCK_REALTIME)
        return sample(result);
    if (id == CLOCK_MONOTONIC || id == CLOCK_PROCESS_CPUTIME_ID || id == CLOCK_THREAD_CPUTIME_ID)
        return fail(ENOSYS);
    return fail(EINVAL);
}

int timespec_get(struct timespec *result, int base) {
    if (base != TIME_UTC || !result) {
        errno = EINVAL;
        return 0;
    }
    return sample(result) == 0 ? TIME_UTC : 0;
}

/* The console profile has no ticking source or per-task CPU accounting.
 * A timestamp's decimal precision is not a measured clock resolution. */
int clock_getres(clockid_t id, struct timespec *result) {
    (void)result;
    switch (id) {
    case CLOCK_REALTIME:
    case CLOCK_MONOTONIC:
    case CLOCK_PROCESS_CPUTIME_ID:
    case CLOCK_THREAD_CPUTIME_ID:
        return fail(ENOSYS);
    default:
        return fail(EINVAL);
    }
}

int timespec_getres(struct timespec *result, int base) {
    (void)result;
    errno = base == TIME_UTC ? ENOSYS : EINVAL;
    return 0;
}

clock_t clock(void) {
    return fail(ENOSYS);
}

#ifdef __ANOMALOUS_X87_SSE2__
double difftime(time_t end, time_t start) {
    /* Subtract before rounding. The difference of two signed seconds
     * fits an unsigned long, even across both ends of the time_t range. */
    if (end < start)
        return -(double)((unsigned long)start - (unsigned long)end);
    return (double)((unsigned long)end - (unsigned long)start);
}
#endif
