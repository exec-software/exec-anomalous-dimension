/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdlib.h>

#ifdef ANOMALOUS_STARTUP
#include <stdint.h>
#ifdef ANOMALOUS_WRITABLE
#include "file_internal.h"
#endif
#include <string.h>

extern const unsigned char *__dimension_snapshot(size_t *length);

/* Each launch owns a writable copy of the snapshot until task retirement.
 * Only the pointer tables and the program name need separate storage.
 * Both the strings and the tables outlive main for exit handlers. */
enum { max_args = 63, max_vars = 32, max_files = 8 };
static char program[64];
static char *arguments[max_args + 2];
static struct variable {
    char *name;
    char *value;
} variables[max_vars];
static struct file {
    const char *name;
    const unsigned char *data;
    size_t length;
} files[max_files];
static size_t variable_count, file_count;

static char *lookup(const char *name, size_t length, size_t count) {
    for (size_t i = 0; i < count; ++i) {
        const struct variable *v = &variables[i];
        if ((size_t)(v->value - v->name - 1) == length && !memcmp(name, v->name, length))
            return v->value;
    }
    return NULL;
}

char *getenv(const char *name) {
    return lookup(name, strlen(name), variable_count);
}

static const struct file *find_file(const char *name, size_t count) {
    for (size_t i = 0; i < count; ++i)
        if (!strcmp(name, files[i].name))
            return &files[i];
    return NULL;
}

const unsigned char *__dimension_file(const char *name, size_t *length) {
    const struct file *file = find_file(name, file_count);
    if (!file)
        return NULL;
    *length = file->length;
    return file->data;
}

const unsigned char *anomalous_file_input(size_t *length) {
    return __dimension_file("input", length);
}

/* DMS1 uses little-endian fields. File lengths can be unaligned. */
static unsigned u16(const unsigned char *p) {
    return p[0] | (unsigned)p[1] << 8;
}

static char *take_string(unsigned char **cursor, const unsigned char *end) {
    unsigned char *start = *cursor;
    unsigned char *nul = memchr(start, 0, (size_t)(end - start));
    if (!nul)
        return NULL;
    *cursor = nul + 1;
    return (char *)start;
}

static char *separator(char *key) {
    for (char *p = key; ; ++p) {
        char c = *p;
        if (c == '=' && p != key)
            return p;
        if (c != '_' && !(c >= 'a' && c <= 'z') && !(c >= 'A' && c <= 'Z') &&
            !(p != key && c >= '0' && c <= '9'))
            return NULL;
    }
}

int __dimension_startup(const char *name, char ***argv) {
    /* Publish only a complete frame, even after a prior successful parse. */
    variable_count = file_count = 0;
    *argv = NULL;
    int argc = 0;
    if (name) {
        size_t length = strlen(name);
        if (length >= sizeof program)
            return -1;
        memcpy(program, name, length + 1);
        arguments[argc++] = program;
    }

    size_t size;
    unsigned char *p = (unsigned char *)__dimension_snapshot(&size);
    if (p) {
        if (size < 12 || size > 65536 || memcmp(p, "DMS1", 4))
            return -1;
#ifdef ANOMALOUS_WRITABLE
        unsigned output = u16(p + 10);
        if (output > 2)
            return -1;
#else
        if (u16(p + 10))
            return -1;
#endif
        unsigned nargs = u16(p + 4), nvars = u16(p + 6), nfiles = u16(p + 8);
        if (nargs > max_args || nvars > max_vars || nfiles > max_files)
            return -1;
        const unsigned char *end = p + size;
        p += 12;
        for (unsigned i = 0; i < nargs; ++i) {
            char *arg = take_string(&p, end);
            if (!arg)
                return -1;
            arguments[argc++] = arg;
        }
        for (unsigned i = 0; i < nvars; ++i) {
            char *key = take_string(&p, end);
            char *equals = key ? separator(key) : NULL;
            if (!equals || lookup(key, (size_t)(equals - key), i))
                return -1;
            variables[i] = (struct variable){key, equals + 1};
        }
        for (unsigned i = 0; i < nfiles; ++i) {
            char *path = take_string(&p, end);
            if (!path || !*path || strlen(path) > 255 || find_file(path, i) || end - p < 4)
                return -1;
            size_t length = u16(p) | (size_t)u16(p + 2) << 16;
            p += 4;
            if (length > (size_t)(end - p))
                return -1;
            files[i] = (struct file){path, p, length};
            p += length;
        }
#ifdef ANOMALOUS_WRITABLE
        if (output == 1) {
            char *path = take_string(&p, end);
            if (!path || !*path || strlen(path) > 255 || !strcmp(path, "input") || p != end)
                return -1;
            const struct file *seed = find_file(path, nfiles);
            if (__dimension_grant(path, seed ? seed->data : NULL, seed ? seed->length : 0))
                return -1;
        } else if (output == 2) {
            if (p != end || __dimension_grant(NULL, NULL, 0))
                return -1;
        }
#endif
        if (p != end)
            return -1;
        variable_count = nvars;
        file_count = nfiles;
    }
    arguments[argc] = NULL;
    *argv = arguments;
    return argc;
}
#else
/* Raw-input and embedded programs have no environment. */
char *getenv(const char *name) {
    (void)name;
    return NULL;
}
#endif
