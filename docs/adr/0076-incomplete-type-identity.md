<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0076 · Match pointer types across forward declarations

Accepted on 2026-12-31. Refines [runtime type identity](0072-cxx-rtti.md).

## Problem

A library may publish the type of a pointer while its class is still
incomplete. Clang emits a private descriptor for this pointer. In a second
file with a complete class definition it can use a coalesced descriptor
instead. Address comparison rejects two views of the same external type.
Comparing only spellings would merge distinct local classes. A separate
link issue affects `std::exception` itself, whose destructor and virtual
table must also be usable without RTTI.

## Decision

Keep direct descriptor identity as the fast path. For distinct pointer
or member-pointer descriptors, consult the
[Itanium pointer flags](https://itanium-cxx-abi.github.io/cxx-abi/abi.html#rtti)
from the pinned LLVM headers. Compare matching names only when at least
one descriptor records an incomplete class or pointee. Exclude Clang's
anonymous namespace and internal function-local types. The ordinary
complete-class path continues to distinguish local descriptors.

Order by the encoded type name, breaking ties between unequal descriptors
by address. Hash the encoded name so that both views agree. Static
constant evaluation still compares descriptor identities. Put the
non-throwing base exception implementation next to the termination hook.
Exception-enabled builds retain LLVM's definitions.

## Tradeoffs

This code depends on the target Clang ABI. It is intended for the static
console profile. Distinct local classes may legitimately share a hash.
Ordering and numeric hashes can change between builds. Neither is a
persistent type identifier. The extra name comparison is restricted to
the runtime path, and the library remains selected by referenced symbols.

## Verification

Run `ANOMALOUS_TEST_GXX=1 make cc-rtti`. The archived source sees an
incomplete record, while the caller completes it. Check pointer and
member-pointer equality, hash and ordering in both directions. Another
handle stays incomplete in both files. Same-spelling anonymous types and
their pointers remain different. The CMake off/on/off check links
`std::exception::what()` with RTTI off and recovers the original executable.
