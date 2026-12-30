<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0056 · Run a Darwin C program that returns from main

Accepted for the single-threaded x86-64 guest on 2026-12-29.
Extends [ADR 0055](0055-darwin-discovery-guest.md).

## Context

Both earlier external programs define `darwin_consumer`, deliberately
issue an invalid write, retry the same ten bytes and call `_exit`.
A runtime that requires those actions cannot start a C program whose
only operating system call is a successful write and whose entry
function returns to its caller.

## Decision

Ship a [C11 main program](../../code/tests/darwin_main.c) with a
[separate reach record](../../code/interop/darwin/main-reach.nildata).
Compile the object independently using the existing freestanding flags
and [header](../../code/interop/darwin/open.h). Require a single public
definition, `_main`, and a single import, `_write`. The program returns
zero only when the write reports all 15 bytes of `Hello, Darwin!\n`.

The runtime's `link-main` target adds the entry code and the `__exit`
import. After the two library initializers finish, the entry calls
`main` and passes the integer result to `_exit`. The executable names
only the bindings library. The guest must still discover and initialize
its reply dependency. Both libraries retain their previous digests.

## Alternatives and consequences

Calling `_exit` directly in C would hide the return path. A deliberate
failure before writing would also hide whether a first successful
write preserves a clear errno cell. Keep those checks in the previous
clients. This program's public reach covers only `write`. The OS
observes errno, and the runtime owns termination. The kit covers
one constant buffer, one thread and a zero return. Argument vectors,
environment setup, buffered I/O and general application startup are
outside this example.

## Verification

Follow the [main program guide](../../code/interop/darwin/readme.md#return-from-main).
Run `make darwin-main` and `make darwin-main-guest`. Check the object
and linked image imports, both sets of file digests, and the two
placements at 96 and 320 MiB. Require exactly one successful write,
two distinct saved return addresses in the entry code, an unchanged
zero errno, exit status zero and restored resources. The previous
client and startup verifier must each reject the new transcript.
Run `make check` and `make verify-package` to check the reach metadata
and the extracted source kit.
