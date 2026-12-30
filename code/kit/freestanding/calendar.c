/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <limits.h>
#include <time.h>

static_assert(sizeof(time_t) == 8 && sizeof(int) == 4);

enum { seconds_per_day = 86400, days_per_era = 146097 };

static long floor_div(long n, long d) {
    return n / d - (n % d < 0);
}

static int month_days(long year, int month) {
    static const unsigned char length[] = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31};
    bool leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
    return length[month] + (month == 1 && leap);
}

/* Count days from January 1 of year 1. Floor division also handles
 * the leap year zero and years before it. */
static long year_start(long year) {
    long n = year - 1;
    return n * 365 + floor_div(n, 4) - floor_div(n, 100) + floor_div(n, 400);
}

struct tm *gmtime_r(const time_t *timer, struct tm *result) {
    if (!timer || !result) {
        errno = EINVAL;
        return NULL;
    }
    long days = floor_div(*timer, seconds_per_day);
    int second = (int)(*timer % seconds_per_day);
    if (second < 0)
        second += seconds_per_day;
    long absolute = days + year_start(1970);
    long era = floor_div(absolute, days_per_era);
    int day = (int)(absolute - era * days_per_era);
    /* The last century in an era and the last year in a four-year
     * group each have one extra day. Keep it in the final subdivision. */
    int century = day / 36524;
    if (century == 4)
        century = 3;
    day -= century * 36524;
    int quad = day / 1461;
    day -= quad * 1461;
    int single = day / 365;
    if (single == 4)
        single = 3;
    day -= single * 365;
    long year = era * 400 + century * 100 + quad * 4 + single + 1;
    if (year - 1900 < INT_MIN || year - 1900 > INT_MAX) {
        errno = EOVERFLOW;
        return NULL;
    }

    int month = 0, yday = day;
    while (day >= month_days(year, month)) {
        day -= month_days(year, month);
        ++month;
    }
    *result = (struct tm){
        .tm_sec = second % 60, .tm_min = second / 60 % 60, .tm_hour = second / 3600,
        .tm_mday = day + 1, .tm_mon = month, .tm_year = (int)(year - 1900),
        .tm_wday = (int)((days % 7 + 11) % 7), .tm_yday = yday, .tm_isdst = 0
    };
    return result;
}

struct tm *gmtime(const time_t *timer) {
    static struct tm shared;
    return gmtime_r(timer, &shared);
}

struct tm *localtime_r(const time_t *timer, struct tm *result) {
    return gmtime_r(timer, result);
}

struct tm *localtime(const time_t *timer) {
    return gmtime(timer);
}

time_t timegm(struct tm *value) {
    if (!value) {
        errno = EINVAL;
        return -1;
    }
    /* Every input is a signed 32-bit field. Even with all fields at
     * their extremes the resulting count fits in signed 64-bit seconds.
     * Normalize the month before interpreting the day of the month. */
    long extra = floor_div(value->tm_mon, 12);
    long year = 1900L + value->tm_year + extra;
    int month = (int)(value->tm_mon - 12 * extra);
    long days = year_start(year) - year_start(1970) + value->tm_mday - 1;
    for (int i = 0; i < month; ++i)
        days += month_days(year, i);
    time_t timer = days * seconds_per_day + value->tm_hour * 3600L +
                   value->tm_min * 60L + value->tm_sec;
    return gmtime_r(&timer, value) ? timer : -1;
}

time_t mktime(struct tm *value) {
    return timegm(value);
}
