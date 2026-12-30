<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0038 · Select a larger console layout at link time

Accepted on 2026-12-28. Extends [post-boot delivery](0027-post-boot-console.md)
and [launch input](0029-launch-input.md).

## Problem

HAG Info already uses 8,058 of the default 8,192 executable bytes.
The [word-frequency reader](../../code/tests/hag/words/main.cpp)
uses the original C arena allocator with 12 KiB of storage, plus a
4 KiB lookup table in zeroed state. The code length alone cannot tell
the loader how much writable memory a program expects.

## Decision

Use `--large` on the final link to select
[the second OS layout](https://github.com/exec-software/exec-anomalous/blob/4dca977e44255f4388779851dfd9d6d2c5a77535/docs/adr/0275-select-a-console-memory-layout-per-program.md).
Keep the compact link as the default and fail a link that does not fit.
The Ny binding selects the addresses and sets a global marker. Dimension
compiles only the allocation and input adapters with the corresponding
arena capacity and snapshot address. The allocator table uses two bytes
per 16-byte slot in either layout. The large table takes 2 KiB of state.

Install the new pinned files alongside the previous binding. Check the
whole set on each offline link. Reject large links with older bindings.
The launcher reads both LOAD headers and requires the corresponding
console receipt even when a large program has little code.

## Tradeoffs

The large map reserves ten more pages per task. It needs a recent
post-boot loader. Stack space, rights, the 64 KiB complete file limit
and the 64 KiB input ceiling are unchanged. Previously approved compact
files retain their identity. Each new executable needs its own approval.

## Verification

Follow the [integration guide](../integrations.md#link-a-larger-program).
Run `make cc-large` for a mixed boot and negative link checks. Confirm
that all four arena pages can be reused, that state resets between tasks
and that the last input page is accessible with a full arena. Run
`make cc-hag-words` for a hosted comparison, including 256 distinct
words, a full snapshot and both rejected input cases. Check the default
layout separately with `make cc-loader cc-console`.
