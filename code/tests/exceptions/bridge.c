// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#include "probe.h"

int bridge(struct trace *state, int fail) {
    // Keep a real C frame between two C++ cleanups, even with optimization.
    return inner(state, fail) + 1;
}
