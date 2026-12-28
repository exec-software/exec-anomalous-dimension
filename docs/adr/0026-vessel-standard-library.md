<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0026 · Supply a bounded C and C++ library for vessels

Accepted on 2026-12-28 for the x86-64 development profile. Extends
[ADR 0025](0025-clang-vessel-builds.md) and uses NIL-0212.
[ADR 0021](0021-vessel-storage-reuse.md) supersedes the original
allocation lifetime and adds resizing.

## Problem

The initial profile provided six C byte and string operations. A program
could neither take ownership of a borrowed message using ordinary C++
allocation nor use common fixed-size containers under the vessel's register
rules. The linker allows 8 KiB of code and read-only data. The OS gives Ny
a single 4 KiB allocation region, with no independent C heap or file system.

## Decision

Use the installed NIL runtime for allocation, copies, text length and
comparison. Keep the C ABI adapters, C++ allocation operators and headers
in Dimension. The [C23 bit utilities](../../code/kit/freestanding/stdbit.h)
are inline and require no runtime imports. String functions use unsigned
byte ordering, and explicit clearing uses volatile stores.

The [allocator](../../code/kit/freestanding/alloc.c) checks size overflow
and over-alignment before reserving storage. Allocation failure returns
null to C and nonthrowing C++ callers. Ordinary C++ allocation enters
the NIL failure hook because this target has no exceptions. Destructors
still run on delete. Only the end of the Ny context resets the region.
Freeing a block cannot rewind past allocations owned by Ny. There is
no general recycling allocator, realloc or new-handler support.

The optional GNU profile adapts private copies of two user-supplied
headers for the tested libstdc++ 13 and 14 layouts. The [filter](../../code/kit/libstdcxx/headers.sh)
deletes the unsupported long-double conversion overload in the C++ sense
and leaves its numeric limits specialization incomplete. Unexpected
declarations in those versions stop the build. The installed headers
remain unchanged. The kit ships the filter and no GNU headers. GNU
containers and algorithms still come from the user's selected library.
Clang continues to enforce the original general-registers-only profile.

The [library builder](../../code/kit/vessel-library.sh) compiles with
function sections and finds the application's unresolved library names.
A relocatable link keeps their transitive dependencies, then archives the
result for the final static link. Only library objects enter this collection
step. When selection also brings in a definition supplied by the program,
weaken just that library symbol so a strong application definition wins.
Every application object still reaches the OS linker script intact.

## Tradeoffs

The limited region suits short-lived work. Prefer automatic storage,
placement construction and fixed-size arrays for repeated operations.
The GNU profile depends on recognized header layouts and can require a
new adaptation for a future release. No part of the profile supplies
exceptions, a hosted runtime, floating-point register state or guest
admission. The extra partial link costs build time in exchange for a
small image and intact checks on user code.

## Verification

Use a NIL SDK with function-section support and the OS prerequisites
listed in [the contributor guide](../../contributing.md).

```sh
make cc
make cc-gnu
make cc-vessel
```

The Linux test entry links without libc and exercises the C23 bit functions,
C and C++ byte operations, allocation, alignment, destruction, exhaustion
and context reset. A separate process checks the exact ordinary-new failure
diagnostic. With an OS checkout, the tests reject missing imports even in
unused application functions, reject initialized writable data and preserve
the previous ELF. The GNU test compiles and runs the
[integer sample](../../code/examples/samples.cpp).

The QEMU fixture calls C to measure borrowed text, then C++ to allocate,
copy, compare, explicitly clear and delete a snapshot. The test checks the
linked functions and the kernel transcript. On OS revision `21f7364c` the
image used 7,356 bytes, leaving 836 bytes of the RX budget. The six runs
completed 26 calls, including six denials and a revocation. The independent
example ELF remains a link test.
