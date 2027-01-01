<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0080 · Save one binary result from a console program

Accepted on 2027-01-01. Extends [launch inputs](0060-console-startup.md)
and [standard streams](0035-standard-streams.md).

## Problem

Ports need scratch storage and a way to preserve a result across boots.
The console accepts 15 writes of up to 511 bytes each. Each record must
be complete, NUL-free UTF-8. A host path in guest memory would give the
program unnecessary control over where its result goes.

## Decision

Require `--expanded --startup --writable` at link time. The linker owns
the absolute symbol `__dimension_writable_v1` with value 1. Only a
matching expanded startup image can receive a file grant. Other images
keep their original startup contract. The final 16-bit field of the
little-endian DMS1 header selects one of three formats.

| Value | Following the last input file |
| --- | --- |
| 0 | Nothing. Input files remain read-only. |
| 1 | A single NUL-terminated output name, 1 to 255 bytes excluding the terminator. The name `input` is reserved. A matching file snapshot initializes the private copy. |
| 2 | Nothing. Capture standard output as a fresh binary file. |

An invocation of `vessel-launch` can grant one task one output, with a
maximum of 4,096 bytes. Only the launcher knows the destination. Keep
the copy in task state so opening a stream works even under arena
pressure. Each open has a separate cursor. Opens of the same file share
the length and bytes. A write past the end fills any gap with zeros.
A request exceeding capacity sets the stream error and `ENOSPC`
without advancing the cursor or copying a partial element. Four stream
slots are shared between named files and private `tmpfile()` streams.
Each temporary file can hold 64 KiB. Closing it releases its slot.

After a zero return from main or `exit(0)`, finish normal handlers and
destructors before sending the result. Use consecutive console records
beginning with `DMO1+` followed by standard padded Base64 encoding of up
to 372 bytes. Every non-final block carries 372 bytes. A final record
`DMO1=hhhh` carries the byte count in four lowercase hexadecimal digits.
An empty result sends only `DMO1=0000`. No record includes a path.
A missing named result or failed delivery returns 74. Abnormal and
immediate exits bypass delivery.

The launcher first verifies the full task transcript, including retirement.
It separates reserved records from the selected task's console text. It
requires a single contiguous, canonical result of exactly the declared
size before replacing the chosen file. Wait for every task to return
zero, the terminal kernel receipt, end of serial data and QEMU success.
Use a temporary file in the destination directory and an atomic rename.
Reject conflicting paths and links. Keep the original transcript intact
as a record of all transmitted bytes.

## Tradeoffs

A 4,096-byte result takes 13 records, leaving two for diagnostics or
instrumentation. The two prefixes are reserved in the selected task.
The bytes are application-controlled and visible in a saved transcript.
Only the caller chooses whether and where to publish them. This supports
batch processing with explicit snapshots. It provides no directory
operations, live shared filesystem or crash durability guarantee.
The expanded layout has room for the temporary buffers, a separate
formatting buffer and the output. Unreferenced sections are discarded.

## Verification

Run `make cc-writable cc-stdout-file` with the expanded loader. Compare
Linux and guest bytes including NUL, seeks, independent cursors, append,
exit handlers, truncation, scratch reuse, formatted output and rejection
of an oversized write. Check that a failed later task and a missing
receipt preserve a prior file. Test malformed grants followed by a
successful task. Run `python3 -B code/tests/console/startup.py` for
invalid markers, aliases and framing, and `make cc-file cc-streams
cc-startup` for existing read-only programs.
