<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0043 · Return C and C++ exit status through Ny

Accepted on 2026-12-29. Extends [the C entry](0022-c-entry-and-console.md)
and [standard streams](0035-standard-streams.md).

## Problem

Legacy C programs such as HAG's standalone allocator regression call
`exit(EXIT_FAILURE)` from nested checks. Returning an error from the
current function would resume the application. Issuing a task exit
directly would bypass the Ny context that owns the shared allocation
arena. Linux process calls are unavailable inside the vessel.

## Decision

For applications that import the kit's exit functions or register
handlers, wrap the Ny call to `anomalous_main` at the final link. Keep
the wrapper live during library section selection. All three entry
signatures use the same boundary. Unrelated programs retain their
original entry and state budget.

The wrapper keeps a private Clang jump buffer. An explicit exit restores
that live frame and returns to Ny, which ends its context and yields the
status to the OS binding. Store the signed 32-bit result separately
because the compiler builtin accepts only one jump value. Each wrapper
call starts with empty handler lists.

- Returning from the application or calling `exit` drains the normal list.
- `quick_exit` drains the separate quick list. Each list accepts 32
  registrations, including duplicates. Pop before calling a handler so
  it can register another handler to run next.
- `_Exit` skips both lists, including any remaining callbacks if a handler
  invokes it. Explicit termination skips C++ automatic destructors.
- `abort` uses the existing NIL failure hook. The console profile reports
  `C vessel aborted` and status 70. It has no POSIX signal service.

## Tradeoffs

The jump buffer is internal to Clang's x86-64 target. No public jump
buffer ABI or general unwinding facility is added. Fixed registration
storage uses task state but still works when the arena is exhausted.
Registration fails with a nonzero result when the list is full.
Streams are unbuffered. The loader retires each task's private input
and stream state. The existing limits on console writes still apply.
Global C++ constructors, thread-local objects and static destruction
through a hosted C++ ABI remain unsupported.

## Verification

`make cc-exit` checks header compatibility, both registration limits,
signed status, entry reuse and System V callee-saved registers on Linux.
Set `ANOMALOUS_TEST_GXX=1` to include the GNU header profile.
With an assembled OS checkout in `ANOMALOUS_ROOT`, run
`make cc-exit-guest`. Compare C and C++ output with the hosted build,
inspect full exit codes in the transcript and require successful cleanup
and a fresh launch after abnormal termination.
