<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0072 · Resolve C++ runtime types across translation units

Accepted on 2026-12-31. Extends [the Clang driver](0025-clang-vessel-builds.md)
and [C++ lifetimes](0063-cxx-lifetimes.md).

## Problem

A port can use virtual calls and still need to identify a derived object or
reach a sibling base through an interface. Clang emits descriptors, virtual
tables and calls to a target C++ ABI library for these operations. Comparing
class names cannot distinguish local classes in separate translation units.
Walking a single base chain misses ambiguity, access rules and virtual bases.

## Decision

Enable [NIL's C++ RTTI profile](https://github.com/exec-software/exec-nilf/pull/152)
with `--rtti`. Compile every polymorphic definition with the same setting.
A local absolute marker survives archive selection. Only a selected marker
requests the ABI library. Validate its value and binding, then check that each
complete-object virtual table in the linked constants refers to a matching
type descriptor. A second translation unit can supply a descriptor even when
the chosen weak table contains a null pointer. Check before publishing the ELF.

Use the [Itanium C++ ABI](https://itanium-cxx-abi.github.io/cxx-abi/abi.html#rtti)
and build the unmodified type support from
[LLVM libc++abi 21.1.8](https://github.com/llvm/llvm-project/tree/llvmorg-21.1.8/libcxxabi).
The [manifest](../../code/kit/llvm/SHA256SUMS) covers the six source and
header files and [licence](../../licenses/Apache-2.0-WITH-LLVM-exception.txt).
Map the source prefix in LLVM diagnostics so that moving the SDK leaves
the executable unchanged. Collect only referenced library sections.
Both header profiles use the same two-word type information layout.

## Tradeoffs

A static link merges global descriptors and keeps local ones distinct.
Identity, ordering and hashing use descriptor addresses within that image.
Do not serialize them or assume they work across shared libraries.
The check assumes ordinary Clang symbols and complete tables. It cannot
certify arbitrary assembly or stripped foreign objects.

Failed pointer casts return null. Without exception handling, a failed
reference cast or a null polymorphic dereference in `typeid` takes the
task failure path with status 70. This profile supports neither catching
these errors nor stack unwinding. Programs that leave RTTI off retain the
existing compiler flags and avoid the cost of the cast machinery.

## Verification

Run `ANOMALOUS_TEST_GXX=1 make cc-rtti` with an expanded console loader,
CMake, Ninja and GNU 13 or 14 headers. Compare Clang and GCC on Linux with
the guest for repeated bases, shared virtual bases, private paths, cross
casts and type identity through an archive. GCC also checks that identically
named local classes are distinct. Expect five launches ending in
`0, 70, 0, 70, 0`. Each failure is followed by a successful fresh task.

The same script with `--link-only` checks input hashes, unused archive
members, invalid markers, mixed virtual tables, preservation of an earlier
ELF on failure, and the Make and CMake C++ options. Switching CMake from off
to on and back must reproduce the original mixed C/C++ executable.
