<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0033 · Resolve static library names in explicit target directories

Accepted on 2026-12-28. Extends [CMake vessel builds](0032-cmake-vessel-builds.md).

## Problem

Legacy builds link named dependencies with `-L` and `-l`. CMake also
emits these options for a project that supplies a link directory and
library name. Dimension treated each option as a filename. Relying on
host defaults could select a different library built for Linux.

## Decision

Resolve each `-lNAME` to the first `libNAME.a` in the explicit `-L`
directories. Every directory applies to the whole link, in command-line
order. Keep each resolved archive in its original position. Accept joined
and separate arguments. Require an archive readable by GNU ar. Pass
absolute paths to the existing grouped link and preserve entry selection,
import checks and the final memory map.

## Tradeoffs

The caller supplies trusted target archives and all search directories.
There is no implicit lookup in the current directory, system directories
or `LIBRARY_PATH`. Shared objects, linker scripts and `-l:filename` are
outside this interface. With a name alone, a build system may need an
explicit dependency to relink after a library change.

## Verification

Run `make cc-library-search`. Compare a CMake link using a directory
with spaces to the direct archive link. Reverse two directories and
check the selected symbol. Verify missing libraries, invalid arguments,
a shared object and an archive-shaped linker script all fail without
replacing the previous executable.
