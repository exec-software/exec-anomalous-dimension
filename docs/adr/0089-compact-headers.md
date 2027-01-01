<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0089 · Share Ny request header stores when code space is tight

Accepted on 2027-01-01. Uses the [current offline binding](0087-offline-binding.md).

## Problem

The compact layout allows 8,192 bytes of code and constants. With
Clang 21 the HAG Info snapshot reader reaches that boundary exactly.
A small change to a library routine or to instruction selection can
make an otherwise valid application too large.

## Decision

Expose the binding's existing `anomalous_ny_compact_headers=1` assembler
setting through a final link option, `--compact-headers`. Pass it only
when assembling the Ny entry object. Verify a nonempty
`.text.ny_vessel_header` in that object. GNU as accepts a definition even
when an older binding ignores it, so checking the symbol alone would
advertise a saving the application never received.

Allow any of the existing memory layouts. Leave the default encoding
unchanged. Each of the eight request gates still submits the request
from its own checked return site. Only the header stores are shared.

## Tradeoffs

Each request adds a call and return and uses one more return address
on the stack. The gain depends on alignment. A compact HAG Info build
with Clang 21 recovers 240 bytes without changing its C source or memory
layout. Other applications should compare the executable load segments
and rerun their stack and runtime checks before adopting the option.

## Verification

Run `make cc-compact-headers` with a current loader and `HAG_ROOT`.
Compare the inline and shared forms on each layout and check that
HAG Info prints the same report as Linux with spare compact code space.
Run `code/tests/cc-compact-headers.sh --link-only` with an installed
binding. An older binding must refuse the option and preserve an
existing output. Confirm the original `make cc-input` still works.
