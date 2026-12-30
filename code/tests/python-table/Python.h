/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 *
 * Test-only prelude for the installed CPython headers. Leave their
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
#ifdef Py_LIMITED_API
/* The object probe uses the 3.12 header's inline operations. Supply only
 * the prelude they need on little-endian x86-64. Leave object.h intact. */
#include <assert.h>
#include <stdint.h>
#include <limits.h>
#include <string.h>
#define _Py_CAST(type, expr) ((type)(expr))
#define _Py_NULL NULL
#define Py_ALWAYS_INLINE __attribute__((always_inline))
#define PY_INT32_T int32_t
#define PY_UINT32_T uint32_t
#define PY_BIG_ENDIAN 0
#define SIZEOF_VOID_P __SIZEOF_POINTER__
typedef intptr_t Py_ssize_t;
typedef Py_ssize_t Py_hash_t;
#include <object.h>
#else
#define PyMODINIT_FUNC PyAPI_FUNC(PyObject *)
typedef struct _Py_Identifier _Py_Identifier;
#include <import.h>
#endif
#endif
