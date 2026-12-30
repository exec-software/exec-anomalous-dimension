/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Test-only prelude for the installed CPython import headers. Leave their
 * table and callback declarations intact. Neither the Linux configuration
 * nor this directory is part of the target SDK's header search path.
 */
#ifndef ANOMALOUS_PYTHON_TABLE_TEST_H
#define ANOMALOUS_PYTHON_TABLE_TEST_H
#ifndef __ANOMALOUS__
#error Use the full CPython development headers for the reference
#endif

#include <stddef.h>
#include <pytypedefs.h>
#include <exports.h>

/* Static linking needs only the public declarations from pyport.h.
 * The identifier type occurs solely behind a pointer in cpython/import.h. */
#define PyAPI_FUNC(type) Py_EXPORTED_SYMBOL type
#define PyAPI_DATA(type) extern Py_EXPORTED_SYMBOL type
#define PyMODINIT_FUNC PyAPI_FUNC(PyObject *)
typedef struct _Py_Identifier _Py_Identifier;
#include <import.h>
#endif
