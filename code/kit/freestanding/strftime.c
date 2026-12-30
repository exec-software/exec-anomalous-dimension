/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <errno.h>
#include <string.h>
#include <time.h>

static const char weekdays[][10] = {
    "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"
};
static const char months[][10] = {
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December"
};

struct output {
    char *next;
    size_t space; /* Excludes the terminator. */
};

static bool append(struct output *out, const char *text, size_t count) {
    if (count > out->space) {
        errno = ERANGE;
        return false;
    }
    memcpy(out->next, text, count);
    out->next += count;
    out->space -= count;
    return true;
}

static bool number(struct output *out, long value, unsigned width, char pad) {
    /* The widest field is a signed year derived from a 32-bit tm_year. */
    char digits[12];
    char *end = digits + sizeof digits;
    char *p = end;
    unsigned long magnitude = value < 0 ? -value : value;
    do {
        *--p = '0' + magnitude % 10;
        magnitude /= 10;
    } while (magnitude);
    while (end - p < width)
        *--p = pad;
    if (value < 0)
        *--p = '-';
    return append(out, p, (size_t)(end - p));
}

static int year_days(long year) {
    return 365 + (year % 4 == 0 && (year % 100 != 0 || year % 400 == 0));
}

static bool valid(int value, int low, int high) {
    return low <= value && value <= high;
}

/* Only fixed C-locale patterns expand into other conversions. Their fields
 * are all primitive, so at most two format calls are live at a time. */
static bool format(struct output *out, const char *pattern, const struct tm *t) {
    while (*pattern) {
        if (*pattern != '%') {
            const char *start = pattern;
            while (*pattern && *pattern != '%')
                ++pattern;
            if (!append(out, start, (size_t)(pattern - start)))
                return false;
            continue;
        }
        ++pattern;
        if (*pattern == 'E' || *pattern == 'O') {
            const char *allowed = *pattern++ == 'E' ? "cCxXyY" : "bBdehHImMSuUVwWy";
            if (!*pattern || !strchr(allowed, *pattern))
                goto invalid;
        }
        char spec = *pattern++;
        const char *text = NULL, *subformat = NULL;
        unsigned width = 2;
        long value = 0;
        switch (spec) {
        case '%': text = "%"; break;
        case 'n': text = "\n"; break;
        case 't': text = "\t"; break;
        case 'c': subformat = "%a %b %e %H:%M:%S %Y"; break;
        case 'D':
        case 'x': subformat = "%m/%d/%y"; break;
        case 'F': subformat = "%Y-%m-%d"; break;
        case 'r': subformat = "%I:%M:%S %p"; break;
        case 'R': subformat = "%H:%M"; break;
        case 'T':
        case 'X': subformat = "%H:%M:%S"; break;
        case 'a':
        case 'A':
        case 'u':
        case 'w':
            if (!valid(t->tm_wday, 0, 6))
                goto invalid;
            if (spec == 'a' || spec == 'A')
                text = weekdays[t->tm_wday];
            else {
                value = spec == 'u' && !t->tm_wday ? 7 : t->tm_wday;
                width = 1;
            }
            break;
        case 'b':
        case 'B':
        case 'h':
        case 'm':
            if (!valid(t->tm_mon, 0, 11))
                goto invalid;
            if (spec == 'm')
                value = t->tm_mon + 1;
            else
                text = months[t->tm_mon];
            break;
        case 'd':
        case 'e':
            if (!valid(t->tm_mday, 1, 31))
                goto invalid;
            value = t->tm_mday;
            break;
        case 'H':
        case 'I':
        case 'p':
            if (!valid(t->tm_hour, 0, 23))
                goto invalid;
            if (spec == 'p')
                text = t->tm_hour < 12 ? "AM" : "PM";
            else
                value = spec == 'H' ? t->tm_hour : (t->tm_hour + 11) % 12 + 1;
            break;
        case 'M':
            if (!valid(t->tm_min, 0, 59))
                goto invalid;
            value = t->tm_min;
            break;
        case 'S':
            if (!valid(t->tm_sec, 0, 60))
                goto invalid;
            value = t->tm_sec;
            break;
        case 'j':
            if (!valid(t->tm_yday, 0, 365))
                goto invalid;
            value = t->tm_yday + 1;
            width = 3;
            break;
        case 'U':
        case 'W':
            if (!valid(t->tm_yday, 0, 365) || !valid(t->tm_wday, 0, 6))
                goto invalid;
            value = (t->tm_yday + 7 - (spec == 'U' ? t->tm_wday : (t->tm_wday + 6) % 7)) / 7;
            break;
        case 'V':
        case 'G':
        case 'g':
        case 'C':
        case 'Y':
        case 'y': {
            long year = (long)t->tm_year + 1900;
            if (spec == 'V' || spec == 'G' || spec == 'g') {
                if (!valid(t->tm_yday, 0, 365) || !valid(t->tm_wday, 0, 6))
                    goto invalid;
                /* Each ISO week belongs to the year containing its Thursday. */
                int thursday = t->tm_yday + 3 - (t->tm_wday + 6) % 7;
                if (thursday < 0)
                    thursday += year_days(--year);
                else if (thursday >= year_days(year))
                    thursday -= year_days(year++);
                if (spec == 'V') {
                    value = thursday / 7 + 1;
                    break;
                }
            }
            if (spec == 'y' || spec == 'g')
                value = (year % 100 + 100) % 100;
            else {
                value = spec == 'C' ? year / 100 - (year % 100 < 0) : year;
                width = 1;
            }
            break;
        }
        case 'z':
        case 'Z':
            if (t->tm_isdst < 0)
                continue;
            text = spec == 'z' ? "+0000" : "UTC";
            break;
        default:
            goto invalid;
        }
        if (text) {
            bool short_name = spec == 'a' || spec == 'b' || spec == 'h';
            if (!append(out, text, short_name ? 3 : strlen(text)))
                return false;
        } else if (subformat) {
            if (!format(out, subformat, t))
                return false;
        } else if (!number(out, value, width, spec == 'e' ? ' ' : '0'))
            return false;
    }
    return true;
invalid:
    errno = EINVAL;
    return false;
}

size_t strftime(char *dest, size_t size, const char *pattern, const struct tm *t) {
    if (!size)
        return 0;
    if (!dest || !pattern || !t) {
        errno = EINVAL;
        return 0;
    }
    struct output out = {dest, size - 1};
    if (!format(&out, pattern, t)) {
        dest[0] = '\0';
        return 0;
    }
    *out.next = '\0';
    return size - 1 - out.space;
}

char *asctime_r(const struct tm *t, char *dest) {
    if (!t || !dest) {
        errno = EINVAL;
        return NULL;
    }
    /* A signed year must fit the four remaining positions in a 26-byte
     * destination, including its newline and terminator. */
    if (!valid(t->tm_year, -2899, 8099)) {
        errno = EOVERFLOW;
        return NULL;
    }
    return strftime(dest, 26, "%a %b %e %H:%M:%S %Y\n", t) ? dest : NULL;
}

char *asctime(const struct tm *t) {
    static char buffer[26];
    return asctime_r(t, buffer);
}

char *ctime_r(const time_t *seconds, char *dest) {
    struct tm t;
    return localtime_r(seconds, &t) ? asctime_r(&t, dest) : NULL;
}

char *ctime(const time_t *seconds) {
    struct tm *t = localtime(seconds);
    return t ? asctime(t) : NULL;
}
