/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#define _GNU_SOURCE 1
#include <assert.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

/* Linux extends struct tm. Compare only the nine vessel fields. */
struct guest_tm {
    int tm_sec, tm_min, tm_hour, tm_mday, tm_mon, tm_year, tm_wday, tm_yday, tm_isdst;
};

extern int *guest_anomalous_errno_location(void);
#define guest_errno (*guest_anomalous_errno_location())
extern struct guest_tm *guest_gmtime_r(const time_t *, struct guest_tm *);
extern struct guest_tm *guest_localtime_r(const time_t *, struct guest_tm *);
extern time_t guest_timegm(struct guest_tm *);
extern time_t guest_mktime(struct guest_tm *);
extern size_t guest_strftime(char *, size_t, const char *, const struct guest_tm *);
extern char *guest_asctime_r(const struct guest_tm *, char *);
extern char *guest_asctime(const struct guest_tm *);
extern char *guest_ctime_r(const time_t *, char *);
extern char *guest_ctime(const time_t *);

static struct guest_tm fields(const struct tm *t) {
    return (struct guest_tm){t->tm_sec, t->tm_min, t->tm_hour, t->tm_mday, t->tm_mon,
                             t->tm_year, t->tm_wday, t->tm_yday, t->tm_isdst};
}

static void compare(time_t seconds) {
    static const char pattern[] =
        "%a %A %b %B %c %C %d %D %e %F %g %G %h %H %I %j %m %M %n %p %r %R %S %t %T "
        "%u %U %V %w %W %x %X %y %Y %z %Z %%";
    struct tm host;
    struct guest_tm utc, local;
    /* Linux localtime_r uses UTC under TZ=UTC0. gmtime_r labels it GMT. */
    assert(localtime_r(&seconds, &host));
    struct guest_tm expected = fields(&host);
    guest_errno = EDOM;
    assert(guest_gmtime_r(&seconds, &utc) == &utc);
    assert(guest_localtime_r(&seconds, &local) == &local);
    assert(!memcmp(&utc, &expected, sizeof utc) && !memcmp(&local, &expected, sizeof local));
    assert(guest_timegm(&utc) == seconds && guest_mktime(&local) == seconds);
    assert(guest_errno == EDOM); /* Includes the valid timestamp -1. */

    char reference[512], actual[512];
    size_t length = strftime(reference, sizeof reference, pattern, &host);
    assert(length && guest_strftime(actual, sizeof actual, pattern, &utc) == length);
    assert(!strcmp(reference, actual));
    assert(ctime_r(&seconds, reference) && guest_ctime_r(&seconds, actual) == actual);
    assert(!strcmp(reference, actual));
}

static void normalize(void) {
    for (int month = -24; month <= 24; ++month) {
        struct tm host = {.tm_year = 100, .tm_mon = month, .tm_mday = -1, .tm_hour = 49,
                          .tm_min = -75, .tm_sec = 60, .tm_isdst = -1};
        struct guest_tm utc = fields(&host), local = utc;
        time_t seconds = timegm(&host);
        struct guest_tm expected = fields(&host);
        assert(guest_timegm(&utc) == seconds && guest_mktime(&local) == seconds);
        assert(!memcmp(&utc, &expected, sizeof utc) && !memcmp(&local, &expected, sizeof local));
    }
}

static void limits(void) {
    for (int sign = -1; sign <= 1; sign += 2) {
        struct guest_tm original = {.tm_year = sign < 0 ? INT_MIN : INT_MAX,
                                    .tm_mon = sign < 0 ? -1 : 12, .tm_mday = 1};
        struct guest_tm t = original;
        time_t extreme = sign < 0 ? LONG_MIN : LONG_MAX;
        guest_errno = 0;
        assert(!guest_gmtime_r(&extreme, &t) && guest_errno == EOVERFLOW);
        assert(!memcmp(&original, &t, sizeof t));
        guest_errno = 0;
        assert(guest_timegm(&t) == -1 && guest_errno == EOVERFLOW);
        assert(!memcmp(&original, &t, sizeof t));
        char text[26];
        guest_errno = 0;
        assert(!guest_asctime_r(&t, text) && guest_errno == EOVERFLOW);
    }

    time_t zero = 0;
    struct guest_tm t;
    assert(guest_gmtime_r(&zero, &t));
    char *shared = guest_asctime(&t);
    assert(shared && shared == guest_ctime(&zero) && !strcmp(shared, "Thu Jan  1 00:00:00 1970\n"));
    static const char pattern[] = "%EY-%Om-%Od %T %z";
    static const char expected[] = "1970-01-01 00:00:00 +0000";
    char out[sizeof expected + 1];
    for (size_t room = 0; room < sizeof expected; ++room) {
        memset(out, '#', sizeof out);
        guest_errno = 0;
        assert(!guest_strftime(out, room, pattern, &t) && out[room] == '#');
        if (room)
            assert(guest_errno == ERANGE && !out[0]);
    }
    assert(guest_strftime(out, sizeof expected, pattern, &t) == sizeof expected - 1);
    assert(!strcmp(out, expected) && out[sizeof expected] == '#');
    assert(!guest_strftime(out, sizeof out, "%E", &t) && guest_errno == EINVAL);
    t.tm_mon = 12;
    guest_errno = 0;
    assert(!guest_strftime(out, sizeof out, "%B", &t) && guest_errno == EINVAL);
}

int main(void) {
    struct tm start = {.tm_year = -100, .tm_mday = 1};
    time_t first = timegm(&start);
    /* Cover one Gregorian cycle across the epoch and visit every second
     * of the day. 7919 and 86400 are relatively prime. */
    for (long day = 0; day < 146097; ++day)
        compare(first + day * 86400 + day * 7919 % 86400);
    /* Cross year zero and round-trip dates well outside 32-bit time_t. */
    compare(-62167219201L);
    compare(-62167219200L);
    compare(253402300799L);
    compare(-1);
    compare(0);
    normalize();
    limits();
    puts("146097 UTC days matched Linux. Calendar normalization, overflow and format bounds passed.");
}
