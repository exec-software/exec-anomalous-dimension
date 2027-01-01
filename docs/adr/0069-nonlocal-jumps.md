<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0069 · Resume an active C caller after a nonlocal jump

Accepted on 2026-12-30. Extends [program termination](0043-program-termination.md)
and [the HAG allocator comparison](0044-hag-standalone-allocator.md).

## Problem

HAG's archived allocator tests use a small Unity harness. When an
assertion fails, the harness returns to a saved test runner and starts
the next case. Terminating the task would skip the rest of the suite.
The private Clang jump used by the task exit wrapper only accepts a
fixed return value and keeps its state in a single entry frame.

## Decision

Provide the C `<setjmp.h>` interface and a `<csetjmp>` wrapper for both
C++ profiles. The `setjmp` macro calls a function declared
`returns_twice`. Each caller owns its 64-byte `jmp_buf`. Save RBX, RBP,
R12 through R15, the post-return stack pointer and the address following
the call. The first return yields zero. `longjmp` restores the saved
registers and resumes that call with the supplied signed integer,
substituting one for zero. Leave the floating-point environment as it
was at the time of the jump.

Keep the assembly in two selectable sections of the freestanding
library. The existing private termination wrapper still returns through
Ny and performs its own cleanup. No console grant or OS change is needed.

## Tradeoffs

The layout is specific to the System V x86-64 calling convention. The
caller must still be active in the same task. The saved environment
cannot be used across launches. A modified, nonvolatile local variable
in the saving function may have an indeterminate value after a jump.
Use volatile storage for local state that must survive. C++ callers
must never jump past a nontrivial automatic destructor. No signal mask
is saved. There is no exception unwinder or signal API.

## Verification

Run `make cc-setjmp`. Compare Linux libc, freestanding functions hosted
on Linux and six large-layout launches. Check nested C and C++ frames
at three optimization levels, repeated returns to a single buffer,
zero, negative and extreme signed values. An assembly probe disturbs
the stack and every callee-saved integer register before the jump.

Run `make cc-hag-slab` with the pinned HAG checkout. Exercise the three
original tests in `test_memory_slab.c` with the original allocator and
bundled Unity stub. A separate build refuses the arena allocation. Its
first assertion must fail and both following tests must still pass.
The stub returns success unconditionally, so compare every line against
known outcomes and the Linux reference, then launch the ordinary build
again. This covers the allocator subset of the archived HAG suite.
