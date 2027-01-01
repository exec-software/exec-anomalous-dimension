// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include "probe.h"
#include <exception>

struct scope {
    trace &state;
    int id;
    ~scope() {
        state.order = state.order * 10 + id;
        state.depths = state.depths * 10 + std::uncaught_exceptions();
    }
};

int inner(trace *state, int fail) {
    scope second{*state, 2};
    if (fail)
        throw fault(*state);
    return 41;
}

int outer(trace &state, bool fail) {
    scope first{state, 1};
    return bridge(&state, fail);
}

detail *source(detail *p) { return p; }
void issue(int number) { throw ticket{number, {}}; }
