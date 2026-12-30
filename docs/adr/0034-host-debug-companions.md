<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0034 · Keep native source locations on the host

Accepted on 2026-12-28. Extends [CMake vessel builds](0032-cmake-vessel-builds.md)
and uses [NIL-0233](https://github.com/exec-software/exec-nilf/blob/dc334f5eb192659fe1f47acced65f37f34d2f71d/docs/design/NIL-0233-freestanding-debug-info.md).

## Problem

Debug builds need source locations for the final addresses of C and C++
functions, including those selected from libraries. The Ny vessel rejects
orphan sections. The OS inspects an exact eight-section ELF and approves
the entire file, so shipping DWARF sections inside it would break admission.

## Decision

Supplement the pinned linker script with an explicit list of nonallocated
DWARF sections at address zero, outside both load segments. Resolve
relocations in the final link before removing debug sections with GNU
objcopy. For a debug build retain the complete link as `PROGRAM.elf.debug`
and publish the eight-section guest as `PROGRAM.elf` last. Keep ordinary
links on their single-file path.

Use `vessel-addr2line` for host-side inspection. Recreate the stripped
guest from a copy of the companion, compare every byte, then use that
same copy to resolve hexadecimal addresses with GNU addr2line. Keep
the boot, catalog, task rights and runtime ABI untouched.

## Tradeoffs

Keep companions local. They may contain absolute paths, type names and
other private source information. Rebuilding without debug options may
leave an old companion. The comparison checks agreement with executable
bytes, not provenance of the source lines. Treat both files as trusted
build outputs. Publication uses two renames. An interrupted final rename
can leave an unmatched companion. Rebuild before debugging in that case.
Optimization can fold instructions or remove variables.

## Verification

Run `make cc-debug`. Resolve both the C++ entry and an archived C
function from Debug and RelWithDebInfo builds. Check the ELF layout,
absence of DWARF in the guest, rejection of allocated debug sections,
failed-link preservation and rejection of missing or mismatched files.
Use the [CMake launch procedure](../integrations.md#build-an-application-with-cmake)
with both configurations and compare the word counts.
