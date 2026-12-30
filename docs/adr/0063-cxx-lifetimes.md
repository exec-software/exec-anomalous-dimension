<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0063 · Initialize and destroy C++ objects across translation units

Accepted on 2026-12-30. Extends [termination](0043-program-termination.md),
[writable data](0045-initialized-state.md), [launch arguments](0060-console-startup.md)
and [GNU strings](0061-gnu-strings.md).

## Problem

A C++ program can construct an owning string before entering `main`, use
it from another translation unit and initialize a local cache on demand.
The freestanding compiler normally diagnoses global initialization and
exit-time destructors. The Ny binding rejects constructor sections and
the console accepts only eight ELF sections. A separate destructor pass
would also lose the order of C callbacks interleaved with C++ objects.

## Decision

For freestanding C++, request `--static-lifetimes` from a NIL driver that
advertises it. Older drivers retain their existing diagnostics. Clang
emits the static initializer arrays, destructor registrations and Itanium
guard calls. The Dimension runtime implements these for one task.

For `--main NAME` and `--main-void`, inspect the selected objects after
archive member selection. When an initializer array is present, derive a
temporary map from the reviewed Ny binding. Collect numeric priorities in
ascending order, then ordinary arrays in link order. Place the resolved
function pointers first in read-only `.rodata`, before the constants and
any writable-data template. GNU ld's `READONLY` prevents the writable
input array from changing the output section type or permissions. Check
section sizes, priorities and the resolved code bounds before publishing
the ELF or its debug companion. Keep the existing entry and load map.

The main adapter calls the table after Ny creates its context, writable
initializers are restored and any startup record has passed validation.
A constructor can therefore use allocation, `getenv` and launch files.
A rejected startup record returns 126 before running any constructors.
Native `anomalous_main` still rejects constructor arrays and receives no
destructor service. A dynamically initialized local static with trivial
destruction only needs the guard routines, which work with either entry.

The single-image ABI uses the address of `__dso_handle` to identify
the program. Each `__cxa_atexit` registration saves the depth of the
normal C callback list alongside the destructor and object. Drain both
lists in reverse registration order on return or `exit`. Pop before
calling so a handler may register another callback. An exit during
construction destroys only objects that completed registration.
`quick_exit` runs its own C handlers. `_Exit` skips all handlers.

The first byte of a local static guard records completed initialization.
The second records an initializer in progress. Release marks completion,
abort permits retry and recursive acquisition fails the task. A fresh
launch has fresh zero-filled guards, object storage and callback lists.

## Tradeoffs

The runtime permits 32 C++ destructors in addition to 32 normal and
32 quick C handlers. This uses fixed task storage and works even when
the allocation arena is full. Clang ignores the result of destructor
registration, so exhaustion explicitly terminates the task with status
70. The guards provide no synchronization between threads. TLS, shared
libraries, `.fini_array`, exception unwinding and RTTI remain outside
this profile. Source code should avoid relying on the relative order of
unrelated translation units even though this linker preserves input order.

## Verification

Use an SDK with `--static-lifetimes`, GNU 13 or 14 headers, GNU ld with
`READONLY` support and an assembled OS checkout. Run `make cc-lifetimes`
to compare the guest with Linux across an archive, a C callback and C++
objects. Check numeric priorities, early exit during construction, guard
recursion, destructor overflow and fresh launches after both failures.
Run `./code/tests/cc-lifetimes.sh --link-only` with an installed large
binding for offline checks, including rejected inputs and preservation
of prior outputs. Run `make cc-data cc-exit cc-startup` for the preceding
entry contracts.
