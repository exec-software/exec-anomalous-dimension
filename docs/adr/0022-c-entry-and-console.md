<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0022 · Link C programs with their existing main and console output

Accepted on 2026-12-28 for the x86-64 vessel profile.
Extends [ADR 0025](0025-clang-vessel-builds.md).

## Problem

A C utility that defines `main` and calls `printf` needed a source edit
and a private formatting library. A vessel has a text console with
explicit authority, a 4 KiB stack and no hosted C runtime. The ELF symbol
table does not distinguish the two standard entry signatures.

## Decision

Keep the default `anomalous_main` entry. For `--main-void`, the
[adapter](../../code/kit/main.c) calls `int main(void)`. For
`--main NAME` it calls `int main(int, char **)` with argc equal to 1.
The name is writable, the next pointer is null and both are live until
the call returns. Use 1 to 63 ASCII letters, digits, underscores, dots
or hyphens with a letter, digit or underscore first. The existing Ny
entry starts and ends the context and returns the application's status.

The [stdio subset](../../code/kit/freestanding/stdio.h) formats `%%`,
`%c`, `%s`, `%d`, `%i`, `%u`, `%x` and `%X`. It supports fixed decimal
widths, zero padding for integers and the integer lengths `l`, `ll` and
`z`. Buffer formatting counts the bytes that would fit with enough space.
It accepts a null destination for a zero-capacity sizing call. No console
right or heap allocation is needed for a buffer.

Each nonempty console call sends one complete NUL-free UTF-8 message.
The 511-byte bound includes the newline from `puts`. A single `putchar`
must form a valid message by itself. Empty formatted output returns zero
without contacting the host. Unsupported conversions, invalid text,
count overflow, partial writes and refusals report `EOF`.

## Tradeoffs

The caller selects the correct signature and supplies the program name
at link time. There is no command interpreter or environment block.
The 512-byte local formatting buffer leaves room for application frames
but limits output per call. No streams, filesystem, floating-point
formatting, locale, precision or dynamic widths are supplied. A valid
ELF still needs an approved OS execution profile.

## Verification

Run `make cc` with `ANOMALOUS_ROOT` set to an assembled checkout. Both
entry signatures execute without libc using the Linux test entry. Their
statuses must be 24 and 25. The standard `hello.c` and an argument probe
also link as complete, import-free vessel ELFs. Invalid names preserve
the previous ELF. Tests cover signed limits, zero padding, every buffer
cutoff, unsupported formats and exact, partial and refused writes.
