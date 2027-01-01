/* Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
 * SPDX-License-Identifier: MIT
 */
#include <stdlib.h>
#ifdef ANOMALOUS_WRITABLE
#include "file_internal.h"
#endif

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

#ifdef ANOMALOUS_LIFETIMES
/* Each executable has a single lifetime. Its identity is the address of
 * this token. There is no dynamic loading or individual DSO teardown. */
const unsigned char __dso_handle = 0;
struct destructor {
    void (*destroy)(void *);
    void *object;
    unsigned preceding;
};
static struct destructor destructors[capacity];
static unsigned destructor_count;

int __cxa_atexit(void (*destroy)(void *), void *object, void *image) {
    /* Clang does not check the return value when registering destructors.
     * Fail explicitly instead of continuing with a missing cleanup. */
    if (!destroy || image != &__dso_handle)
        nyrt_fail("Invalid C++ vessel destructor");
    if (destructor_count == capacity)
        nyrt_fail("C++ vessel destructor limit");
    destructors[destructor_count++] = (struct destructor){destroy, object, normal.count};
    return 0;
}

static void run_normal(void) {
    /* The saved depth interleaves the two signatures in reverse order.
     * Pop before calling so a handler can create a local static or
     * register another handler, even at the registration limit. */
    while (normal.count || destructor_count) {
        if (destructor_count && destructors[destructor_count - 1].preceding == normal.count) {
            struct destructor *item = &destructors[--destructor_count];
            item->destroy(item->object);
        } else {
            normal.items[--normal.count]();
        }
    }
}

#else
#define run_normal() run(&normal)
#endif

#ifdef ANOMALOUS_STATIC_GUARDS
/* The Itanium ABI reserves the first byte for the completed flag read
 * directly by Clang. A second byte detects recursion in a single task.
 * Sharing these guards between threads would require synchronization. */
int __cxa_guard_acquire(unsigned char *guard) {
    if (guard[0])
        return 0;
    if (guard[1])
        nyrt_fail("C++ vessel recursive static initialization");
    guard[1] = 1;
    return 1;
}

void __cxa_guard_release(unsigned char *guard) {
    guard[1] = 0;
    guard[0] = 1;
}

void __cxa_guard_abort(unsigned char *guard) {
    guard[1] = 0;
}
#endif

int atexit(void (*handler)(void)) {
    return add(&normal, handler);
}

int at_quick_exit(void (*handler)(void)) {
    return add(&quick, handler);
}

#if defined(ANOMALOUS_HEAP_USAGE) || defined(ANOMALOUS_ARENA_USAGE)
#include <anomalous.rite/vessel.h>
#include <stdint.h>
#endif

#ifdef ANOMALOUS_HEAP_USAGE
extern void __dimension_heap_usage(uint32_t *live, uint32_t *peak);

static void put_count(char *digits, uint32_t bytes) {
    for (int i = 5; i >= 0; --i) {
        digits[i] = (char)('0' + bytes % 10);
        bytes /= 10;
    }
}

static int report_heap(int status) {
    uint32_t live, peak;
    __dimension_heap_usage(&live, &peak);
    char text[] = "heap live = 000000 bytes, peak = 000000 bytes\n";
    put_count(text + sizeof "heap live = " - 1, live);
    put_count(text + sizeof "heap live = 000000 bytes, peak = " - 1, peak);
    if (anomalous_rite_console_write(text) != (int64_t)(sizeof text - 1))
        return 125;
    return status;
}
#else
#define report_heap(status) (status)
#endif

#ifdef ANOMALOUS_ARENA_USAGE
extern uint64_t nyrt_heap_used(void);

/* Sample before Ny resets its cursor. Freed C blocks remain reserved for
 * reuse. The diagnostic needs no heap, open stream or stdout grant. */
static int report_arena(int status) {
    uint64_t bytes = nyrt_heap_used();
    char text[] = "arena reserved = 000000 bytes\n";
    for (size_t end = sizeof text - sizeof " bytes\n", i = 0; i < 6; ++i) {
        text[--end] = (char)('0' + bytes % 10);
        bytes /= 10;
    }
    if (bytes || anomalous_rite_console_write(text) != (int64_t)(sizeof text - 1))
        return 125;
    return status;
}
#else
#define report_arena(status) (status)
#endif

/* Clang's private five-pointer jump buffer keeps the return inside the
 * Ny call. Never jump past Ny's context teardown or into the kernel.
 * The builtin accepts only 1 as its jump value, so store all 32 status
 * bits separately, including zero. Keep the saved frame live over main. */
static void *entry[5];
static int result;

__attribute__((disable_tail_calls))
int __wrap_anomalous_main(void) {
    normal.count = quick.count = 0;
#ifdef ANOMALOUS_LIFETIMES
    destructor_count = 0;
#endif
    if (__builtin_setjmp(entry))
        return report_arena(report_heap(result));
    int status = __real_anomalous_main();
    run_normal();
#ifdef ANOMALOUS_WRITABLE
    status = __dimension_writeback(status);
#endif
    return report_arena(report_heap(status));
}

void _Exit(int status) {
    result = status;
    __builtin_longjmp(entry, 1);
}

void exit(int status) {
    run_normal();
#ifdef ANOMALOUS_WRITABLE
    status = __dimension_writeback(status);
#endif
    _Exit(status);
}

void quick_exit(int status) {
    run(&quick);
    _Exit(status);
}

void abort(void) {
    nyrt_fail("C vessel aborted");
}
