/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include "numeric.h"
#include <stddef.h>
#include <stdio.h>
#include <string.h>

static uint64_t sample(unsigned i) {
    static const uint64_t edges[] = {
        0, UINT64_C(0x8000000000000000), 1, UINT64_C(0x000fffffffffffff),
        UINT64_C(0x0010000000000000), UINT64_C(0x7fefffffffffffff),
        UINT64_C(0x7ff0000000000000), UINT64_C(0xfff0000000000000),
        UINT64_C(0x7ff8000000000001), UINT64_C(0xfff8123456789abc)
    };
    if (i < sizeof edges / sizeof edges[0])
        return edges[i];
    static uint64_t state;
    if (!state)
        state = UINT64_C(0x361982cf3b02d57c);
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    /* Keep NaN payloads but avoid signaling NaNs. */
    if ((state >> 52 & 2047) == 2047)
        return state | (UINT64_C(1) << 51);
    return state;
}

static uint64_t bits(double value) {
    uint64_t result;
    memcpy(&result, &value, sizeof result);
    return result;
}

static int check(void) {
    size_t fields[8];
    numeric_layout(fields);
    const size_t local[] = {
        sizeof(PyFloatObject), _Alignof(PyFloatObject), offsetof(PyFloatObject, ob_fval),
        sizeof(PyComplexObject), _Alignof(PyComplexObject), offsetof(PyComplexObject, cval),
        sizeof(Py_complex), offsetof(Py_complex, imag)
    };
    if (memcmp(fields, local, sizeof fields))
        return 1;
    if (printf("PyFloatObject %zu %zu %zu PyComplexObject %zu %zu %zu Py_complex %zu %zu\n",
               fields[0], fields[1], fields[2], fields[3], fields[4], fields[5], fields[6], fields[7]) < 0)
        return 2;

    enum { rounds = 4096 };
    static const unsigned char order[][2] = {
        {0, 2}, {1, 9}, {4, 5}, {7, 6}, {11, 3}, {8, 10}, {12, 0}
    };
    uint64_t checksum = 0;
    for (unsigned i = 0; i < rounds; ++i) {
        double x[13];
        for (unsigned j = 0; j < 13; ++j) {
            uint64_t raw = sample(i + j);
            memcpy(&x[j], &raw, sizeof raw);
        }
#ifdef __ANOMALOUS__
        /* Plain records only. There is no interpreter or type object. */
        PyFloatObject scalar = {.ob_fval = x[0]};
        PyComplexObject pair = {.cval = {x[1], x[2]}};
        PyObject *number = (PyObject *)&scalar;
        PyComplexObject *z = &pair;
#else
        PyObject *number = PyFloat_FromDouble(x[0]);
        PyObject *object = PyComplex_FromDoubles(x[1], x[2]);
        if (!number || !object) {
            Py_XDECREF(number);
            Py_XDECREF(object);
            return 3;
        }
        PyComplexObject *z = (PyComplexObject *)object;
#endif
        unsigned mismatches = 0;
        for (unsigned j = 0; j < sizeof order / sizeof order[0]; ++j) {
            Py_complex result = numeric_read(number, z, j,
                (Py_complex){x[3], x[4]}, (Py_complex){x[5], x[6]},
                (Py_complex){x[7], x[8]}, x[9], (Py_complex){x[10], x[11]}, x[12]);
            uint64_t real = bits(result.real), imag = bits(result.imag);
            mismatches += real != bits(x[order[j][0]]) || imag != bits(x[order[j][1]]);
            checksum = (checksum * 257 + real) * 257 + imag;
        }
#ifndef __ANOMALOUS__
        Py_DECREF(number);
        Py_DECREF(object);
#endif
        if (mismatches)
            return 4;
    }
    return printf("%d numeric pairs, %d calls, checksum %016lx\n",
                  rounds, rounds * 7, checksum) < 0 ? 5 : 0;
}

int main(void) {
#ifdef __ANOMALOUS__
    return check();
#else
    if (PY_VERSION_HEX != TEST_PY_VERSION || Py_Version != TEST_PY_VERSION) {
        fputs("Interpreter, library and development headers must match.\n", stderr);
        return 8;
    }
    PyConfig config;
    PyConfig_InitIsolatedConfig(&config);
    config.site_import = 0;
    PyStatus status = Py_InitializeFromConfig(&config);
    PyConfig_Clear(&config);
    if (PyStatus_Exception(status))
        return 6;
    int result = check();
    return Py_FinalizeEx() < 0 ? 7 : result;
#endif
}
