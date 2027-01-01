<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0087 · Install the Ny binding from the current OS checkout

Accepted on 2027-01-01.

## Problem

The assembled OS now pins Ny vessel revision
`f8aad674c2c5302700dec29c5b915a2421f23286`. Direct links against that
checkout work. Creating an offline SDK failed because the entry assembly
and linker script both changed after the expanded layout was introduced.

## Decision

Accept the new assembly, linker script and license only as a complete
triple and install them in a separate versioned directory. Prefer that
directory on an offline link. Ignore the installed files in Git using the
exact versioned directory, as for previous bindings. Verify the selected files each time and
stop on any mismatch. Keep the older pins as fallbacks when newer
installations are absent. Exercise the expanded distribution and
floating-point checks for either expanded binding.

The new assembly factors out the rite header stores and offers a smaller
encoding behind an assembler option. Leave the encoding choice unchanged
in Dimension. The memory maps and return conventions remain the same.

## Tradeoffs

Updates still require review of all three hashes. A damaged newer install
blocks an offline link even with a valid older binding present. Users can
still select a trusted checkout explicitly. Building a loader disk always
requires the assembled OS.

## Verification

Run `make verify-package` against the assembled OS. Run `vessel-install`
twice and check that the second run leaves the files alone. Compare
a direct link with a link after unsetting `ANOMALOUS_ROOT`. Install
`12a7ab6` alongside the current binding and check that a mixed triple
fails verification instead of selecting the older directory. Confirm
that the older install still works on its own. In a clean checkout,
verify that installing the current profile leaves `git status --short`
empty and that `git check-ignore` identifies the exact versioned rule.
