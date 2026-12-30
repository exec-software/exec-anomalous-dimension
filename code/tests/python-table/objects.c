/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * CPython 3.12 exposes inline reference operations to 3.11 limited-API
 * clients. The 3.12 API level would call into the interpreter instead.
 */
#define Py_LIMITED_API 0x030B0000
#include <Python.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>

static PyObject *owner;
static unsigned releases;

/* Only the header and its inline operations are under test. These records
 * have no Python type or interpreter. Observe the final release directly. */
void _Py_Dealloc(PyObject *object) {
    if (owner || Py_REFCNT(object) != 0)
        abort();
    ++releases;
    free(object);
}

int main(void) {
    if (printf("PyObject %zu %zu %zu %zu PyVarObject %zu %zu\n",
               sizeof(PyObject), _Alignof(PyObject), offsetof(PyObject, ob_refcnt),
               offsetof(PyObject, ob_type), sizeof(PyVarObject), offsetof(PyVarObject, ob_size)) < 0)
        return 1;
    for (unsigned i = 0; i < 64; ++i) {
        owner = calloc(1, sizeof(PyObject));
        if (!owner)
            return 2;
        Py_SET_REFCNT(owner, 1);
        PyObject *copy = Py_NewRef(owner);
        Py_XINCREF(copy);
        if (copy != owner || Py_REFCNT(owner) != 3)
            return 3;
        Py_XDECREF(copy);
        Py_CLEAR(copy);
        if (copy || Py_REFCNT(owner) != 1 || releases != i)
            return 4;
        Py_CLEAR(owner);
        Py_XDECREF(owner);
        if (owner || releases != i + 1)
            return 5;
    }
    return printf("Final releases %u\n", releases) < 0;
}
