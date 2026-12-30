<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0045 · Restore initialized writable state before Ny enters the application

Accepted on 2026-12-29. Extends [the console layouts](0038-large-console-layout.md).

## Problem

The console admits an executable image and a zero-filled writable mapping.
Even a writable integer initialized to 17 used to fail the link. C libraries
also use writable arrays of names, object addresses and callbacks. Copying
raw object bytes loses their relocations.

## Decision

Inspect only objects selected for the application. Keep the original link
when they contain no nonempty data sections. Otherwise derive two temporary
scripts from the Ny binding. The first link places writable data immediately
after BSS at its runtime addresses. GNU ld resolves references there. Include
leading alignment padding and account for the future copy in the image end.

The final link reserves the same span in BSS and appends the resolved
bytes to the read-only image. Check that the two extents match and every
defined symbol keeps its address. Preserve the binding's entry, limits,
mode cell, arena, forbidden sections and admission format. Reject application
definitions of the startup symbols. After the binding initializes the heap,
a short wrapper copies the bytes and tail-jumps to the original Ny entry.

## Tradeoffs

Programs with initializers pay for another link, two copies of the data
and a copy at startup. A binding script change may need a reviewed adapter.
The loader and its approved two-segment format stay unchanged. Writable
data cannot substitute for RELRO, TLS or a dynamic constructor runtime.
The [HAG consumer](../../code/tests/hag/registry/main.cpp) stores just the
callback pointers in its initializer. The sparse operation tables stay
in BSS so the program still fits the compact profile.

## Verification

Run `make cc-data-guest cc-large cc-hag-registry` with the OS and HAG
checkouts. Check compact and large launches against Linux, including an
archive, pointers across C and C++ translation units, a page-crossing array,
alignment, handlers and fresh state after failure. Check section flags and
reject unsupported inputs without replacing the ELF or debug companion.
For offline checks, use `make cc-data` and `./code/tests/cc-data-guest.sh --link-only`
with the installed large-capable binding.
