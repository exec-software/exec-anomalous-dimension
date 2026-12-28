<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0020 · Select the catalogue functions in the Lambda bridge

Accepted for the hosted preview on 2026-12-28.

## Context

The bridge builds a searchable catalogue and later places entries in
a lattice. Both namespaces export `add_atom` and `atom_named`. With
[NIL-0035](https://github.com/exec-software/exec-nilf/blob/76668871ca2a4da85434397f6640cb777ea52cdb/docs/design/NIL-0035-disambiguating-imported-names.md)
the compiler requires an explicit choice when these imports overlap.

## Decision

Select the two functions from `lambda.host.catalogue`. The bridge
uses both for the Reactor catalogue. Placement still goes through
lattice operations. Keep the public package and layout types unchanged.

## Alternatives and consequences

Qualifying all three calls would also work. A named import makes the
choice once. A future call that needs the lattice version must name
that module explicitly.

## Verification

Set `LAMBDA_ROOT` to the Lambda source checkout and run `make lambda`
with the kit SDK. Use `DIMENSION_LAMBDA_NATIVE=1 make consumers` with
a native-capable SDK and the Antimatter checkout. Run
`make check-dimension` from Lambda with `DIMENSION_ROOT` set to this
checkout. Removing the named import reproduces the ambiguous calls
with modular NIL at `7666887`.
