<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0035 · Bind the C standard streams to a single launch

Accepted on 2026-12-28. Extends [launch input](0029-launch-input.md)
and [descriptor output](0031-descriptor-output.md).

## Problem

Existing filters expect to read from standard input and issue diagnostics
on standard error. They should work without learning a guest filename
or acquiring rights to the host terminal or filesystem. A second copy
of each formatted record would also cost stack and code space. The
first implementation exceeded the HAG Info image limit by 26 bytes.

## Decision

Use task-local, zero-initialized stream objects with accessors for
`stdin`, `stdout` and `stderr`. Initialize the input from the immutable
snapshot on first use. Its cursor is shared with `read(0, ...)` and is
separate from the four `fopen` slots. Absent input behaves like EOF.
An explicit `fopen("input", "rb")` still distinguishes absence from an
empty file.

Give output streams separate error and closed flags. Send both through
the same console grant. A nonempty write must be one complete NUL-free
UTF-8 record of at most 511 bytes. Submit terminated strings directly
after validation. For counted output make one terminated copy. A short
reply fails without a retry. A successful `fwrite` returns the number
of elements, a failed record returns zero. Check multiplication before
reading any caller bytes. An unrepresentable element product or formatted
length sets `EOVERFLOW`. Invalid formats set `EINVAL`.
Closing a standard stream also closes its
descriptor for the remainder of that task.

## Tradeoffs

The launcher combines guest output and diagnostics in call order.
Redirection to separate terminal channels, interactive input, buffering,
general file descriptors and binary output remain unsupported. A task
can write at most fifteen records across both streams. An input error
and EOF are independent. A successful seek clears EOF and `rewind`
clears both flags. Output seeks fail with `ESPIPE`.

## Verification

Run `make cc-file cc-streams cc-gnu` to exercise static C and C++ objects,
the three standard descriptors, separate errors, partial replies, closed
streams, allocation and the original callbacks. Set `ANOMALOUS_ROOT`
and run `make cc-streams-guest` to compare the [line filter](../../code/examples/lines.c)
with its hosted build. Cover UTF-8, empty and absent input, missing final
newlines, embedded NULs, length limits and the shared write budget.
