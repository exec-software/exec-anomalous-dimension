<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0086 · Return a 64 KiB file separately from console text

Accepted on 2027-01-01. Extends [writable streams](0080-writable-streams.md)
and uses [Anomalous ADR 0408](https://github.com/exec-software/exec-anomalous/pull/93).

## Problem

A binary filter can consume nearly 64 KiB at startup but previously
could return only 4 KiB. Encoding that file as console text also leaves
little room for errors, profiling or other application output.

## Decision

Support `--writable-64k` as an alternative final link option for expanded
startup programs. Reserve a 64 KiB buffer in task state. The absolute
symbol `__dimension_writable_v2` selects this capacity in the reviewed ELF.
Only the occurrence with the host's single named or stdout grant uses
ELF3. Require a matching request with the result capacity, index and
approved digest before sending the private startup snapshot. Retain ELF1
and ELF2 for ordinary launches, including the original 4 KiB mode.

On normal success, after handlers and destructors, replace the first
12 bytes of the consumed startup header with `OUT1`, the little-endian
32-bit state offset and the little-endian 32-bit length. The kernel
checks the range after execution stops and before the task is cleared.
The host checks consecutive 512-byte blocks, a possible shorter final
block, the exact byte count, digest, recipient and occurrence. The empty
result has only a completion record. Console text stays independent.

Reset pending bytes and console records before each exchange, including
when a caller reuses a destination. Each transfer needs its own receipt.
Publish only after checking every full exit status, retirement, terminal
receipt, EOF and emulator exit. A failure after an earlier successful
transfer still preserves the destination. An immediate `_Exit(0)` skips
writeback and cannot stand in for a completed file.

## Tradeoffs

This costs 60 KiB more state than the original mode and adds serial
traffic. Transcripts contain the file bytes. The kernel sees no host
path. There is still one output grant per session and no live filesystem.
Input and startup metadata together must fit in the existing snapshot.
Older disks cannot satisfy the new request.

## Verification

Run `make cc-result` with the matching loader and `make cc-writable
cc-stdout-file` for compatibility. Compare Linux bytes for binary stdout,
empty output and a sparse named update finished in an exit handler.
Check 15 diagnostic writes, a later status of 256, immediate exit and
over-capacity writes. The host tests vary the acknowledgment, chunk
boundaries, digest, ownership, status and receipt order. The standalone
`code/tests/cc-result.sh --link-only` also checks the reserved marker,
required flags and preservation of the old ELF on a failed link.
