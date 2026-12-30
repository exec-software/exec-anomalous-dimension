/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <string.h>

/* No libstdc++, libc or hosted assertion handler is needed in either test. */
#define HAS_TYPE(expression, type) _Generic((expression), type: 1, default: 0)
static_assert(HAS_TYPE(memchr((const int *)0, 0, 0), const void *));
static_assert(HAS_TYPE(memchr((int *)0, 0, 0), void *));
static_assert(HAS_TYPE(strchr((const char *)0, 0), const char *));
static_assert(HAS_TYPE(strrchr((const char *)0, 0), const char *));
static_assert(HAS_TYPE(strstr((const char *)0, ""), const char *));
static_assert(HAS_TYPE(strpbrk((const char *)0, ""), const char *));
static_assert(HAS_TYPE((strchr)((const char *)0, 0), char *));
static_assert(HAS_TYPE(strchr("literal", 0), char *));

int test_strings(void) {
    const unsigned char bytes[] = {1, 0, 255, 2};
    unsigned char copy[5] = {8, 8, 8, 8, 8};
    static_assert(HAS_TYPE(memchr(bytes, 0, 1), const void *));
    if (memccpy(copy, bytes, -1, 4) != copy + 3 ||
        memcmp(copy, bytes, 3) || copy[3] != 8)
        return 1;
    if (memccpy(copy, bytes, 5, 4) || memcmp(copy, bytes, 4) || copy[4] != 8)
        return 2;
    if (memccpy(copy, bytes, 1, 0) || memchr(copy, 1, 0) ||
        memchr(bytes, 0x1ff, 3) != bytes + 2 || memchr(bytes, 2, 3))
        return 3;
    if (memset_explicit(copy + 1, 0x1ef, 3) != copy + 1 ||
        memcmp(copy, "\x01\xef\xef\xef\x08", 5))
        return 4;
    const unsigned char *where = bytes;
    int target = 0;
    size_t count = 2;
    if (memchr(where++, target++, count++) != bytes + 1 ||
        where != bytes + 1 || target != 1 || count != 3)
        return 5;

    char buffer[12];
    memset(buffer, '!', sizeof buffer);
    if (strncpy(buffer, "xy", 5) != buffer || memcmp(buffer, "xy\0\0\0!", 6))
        return 6;
    if (strncpy(buffer, "abcdef", 5) != buffer || memcmp(buffer, "abcde!", 6))
        return 7;
    if (strncpy(buffer, "x", 0) != buffer || buffer[0] != 'a')
        return 8;
    if (strcpy(buffer, "ab") != buffer || strcat(buffer, "cd") != buffer ||
        strncat(buffer, "efg", 2) != buffer || strcmp(buffer, "abcdef") || buffer[7] != '!')
        return 9;
    if (strncat(buffer, "h", 3) != buffer || strncat(buffer, "i", 0) != buffer ||
        strcmp(buffer, "abcdefh") || buffer[8] != '!')
        return 10;
    if (strncmp("abc", "abd", 2) || strncmp("a", "ab", 2) >= 0 ||
        strncmp("\xff", "\x7f", 1) <= 0 || strncmp("x", "y", 0) ||
        strncmp("x\0a", "x\0b", 3))
        return 11;

    const char sample[] = "ababa";
    static_assert(HAS_TYPE(strchr(sample, 0), const char *));
    char *(*raw_search)(const char *, int) = strchr;
    if (raw_search(sample, 'b') != sample + 1 || strrchr(sample, 'b') != sample + 3 ||
        strchr(sample, 0) != sample + 5 || strrchr(sample, 0) != sample + 5 ||
        strchr(sample, 'c') || strrchr(sample, 'c'))
        return 12;
    if (strspn(sample, "ba") != 5 || strspn(sample, "") != 0 ||
        strcspn(sample, "b") != 1 || strcspn(sample, "") != 5 ||
        strpbrk(sample, "xb") != sample + 1 || strpbrk(sample, ""))
        return 13;
    if (strstr(sample, "aba") != sample || strstr(sample, "bab") != sample + 1 ||
        strstr(sample, "") != sample || strstr(sample, "ababaa") || strstr("", "b"))
        return 14;
    return 0;
}
