<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0032 · Build native vessels from ordinary CMake projects

Accepted on 2026-12-28. Extends [the C entry adapter](0022-c-entry-and-console.md)
and [Clang vessel builds](0025-clang-vessel-builds.md). Uses
[NIL-0232](https://github.com/exec-software/exec-nilf/blob/1985bc6b407e2c3a7f73a94b09b358027f438da0/docs/design/NIL-0232-freestanding-dependencies.md).

## Problem

A mixed application normally builds several translation units and
static libraries. Hand-written sequences of compile and link commands
make header changes easy to miss. CMake expects compiler dependency
files, can use the `.obj` suffix for generic targets, and ordinarily
tries to identify a compiler through an implicit hosted link. The kit
previously required an OS checkout for every final link, even when
only the application changed.

## Decision

Ship a [CMake toolchain](../../code/kit/anomalous.cmake) for the
freestanding x86-64 target. Query the actual target preprocessor for
Clang's version and check the freestanding macros. Use CMake's static
library checks for compiler and ABI detection. Generate executables
with `vessel-link` and the existing Ny startup. Select the no-argument
main adapter by default. For GNU headers, replace the two temporary
adaptation paths in system-inclusive dependency rules with the original
vendor paths. Preserve Make escaping and phony header rules.

Accept `.o`, `.obj` and `.a` inputs. Use a relocatable GNU link for
archives so only referenced members contribute C library imports.
The Ny startup and main adapter enter the final link after archive
selection. If no direct object defines the entry, pass its symbol to
the relocatable link as an undefined reference. This extracts an entry
stored in an archive without forcing in unrelated members. Prefer an
explicit object over an unused library alternative and reject ambiguous
C and C++ candidates. Retain every application section in selected members. The final link still
checks the original memory map, unsupported sections and unresolved
symbols. On this target freestanding Clang encodes C++ `main` with the
Itanium ABI. Compile the adapter as C++ when the requested encoded
signature is present and refuse an ambiguous C entry. The caller still
selects the correct prototype for plain C.

Allow `vessel-install` to copy exactly the entry assembly, linker script
and licence from the pinned Ny vessel. Check their contents before
installation, on the staged copy and on each installed link. An explicit
`ANOMALOUS_ROOT` continues to select a trusted checkout. The source
package excludes local installations. The review kit can carry the pinned
files alongside its SDK.

## Tradeoffs

The installed files support compilation and linking only. Disk creation
and executable approval still require a matching OS. This profile has no
dynamic linker, implicit host libraries or general linker flag forwarding.
CMake builds require a driver with dependency output. Configuration caches
describe a specific toolchain. Use a new build tree when replacing the SDK
or the OS binding. A failed dependency rewrite requires retrying the build.
The user must review and approve any changed ELF before execution.

## Verification

Run `make cc-cmake` with either the installed binding or the assembled OS.
The check builds a C library and C++ program with Ninja and Unix Makefiles,
compares the ELFs, verifies a no-op build and a selective header rebuild,
and checks failed compilation and a damaged binding. Exercise archived
C, C++ and native entries, direct-object precedence and ambiguity refusal. Add
`ANOMALOUS_TEST_GXX=1` for the GNU dependency paths.

Run `make cc-cmake-guest` with the [integration prerequisites](../integrations.md#build-an-application-with-cmake).
Compare the word counter to the host, including a word spanning two reads.
Exercise both C++ entry signatures and the unchanged NDK sample. With
`HAG_ROOT`, compare the entire HAG Info ELF against the direct build,
run it with a captured record and exercise the archived HAG allocator
through 320 cycles of a new application probe.
