<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0041 · Use GNU vectors in the vessel arena

Accepted on 2026-12-28. Extends [GNU header selection](0026-vessel-standard-library.md),
[larger programs](0038-large-console-layout.md) and
[checked access](0039-gnu-string-view.md).

## Problem

Existing C++ programs use a resizable contiguous array and owned
objects. GNU 13 and 14 classify the public vector header and the
`make_unique` factories as hosted facilities. The target already has
the allocation and construction operations needed by those templates.

## Decision

In the optional GNU include path, select the installed vector, packed
Boolean vector and allocator templates directly for C++11 and later.
Provide the missing allocator declarations and route three GNU failure
functions through the same termination hook as failed bounds checks.
Use standard removal algorithms and member erasure for the C++20 free
functions. Pass the predicate by reference so it need not be copyable.

In a temporary copy of the GNU smart pointer header, enable just the
factory block that uses ordinary new and delete. Check the vendor guard
and keep all original notices. Rewrite system-inclusive dependencies
to refer to the installed header, including phony rules. Leave the
GNU hosted flag off and keep the installed headers unchanged.

## Tradeoffs

This profile depends on GNU implementation headers. It does not supply
polymorphic memory resources, GNU debug iterators, shared ownership or
a hosted exception runtime. Feature macros can differ between GNU
releases. Use the installed library's supported language modes and
test the operations the program needs.

Growth can require both old and new buffers at once. Reserve a known
size when that matters. Ordinary allocation failure, an impossible
length or checked access past the end terminates the current task with
status 70. Successful destruction releases storage to the C and C++
allocator. A failed task relies on the loader to retire its region.

## Verification

Run `make cc-vector` with the large-layout OS checkout and GNU 13 or 14.
The test syntax-checks a reader in C++11 and C++14 and a lifetime test
in C++17, C++20 and C++26. It builds and executes the C++23 programs.
The first boot runs 25 growth, copy, alignment and destruction cycles
and compares six percentile reports with Python and hosted C++. The
second checks three termination paths, malformed and oversized records,
then repeats the lifetime test. Use `./code/tests/cc-vector.sh --link-only`
to check the header dependencies and links without booting the OS.
