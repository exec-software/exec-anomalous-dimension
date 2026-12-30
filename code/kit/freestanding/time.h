/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Signed Unix seconds. Civil time uses the Gregorian calendar in UTC.
 * Console launches have no live clock. A startup environment can supply
 * one frozen UTC reading in ANOMALOUS_UTC, in seconds with up to 9 decimals.
 */
#ifndef ANOMALOUS_FREESTANDING_TIME_H
#define ANOMALOUS_FREESTANDING_TIME_H

#include <stddef.h>
#include <sys/types.h>

#define TIME_UTC 1
#define CLOCKS_PER_SEC 1000000L
#define CLOCK_REALTIME 0
#define CLOCK_MONOTONIC 1
#define CLOCK_PROCESS_CPUTIME_ID 2
#define CLOCK_THREAD_CPUTIME_ID 3

struct timespec {
    time_t tv_sec;
    long tv_nsec;
};

struct tm {
    int tm_sec, tm_min, tm_hour;
    int tm_mday, tm_mon, tm_year;
    int tm_wday, tm_yday, tm_isdst;
};

#ifdef __cplusplus
extern "C" {
#endif

clock_t clock(void);
time_t time(time_t *result);
#ifdef __ANOMALOUS_X87_SSE2__
double difftime(time_t end, time_t start);
#endif
int timespec_get(struct timespec *result, int base);
int timespec_getres(struct timespec *result, int base);
int clock_gettime(clockid_t id, struct timespec *result);
int clock_getres(clockid_t id, struct timespec *result);

struct tm *gmtime(const time_t *timer);
struct tm *gmtime_r(const time_t *timer, struct tm *result);
struct tm *localtime(const time_t *timer);
struct tm *localtime_r(const time_t *timer, struct tm *result);
time_t timegm(struct tm *value);
time_t mktime(struct tm *value);
size_t strftime(char *out, size_t capacity, const char *format, const struct tm *value);
char *asctime(const struct tm *value);
char *asctime_r(const struct tm *value, char *out);
char *ctime(const time_t *timer);
char *ctime_r(const time_t *timer, char *out);

#ifdef __cplusplus
}
#endif
#endif
