/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdlib.h>

extern int __real_anomalous_main(void);
[[noreturn]] extern void nyrt_fail(const char *message);

/* Each single-threaded task has its own zero-initialized state. Handler
 * registration must work even after the shared allocation arena fills. */
enum { capacity = 32 };
struct handlers {
    void (*items[capacity])(void);
    unsigned count;
};
static struct handlers normal, quick;

static int add(struct handlers *list, void (*handler)(void)) {
    if (!handler || list->count == capacity)
        return -1;
    list->items[list->count++] = handler;
    return 0;
}

static void run(struct handlers *list) {
    /* Pop first so a callback can register the next callback to run. */
    while (list->count)
        list->items[--list->count]();
}

int atexit(void (*handler)(void)) {
    return add(&normal, handler);
}

int at_quick_exit(void (*handler)(void)) {
    return add(&quick, handler);
}

/* Clang's private five-pointer jump buffer keeps the return inside the
 * Ny call. Never jump past Ny's context teardown or into the kernel.
 * The builtin accepts only 1 as its jump value, so store all 32 status
 * bits separately, including zero. Keep the saved frame live over main. */
static void *entry[5];
static int result;

__attribute__((disable_tail_calls))
int __wrap_anomalous_main(void) {
    normal.count = quick.count = 0;
    if (__builtin_setjmp(entry))
        return result;
    int status = __real_anomalous_main();
    run(&normal);
    return status;
}

void _Exit(int status) {
    result = status;
    __builtin_longjmp(entry, 1);
}

void exit(int status) {
    run(&normal);
    _Exit(status);
}

void quick_exit(int status) {
    run(&quick);
    _Exit(status);
}

void abort(void) {
    nyrt_fail("C vessel aborted");
}
