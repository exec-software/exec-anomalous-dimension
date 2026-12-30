<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0044 · Run the HAG allocator regression on Anomalous

Accepted on 2026-12-29. Extends [program termination](0043-program-termination.md).

## Problem

The original standalone HAG regression has two useful paths. It reports a
successful suite with `puts` and exits from a nested check on failure.
Its alignment tests store and load `long double` values. The x86-64
vessel profile has no floating-point registers available for those
expressions.

## Decision

Extract the regression, allocator and header from HAG revision
`93c464c6` and check each digest. Compile the hosted reference first.
Apply [one test patch](../../code/tests/hag/standalone/alignment.patch)
in the private build directory. Use volatile 128-bit integer loads and
stores and check each pointer's alignment. Compile-time assertions require
the same object size and alignment as the original probes. Leave the
allocator implementation and header unchanged.

Run the normal build and a second build that redirects `malloc` to a
function returning null. The first failed slab allocation exercises
HAG's own diagnostic and `exit(EXIT_FAILURE)`. Map the source root to
`/hag` so the two builds report the same path and line.

## Tradeoffs

This exercises real allocation and error handling using a port of the
test. It does not qualify floating-point support, the HAG GPU drivers
or the archived runtime. An upstream change needs review of the pins,
the two probe blocks and the expected diagnostic.

## Verification

Set `HAG_ROOT` and `ANOMALOUS_ROOT` as described in the
[integration guide](../integrations.md#run-the-standalone-hag-allocator-regression).
Run `make cc-hag-standalone`. Boot once, launch the passing, failing and
passing programs in that order and compare all output bytes with the
hosted references. Require signed statuses 0, 1 and 0 and complete
task retirement after each launch.
