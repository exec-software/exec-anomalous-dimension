// Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
// SPDX-License-Identifier: MIT
#ifndef ANOMALOUS_EXCEPTION_PROBE_H
#define ANOMALOUS_EXCEPTION_PROBE_H

struct trace;
#ifdef __cplusplus
extern "C" {
#endif
int bridge(struct trace *state, int fail);
int inner(struct trace *state, int fail);
#ifdef __cplusplus
}

struct trace {
    int order = 0;
    int depths = 0;
    int destroyed = 0;
};

struct prefix {
    virtual int read() const { return 3; }
};

struct detail {
    virtual int read() const { return 7; }
    int value = 19;
};

// Catching detail must adjust the pointer away from the start of fault.
struct fault final : prefix, detail {
    explicit fault(trace &s) : state(s) {}
    ~fault() { ++state.destroyed; }
    int read() const override { return 23; }
    trace &state;
};

struct ticket {
    int number;
    unsigned char padding[1024];
};

int outer(trace &state, bool fail);
detail *source(detail *p);
void issue(int number);
#endif
#endif
