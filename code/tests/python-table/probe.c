/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <Python.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>

#ifndef __ANOMALOUS__
_Static_assert(PY_MAJOR_VERSION == 3 && PY_MINOR_VERSION == TEST_PY_MINOR,
               "Python.h and PYTHON_FOR_BUILD must match");
#endif

/* The linker supplies the unmodified config.c table. A stand-in reports
 * its own identity, making a swapped or lost callback visible in the log. */
static const char *called;
#define CALLBACK(symbol) PyObject *symbol(void) { called = #symbol; return NULL; }
#include "callbacks.inc"
#undef CALLBACK

extern struct _inittab _PyImport_Inittab[];
_Static_assert(TABLE_BYTES % sizeof(struct _inittab) == 0, "partial table entry");
static PyObject *replacement(void) { called = "replaced"; return NULL; }

int main(void) {
    const size_t count = TABLE_BYTES / sizeof(struct _inittab);
    volatile struct _inittab *table = _PyImport_Inittab;
    if (count < 2 || table[count - 1].name || table[count - 1].initfunc)
        return 1;
    if (printf("layout %zu %zu %zu %zu\n", sizeof(*table), _Alignof(struct _inittab),
               offsetof(struct _inittab, name), offsetof(struct _inittab, initfunc)) < 0)
        return 2;

    /* One console write per row would exceed the 15-write task budget. */
    char block[512];
    size_t used = 0;
    for (size_t i = 0; i + 1 < count; ++i) {
        const char *name = table[i].name;
        PyObject *(*init)(void) = table[i].initfunc;
        if (!name)
            return 3;
        called = NULL;
        if (init && (init() || !called))
            return 4;
        const char *symbol = init ? called : "-";
        size_t size = strlen(name) + strlen(symbol) + 2;
        if (size >= sizeof block)
            return 5;
        if (used + size >= sizeof block) {
            if (fwrite(block, 1, used, stdout) != used)
                return 6;
            used = 0;
        }
        int n = snprintf(block + used, sizeof block - used, "%s %s\n", name, symbol);
        if (n < 0 || (size_t)n != size)
            return 7;
        used += size;
    }
    if (fwrite(block, 1, used, stdout) != used)
        return 8;

    /* Leave both relocations changed for the next launch to detect. */
    table[0].name = "changed";
    table[0].initfunc = replacement;
    called = NULL;
    if (strcmp(table[0].name, "changed") || table[0].initfunc() ||
        !called || strcmp(called, "replaced"))
        return 9;
    return 0;
}
