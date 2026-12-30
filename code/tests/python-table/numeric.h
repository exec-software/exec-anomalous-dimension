/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#ifndef DIMENSION_TEST_NUMERIC_H
#define DIMENSION_TEST_NUMERIC_H
#ifdef __ANOMALOUS__
/* Use the same 3.12 object prelude as the reference-count test. Only the
 * object prefix uses the limited API. Numeric storage is CPython-specific. */
#define Py_LIMITED_API 0x030B0000
#include <Python.h>
#undef Py_LIMITED_API
#include <floatobject.h>
#include <complexobject.h>
#else
#include <Python.h>
#if PY_MAJOR_VERSION != 3 || PY_MINOR_VERSION != 12 || defined(Py_TRACE_REFS) || defined(Py_DEBUG)
#error This test requires CPython 3.12 development files without trace refs
#endif
#endif
#include <stdint.h>

void numeric_layout(size_t offsets[8]);
Py_complex numeric_read(PyObject *value, const PyComplexObject *pair, unsigned index,
                        Py_complex a, Py_complex b, Py_complex c, double first,
                        Py_complex stacked, double last);
#endif
