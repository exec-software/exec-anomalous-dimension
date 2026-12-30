/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Linux fixture. Only this side uses libc. Prefix every guest symbol in
 * the test object so libc and the vessel can parse the same input.
 */
#define _GNU_SOURCE 1
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

extern int *guest_anomalous_errno_location(void);
extern long guest_strtol(const char *, char **, int);
extern long long guest_strtoll(const char *, char **, int);
extern unsigned long guest_strtoul(const char *, char **, int);
extern unsigned long long guest_strtoull(const char *, char **, int);
#define guest_errno (*guest_anomalous_errno_location())

static unsigned count;

static void compare(const char *text, int base) {
    char *end, *first, *second;
    ++count;
    errno = EDOM;
    long expected = strtol(text, &end, base);
    int error = errno;
    guest_errno = EDOM;
    long value = guest_strtol(text, &first, base);
    int first_error = guest_errno;
    guest_errno = EDOM;
    long long wide = guest_strtoll(text, &second, base);
    if (expected != value || expected != wide || first != end || second != end ||
        first_error != error || guest_errno != error) {
        fprintf(stderr, "Signed conversion differed at case %u, base %d, input '%s'\n",
                count, base, text);
        exit(1);
    }

    errno = EDOM;
    unsigned long limit = strtoul(text, &end, base);
    error = errno;
    guest_errno = EDOM;
    unsigned long magnitude = guest_strtoul(text, &first, base);
    first_error = guest_errno;
    guest_errno = EDOM;
    unsigned long long full = guest_strtoull(text, &second, base);
    if (limit != magnitude || limit != full || first != end || second != end ||
        first_error != error || guest_errno != error) {
        fprintf(stderr, "Unsigned conversion differed at case %u, base %d, input '%s'\n",
                count, base, text);
        exit(1);
    }
}

static unsigned next(void) {
    static unsigned state = 0x9147ec;
    state = 1664525u * state + 1013904223u;
    return state;
}

int main(void) {
    if (strtol("0b11", NULL, 0) != 3 || strtoul("0B11", NULL, 2) != 3) {
        fputs("The reference check needs libc with C23 binary conversion.\n", stderr);
        return 1;
    }
    static const char *const edges[] = {
        "", " ", "-", " +", "0", "-0", "0x", "0B", "0b2", "0x1", "0Xz", "-0b1011!",
        "-0xFf", "-0b111 0b", "\v\f \t\r\n-13!", "0xfffG", "0b10000000", "0o77", "-0b",
        "-0X", "\x80", "0\x80", "123\xff", "0x\xff", "-0008", "18446744073709551615",
        "-18446744073709551615", "18446744073709551616", "-18446744073709551616",
        "-9223372036854775808", "9223372036854775808", "9223372036854775807",
        "-9223372036854775809", "-0x8000000000000000", "0x7fffffffffffffff",
        "0xffffffffffffffff", "-0x10000000000000000", "09'12", "1010'0101", "0b01_11",
    };
    // Place each terminator immediately before an unreadable page.
    long page = sysconf(_SC_PAGESIZE);
    if (page < 64)
        return 2;
    char *mem = mmap(NULL, 2 * page, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (mem == MAP_FAILED || mprotect(mem + page, page, PROT_NONE))
        return 3;
    for (size_t i = 0; i < sizeof edges / sizeof edges[0]; ++i) {
        char *text = mem + page - 1 - strlen(edges[i]);
        strcpy(text, edges[i]);
        for (int base = 0; base <= 36; ++base)
            if (base != 1)
                compare(text, base);
    }
    munmap(mem, 2 * page);

    static const char *const starts[] = {
        "", "-", "  +", "  -", "\n+0x", "0X", "0b", "-0B", "0", "\t0", "-0x", " -0b",
    };
    for (unsigned i = 0; i < 500000; ++i) {
        unsigned base = next() % 37;
        if (base == 1)
            base = 0;
        unsigned radix = base ? base : 2 + next() % 35;
        char text[180];
        strcpy(text, starts[next() % (sizeof starts / sizeof starts[0])]);
        size_t pos = strlen(text);
        size_t digits = next() % 155;
        for (size_t j = 0; j < digits; ++j) {
            unsigned d = next() % (radix + (i % 3 == 0));
            text[pos++] = d < 10 ? '0' + d : (i % 5 ? 'a' : 'A') + d - 10;
        }
        text[pos++] = '!';
        text[pos] = 0;
        compare(text, base);
    }
    printf("%u signed and unsigned integer cases matched libc, including guard-page inputs.\n", count);
    return 0;
}
