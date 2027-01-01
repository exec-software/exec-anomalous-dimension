<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0085 · Share launch files between descriptors and C streams

Accepted on 2027-01-01. Extends [descriptor output](0031-descriptor-output.md)
and [writable streams](0080-writable-streams.md).

## Problem

Existing C libraries include `<fcntl.h>` and often use `open`, `read`,
`write`, `lseek` and `close` on a named file. Console descriptors alone
cannot express these operations. A second pool of files would duplicate
the existing cursor, permission and capacity checks.

## Decision

Keep standard descriptors 0 through 2 reserved. Use indices 3 through 6
for the same four open slots used by `fopen` and `tmpfile`. Return the
corresponding descriptor from `fileno`. Each open starts with a separate
position. Access through a stream and its descriptor uses one position.
Both interfaces see the same bytes, truncation and append operations.

Accept only the documented flags. Use a signed 64-bit `off_t`. Check
offset arithmetic before moving a cursor. Continue to restrict writes
to a granted result or a private temporary file. No path is resolved on
the host. Temporary streams have no public name.

Keep flag checks local to `open`. Share snapshot lookup and stream
initialization with `fopen` so a compact stdio reader can discard descriptor
flag handling. The HAG Info reader reaches the end of its compact code
extent with Clang 21.

## Tradeoffs

The four slots are shared. Closing the descriptor also closes the stream.
A later open can reuse that number. This profile has no descriptor
inheritance, so `O_CLOEXEC` needs no additional state. Creation modes
cannot change host permissions. There is no process-wide path resolver,
descriptor duplication, directory enumeration or locking.

## Verification

Run `make cc-descriptors` with an expanded loader, or
`code/tests/cc-descriptors.sh --link-only` for the host and link checks.
Exercise raw input, sparse output, shared cursors, append and truncation,
recovery after descriptor errors and a launch without an output grant.
Compare with Linux. Run `make cc-file cc-streams cc-writable` to check
the original stream interfaces. Set `HAG_ROOT` and run `make cc-input` to
link the original HAG Info utility within the compact extent and compare
both guest reports with Linux.
