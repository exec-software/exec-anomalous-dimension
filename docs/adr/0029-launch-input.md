<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0029 · Read one file supplied at launch

Accepted on 2026-12-28. Extends [the post-boot loader](0027-post-boot-console.md)
and [the vessel library](0026-vessel-standard-library.md). The kernel
contract is [OS ADR 0274](https://github.com/exec-software/exec-anomalous/blob/2275ce33a371d57f1571a687285cddcae9f3baa8/docs/adr/0274-bind-a-snapshot-to-one-console-launch.md).

## Problem

A C program should be able to read a different document each time it
runs. Compiling the bytes into the program invalidates the previous ELF
approval. Letting the program open arbitrary host paths would grant access
to unrelated files. HAG Info gives us a concrete test. Its original C
entry can describe a render node if a platform provider supplies the data.

## Decision

Accept `--input FILE` immediately before one ELF in `vessel-launch`.
Take a bounded private copy of each selected regular file before boot.
Send data only after the reviewed kernel requests the matching launch
index and ELF digest. Verify the data digest, byte count and release
before accepting the task's output. Keep the original transfer for every
launch without an attachment.

Expose the bytes as `fopen("input", "rb")` in C and `std::fopen` in the
kit's C++ headers. Test the mode tag and length before using the private
mapping. Store up to four cursors in the task's zeroed state and use its
[error cell](0028-integer-conversions.md). Close releases a cursor.
The task owns the copy until retirement. An empty input opens successfully.
With no attachment, opening the same name fails with `ENOENT`.

The [HAG adapter](../../code/tests/hag/snapshot.c) validates the whole
six-byte record before calling the unchanged program. Keep the original
zero-device provider available for launches without data.

## Tradeoffs

The 64 KiB limit bounds memory use and serial traffic. Input is binary,
seekable and read-only through the library. The underlying private pages
are writable and non-executable. The task can change its copy and print
its contents. Only supply data suitable for the selected recipient.
The transcript includes digests and console output. No host path crosses
the boundary. The kernel interprets neither file names nor device records.
Directory lookup, interactive reads, persistent writes and device access
remain outside the console profile.

## Verification

Run `make cc-file` for C and C++ stream behavior. Run `make cc-input`
with the [assembled OS and optional HAG checkout](../integrations.md#supply-a-file-to-one-launch).
Check absent, empty, page boundaries and full-size inputs in one boot.
Check task retirement and the exact refusal before a second entry for
each malformed transfer. With HAG enabled, compare two successful reports
to the hosted program and check the three silent failures separately.
Run `make cc-loader` for the original wire format and `make verify-package`
to exercise the installed kit offline.
