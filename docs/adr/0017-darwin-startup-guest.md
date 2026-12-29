<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0017 · Check Darwin library startup with the existing C consumer

Accepted for the single-threaded x86-64 guest on 2026-12-28.
Extends [ADR 0016](0016-darwin-dynamic-guest.md).

## Context

The one-library test binds all three imports to a library with no
dependencies. That setup cannot tell whether the guest can distinguish
two providers, bind one library to the other, rebase a pointer or run
initializers in dependency order.

## Decision

Add a [separate startup record](../../code/interop/darwin/startup-reach.nildata).
Use the identical Clang 18.1.3 object, [C11 source](../../code/tests/darwin.c)
and [header](../../code/interop/darwin/open.h) in all three tests. Keep
the macOS 12.0 minimum for the dynamic links. The startup executable
requests `_write` and `__exit` from `libanomalous_darwin.dylib` and
`___error` from `libanomalous_reply.dylib`. The first library imports
the Ny write result function from the second.

The [Darwin runtime](https://github.com/exec-software/exec-anomalous-grimoire-darwin/tree/17b1ca2b2697e29cc5328f60f4f80d067b200226)
provides a user-mode entry stub and an initializer in each library.
The [Mach-O adapter](https://github.com/exec-software/exec-anomalous-crates-macho-adapter/blob/c6b96264252712ad0f3e2fe0c67ead9b1ce7921f/src/darwin_link/startup.rs)
resolves the four imports and the rebased pointer used by the reply
initializer. The other initializer requires the reply marker and records
completion before C entry.
[Anomalous ADR 0277](https://github.com/exec-software/exec-anomalous/blob/f527d9c4549b5ce37d4c497550dabb9726a31f28/docs/adr/0277-initialize-darwin-library-dependencies.md)
describes how the guest checks that sequence.

Have the kit independently compile the consumer, compare the linked input
object and check SHA-256 pins for the executable and both libraries. Use
LLVM to check public definitions, unresolved names, providers, initializer
offset sections and the rebase. Leave guest execution and transcript
verification with Anomalous.

## Alternatives and consequences

A combined list of exported symbols could pass with an import bound to
the wrong provider. Checking the chained binds preserves that distinction.
The extra record also keeps the earlier one-library proof reproducible.
Changing the linker, either library or the entry stub can require new
digests and another guest run.

This test covers the fixed three-image graph and two initializers. It
adds no C declarations or native rites. It does not establish support for
general library discovery, arbitrary constructors or concurrent callers.

## Verification

Follow the [guest guide](../../code/interop/darwin/readme.md#boot-the-c-consumer).
Run `make kit`, `make darwin` and all three guest targets. At 96 and
320 MiB require the `c11-startup` caller, binding and initialization
records, the failed write with errno 9, the ten-byte retry with errno
still 9 and a terminal zero exit. Replay the startup logs with the
one-library verifier and the one-library logs with the startup verifier.
Each must reject the other profile. A changed input object, executable
or library must fail the kit checks. Run `make verify-package` to
rebuild twice and test the extracted kit after both offline setups.
