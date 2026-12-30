/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Exercise the guest parser on Linux with an exact-size, writable snapshot.
 * Rename getenv for both translation units to leave the host runtime alone.
 */
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int __dimension_startup(const char *name, char ***argv);
extern const unsigned char *__dimension_file(const char *name, size_t *length);
extern const unsigned char *anomalous_file_input(size_t *length);

static unsigned char *source;
static size_t size;

const unsigned char *__dimension_snapshot(size_t *length) {
    *length = size;
    return source;
}

static void reject(const void *bytes, size_t length) {
    /* An exact-sized allocation exposes reads past the end under ASan. */
    source = malloc(length ? length : 1);
    assert(source);
    memcpy(source, bytes, length);
    size = length;
    char **args;
    assert(__dimension_startup("app", &args) == -1 && !args);
    assert(!getenv("K") && !anomalous_file_input(&length));
    free(source);
}

#define REJECT(literal) reject(literal, sizeof(literal) - 1)
#define HEADER(a, e, f) "DMS1" a "\0" e "\0" f "\0\0\0"

static void fields(void) {
    unsigned char frame[] = HEADER("\2", "\3", "\2")
        "a b\0\0K=one=two\0KEY=second\0_v0=\0"
        "input\0\3\0\0\0\0\xff!dir/a b\0\0\0\0\0";
    source = frame;
    size = sizeof frame - 1;
    char name[] = "app";
    char **args;
    assert(__dimension_startup(name, &args) == 3);
    assert(!strcmp(args[0], "app") && !strcmp(args[1], "a b") && !args[2][0] && !args[3]);
    args[0][0] = 'A';
    args[1][1] = '-';
    assert(!strcmp(name, "app") && !strcmp(args[1], "a-b"));
    assert(!strcmp(getenv("K"), "one=two") && !strcmp(getenv("KEY"), "second"));
    assert(!strcmp(getenv("_v0"), ""));
    assert(!getenv("k") && !getenv("KE") && !getenv("K=") && !getenv("") && !getenv("HOME"));
    size_t length;
    const unsigned char *file = anomalous_file_input(&length);
    assert(file && length == 3 && !memcmp(file, "\0\xff!", 3));
    assert(__dimension_file("dir/a b", &length) && !length);
    assert(!__dimension_file("a b", &length) && !__dimension_file("Input", &length));

    for (size_t i = 0; i < sizeof frame - 1; ++i)
        reject(frame, i);
    reject(frame, sizeof frame);
    REJECT("DMS2\0\0\0\0\0\0\0\0");
    REJECT("DMS1\0\0\0\0\0\0\0\1");
    REJECT(HEADER("\0", "\1", "\0") "=value\0");
    REJECT(HEADER("\0", "\1", "\0") "name\0");
    REJECT(HEADER("\0", "\1", "\0") "1A=b\0");
    REJECT(HEADER("\0", "\1", "\0") "a.b=c\0");
    REJECT(HEADER("\0", "\1", "\0") "K\xff=x\0");
    REJECT(HEADER("\0", "\2", "\0") "K=\0K=y\0");
    REJECT(HEADER("\0", "\0", "\1") "\0\0\0\0\0");
    REJECT(HEADER("\0", "\0", "\1") "input\0\xff\xff\xff\xff");
    REJECT(HEADER("\0", "\0", "\2") "input\0\0\0\0\0input\0\0\0\0\0");
}

static void limits(void) {
    unsigned char frame[65537] = HEADER("\77", "\40", "\10");
    size_t offset = 12 + 63; /* All 63 arguments are empty. */
    for (unsigned i = 0; i < 32; ++i)
        offset += (size_t)sprintf((char *)frame + offset, "K%u=value", i) + 1;
    for (unsigned i = 0; i < 8; ++i) {
        frame[offset] = (unsigned char)('a' + i);
        offset += 6; /* Name, terminator and 32-bit length. */
    }
    source = frame;
    size = offset;
    char **args;
    assert(__dimension_startup("app", &args) == 64 && !args[63][0] && !args[64]);
    assert(!strcmp(getenv("K31"), "value"));
    size_t length;
    assert(__dimension_file("h", &length) && length == 0);
    for (size_t i = 4; i <= 8; i += 2) {
        ++frame[i];
        reject(frame, offset);
        --frame[i];
    }

    memset(frame, 0, sizeof frame);
    memcpy(frame, "DMS1", 4);
    frame[8] = 1;
    memset(frame + 12, 'x', 255);
    offset = 12 + 256;
    length = 65536 - offset - 4;
    frame[offset] = (unsigned char)length;
    frame[offset + 1] = (unsigned char)(length >> 8);
    frame[65535] = 0xff;
    source = frame;
    size = 65536;
    assert(__dimension_startup(NULL, &args) == 0 && !args[0]);
    const unsigned char *file = __dimension_file((char *)frame + 12, &length);
    assert(file && length == 65536 - offset - 4 && file[length - 1] == 0xff);
    reject(frame, sizeof frame);
    memset(frame + 12, 'x', 256);
    memset(frame + 12 + 256, 0, 5);
    reject(frame, 12 + 256 + 5);

    source = NULL;
    size = 0;
    char program[65];
    memset(program, 'x', 64);
    program[64] = 0;
    assert(__dimension_startup(program, &args) == -1 && !args);
    program[63] = 0;
    assert(__dimension_startup(program, &args) == 1 && !strcmp(program, args[0]) && !args[1]);
    assert(!getenv("K31") && !anomalous_file_input(&length));
}

int main(void) {
    fields();
    limits();
    return 0;
}
