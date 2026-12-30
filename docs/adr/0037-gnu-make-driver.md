<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0037 · Support GNU Make compiler and linker recipes

Accepted on 2026-12-28. Extends [named archives](0033-explicit-archive-search.md)
and [host debug companions](0034-host-debug-companions.md).

## Problem

GNU Make commonly reuses one compiler command for compilation and final
links. A project may expect implicit object and dependency filenames,
an extensionless executable and a mix of C, C++ and static libraries.
The direct freestanding compiler deliberately requires explicit phases
and named outputs.

## Decision

Make this behavior opt-in with `dimension cc --make` and
`dimension c++ --make`. For one source in a compilation phase, derive
a missing object or assembly filename from its basename. Derive the
dependency file from the output path if `-MD` or `-MMD` requests it.
Send these explicit names to NIL for its usual validation and staging.

For links, require an explicit output with no extension or an `.elf`
suffix. Compile any C and C++ sources to numbered temporary objects
using the filename extension and retain the original input order.
For an object-only link, validate any repeated compiler options against
a trivial translation unit using the same freestanding driver. Keep
the entry adapter, archive resolution, debug separation and memory map
in `vessel-link`. Reject symbolic links as program destinations.

## Tradeoffs

The adapter covers common Make recipes. It cannot infer the signature
of a C main function. Choose `--main NAME` for two parameters or
`--native` for `anomalous_main`. The default is a no-argument main.
Generate dependency rules in a separate compilation phase so that no
rule can refer to a temporary link input. Response files, arbitrary
linker flags and implicit host libraries remain unsupported.

## Verification

Run `make cc-make` with the debug-capable NIL driver. Exercise GNU Make's
built-in rules, a selective header edit, direct mixed-source compilation,
archive search, entry choices and source lookup. Verify that invalid
flags, duplicate outputs and unsafe destinations preserve prior files.
Compare the [counter](../../code/examples/count/Makefile) built via Make
and CMake and launch the resulting program on the snapshot-enabled OS.
