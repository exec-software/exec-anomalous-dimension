<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0031 · Write a bounded byte range to standard output

Accepted on 2026-12-28. Extended by [standard streams](0035-standard-streams.md).
Extends [console output](0022-c-entry-and-console.md)
and the [console execution profile](0024-console-vessel.md).

## Problem

The existing [Android NDK sample](https://github.com/exec-software/exec-anomalous-tools-android-ndk/blob/f57f75f6791d4720cee2d525d8a2fd286aa40307/hello.c)
writes a counted byte range with `write(STDOUT_FILENO, bytes, length)`.
The Anomalous console operation takes a terminated UTF-8 string. Treating
the supplied range as a string can read beyond it or stop early at a NUL.

## Decision

Expose `ssize_t` in `<sys/types.h>`, and `STDOUT_FILENO` and `write` in
`<unistd.h>`. For descriptor 1, copy at most 511 bytes into a stack buffer,
terminate the copy, validate the complete range and issue one console
operation. Empty output succeeds without a call. Return the byte count
on a complete write. All failures return -1 with the task's `errno` set.

## Tradeoffs

This is a source-level adaptation of one POSIX function. There is no
descriptor table, binary output, Android ABI or extra grant. Other
descriptors fail with `EBADF`. An oversized record fails with `EMSGSIZE`,
a null nonempty buffer with `EFAULT`, and embedded NULs or invalid UTF-8
with `EILSEQ`. A refused call sets `EACCES`. An inconsistent byte count
sets `EIO`. No automatic retry can duplicate part of a console record.

## Verification

Run `make cc` to check boundaries, errors and exact callback counts with
the static guest objects. Run `make cc-ndk` with an assembled OS checkout.
It compiles the pinned sample unchanged for the host and the guest, checks
the hosted bytes and inspects the guest symbols. Launch the reviewed ELF
as described in [the integration guide](../integrations.md#compile-the-ndk-example-as-native-c)
and compare all 21 bytes with the hosted reference.
