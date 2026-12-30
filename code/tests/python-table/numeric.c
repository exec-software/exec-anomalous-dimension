/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include "numeric.h"
#include <stddef.h>

void numeric_layout(size_t offsets[8]) {
    offsets[0] = sizeof(PyFloatObject);
    offsets[1] = _Alignof(PyFloatObject);
    offsets[2] = offsetof(PyFloatObject, ob_fval);
    offsets[3] = sizeof(PyComplexObject);
    offsets[4] = _Alignof(PyComplexObject);
    offsets[5] = offsetof(PyComplexObject, cval);
    offsets[6] = sizeof(Py_complex);
    offsets[7] = offsetof(Py_complex, imag);
}

/* Seven doubles occupy XMM0..6. The next pair needs two registers, so
 * the entire pair goes on the stack. The final scalar still fits XMM7.
 * Returning a pair exercises XMM0 and XMM1 in the opposite direction. */
Py_complex numeric_read(PyObject *value, const PyComplexObject *pair, unsigned index,
                        Py_complex a, Py_complex b, Py_complex c, double first,
                        Py_complex stacked, double last) {
    switch (index) {
    case 0: return (Py_complex){PyFloat_AS_DOUBLE(value), pair->cval.imag};
    case 1: return (Py_complex){pair->cval.real, first};
    case 2: return (Py_complex){a.imag, b.real};
    case 3: return (Py_complex){c.real, b.imag};
    case 4: return (Py_complex){stacked.imag, a.real};
    case 5: return (Py_complex){c.imag, stacked.real};
    default: return (Py_complex){last, PyFloat_AS_DOUBLE(value)};
    }
}
