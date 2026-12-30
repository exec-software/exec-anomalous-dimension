<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0053 · Verify a Darwin C consumer with one dynamic dependency

Accepted for the single-threaded x86-64 guest on 2026-12-28.
Extends [ADR 0052](0052-darwin-c-guest.md).

## Context

The [static consumer](../../code/interop/darwin/reach.nildata) calls
three C functions. Its library references are resolved during the build.
Running that image cannot establish whether the guest loader can resolve
the same imports from an independently supplied Mach-O library.

## Decision

Keep [the C11 source](../../code/tests/darwin.c), [the header](../../code/interop/darwin/open.h)
and the compiler target unchanged. Use the identical Clang 18.1.3 object
in two links. The dynamic link sets the minimum platform version to 12.0
and retains three imports in the executable. The [Darwin library](https://github.com/exec-software/exec-anomalous-grimoire-darwin/tree/5a062b502aa3633b2e9c6766bca8ebba06235e3a) identifies
itself as `@rpath/libanomalous_darwin.dylib`. The Anomalous
[Mach-O adapter](https://github.com/exec-software/exec-anomalous-crates-macho-adapter/blob/edf6bba0323b19439ed21fed1318ea2f8e41b3fb/src/darwin_link.rs)
matches the client's chained imports to the library's exported symbols.
The guest binds all three pointers before entering the C program.
[Anomalous ADR 0276](https://github.com/exec-software/exec-anomalous/blob/1e546519bcffa8c8f54bbce2e478f6a22ed283d1/docs/adr/0276-bind-the-darwin-c-client-to-a-dylib.md)
describes the read-only pointer table and the executable intervals.

Publish a [separate reach record](../../code/interop/darwin/dynamic-reach.nildata)
for this pair. Require identical source, header and object digests across
the two records and distinct digests for the static executable, dynamic
executable and library. `make darwin-dynamic-guest` independently compiles
the kit source and compares its imports with the executable's undefined
symbols and the library's public definitions. The library must have no
undefined symbols. The OS builds the disk and judges each boot and replay.

## Alternatives and consequences

Sharing a single reach claim would let a static run stand in for a
binding test. Separate records preserve the existing static contract
and let a change to either link be reviewed independently. Checking
the compiler output in the kit catches a change to the C ABI before
boot. Checking the executable and library after boot keeps this proof
tied to one reviewed pair. A different linker or SDK may require a new
review even when the declarations stay unchanged.

The install name identifies the permitted library. This test makes no
claim about search paths, arbitrary dylibs, lazy binding or a general
dynamic loader. The caller has a single errno cell and gains no native
rites. [ADR 0051](0051-darwin-c-interop.md) still governs the separation
between C interop and the native catalog.

## Verification

Follow the [guest guide](../../code/interop/darwin/readme.md#boot-the-c-consumer).
Run `make kit`, `make darwin`, `make darwin-guest` and
`make darwin-dynamic-guest`. The dynamic transcript at both 96 and
320 MiB must include the binding record and identify the caller as
`c11-dynamic`. Require the refused write to return −1 and set errno
to 9, the retry to return 10 and preserve errno, and the process to
exit with status zero. The two profiles must reject each other's
transcripts. Changes to either image or to the linked input object
must fail verification. Finally run `make verify-package` to check the
distributed sources and both offline setups.
