<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0073 · Unwind C++ exceptions through C and C++ frames

Accepted on 2026-12-31. Extends [runtime types](0072-cxx-rtti.md),
[static lifetimes](0063-cxx-lifetimes.md) and [initialized state](0045-initialized-state.md).

## Problem

A library can throw across a C callback. A port must select the right catch
clause, adjust a base pointer, destroy live local objects in order and resume
with the same exception after a rethrow. A nonlocal jump would skip that
work. A hosted unwinder would need an OS loader or a C library that the
console does not provide. The existing linker discards unwind metadata.

## Decision

Use [NIL's freestanding exception options](https://github.com/exec-software/exec-nilf/pull/153)
and the [Itanium exception ABI](https://itanium-cxx-abi.github.io/cxx-abi/abi-eh.html).
Compile C++ with `--exceptions --x87-sse2` and C frames that can be crossed
with `--unwind-tables --x87-sse2`. Select `--expanded` at link time.
The C++ switch enables RTTI and synchronous DWARF tables. It marks the object
with a local absolute symbol. Only selected archive members count. C unwind
tables by themselves do not select the C++ runtime. Give the kit's own
`qsort` and `bsearch` C frames unwind tables too, since both invoke user
comparators.

Use the [LLVM 21.1.8 sources and licences](../../notice.md#third-party-work)
for exception allocation, handler selection, type matching, unwinding and
register restoration. Build libunwind for the native x86-64 register set in
bare-metal single-thread mode. Only the two preprocessed assembly files use
Clang's integrated assembler directly. NIL compiles all C and C++ units.
The private include directory supplies LP64 format macros, a reference-count
operation and the empty thread header required by single-thread libc++abi.

The linker keeps the language-specific tables and frame records in the
existing read-only constants. It defines the frame bounds for libunwind and
uses no optional lookup index. Constructor arrays still come first and the
initializer template stays last. Include the selected unwinder's initialized
cache pointers when choosing the two-pass data link. This preserves the two
LOADs, original image and state limits, and guest section allowlist.

Use the task arena for exception storage. Keep two 512-byte, 16-byte-aligned
emergency buffers in task state, including room for the ABI header. This
allows nested allocation failures even if the application owns the whole
arena. An oversized exception with insufficient space or exhausted reserve
ends the task. The unwinder itself uses no heap. Its cache and the caught
exception stack belong to one task. A new task starts with fresh state.

## Tradeoffs

The profile consumes more code and stack space and requires an expanded
x87/SSE2 loader. It assumes one thread, a static executable and matching
unwind metadata throughout each propagation path. A C frame without that
metadata can terminate propagation. The compiler cannot infer all callback
paths from separately compiled archives. Keep handlers inside the guest
application. Do not unwind across Ny entry, assembly or kernel boundaries.

This does not implement asynchronous cancellation, foreign exceptions,
dynamic libraries or all hosted standard-library error paths. An uncaught
exception or a `noexcept` violation invokes the termination handler. If the
handler returns, throws or recurses, fail the task with status 70.
The existing RTTI-only profile retains its immediate failure diagnostics.

## Verification

With the expanded floating-point loader, run `make cc-exceptions`.
The mixed Make and CMake builds must agree on the ELF and recover the
original output when disabled. Negative links cover malformed markers,
reserved frame boundaries and unsupported layouts. Each preserves the
previous executable. Check the pinned files against the bundled manifest.

Compare a C++ caller and a C/C++ archive with the Linux program. Cover
destructor order and uncaught counts, a nonzero base adjustment, rethrow,
failed casts, failed static initialization followed by a retry and repeated
large exceptions. Exhaust the target arena and catch two nested allocation
failures twice. Linux exercises the same handlers with explicit throws.
Run the program again after each of two terminating inputs. Expect the five
task exit codes `0, 70, 0, 70, 0`. Use `make verify-package` to repeat the
build checks from an extracted source distribution.
