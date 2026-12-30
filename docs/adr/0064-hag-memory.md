<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0064 · Measure arena use and stack writes in the HAG word counter

Accepted on 2026-12-30. Extends the [large console layout](0038-large-console-layout.md)
and the [HAG allocator regression](0044-hag-standalone-allocator.md).

## Problem

The word counter reserves an arena for 256 words even on empty input.
The ELF size and the kernel's frame reclamation checks cannot tell us
how much of that arena the application uses or how far it writes down
its stack.

## Decision

Keep the ordinary host and guest builds. Enable `HAG_OBSERVE_USAGE` only
in a separate test build. Rename the entry and redirect the destroy call
in the application's translation unit. The wrapper reads the monotonic
HAG offset just before destruction and then calls the original allocator.
Read the NIL cursor on entry and again after the application returns.
Freeing C slots leaves this reservation high-water mark intact.

The test links against the `--large` layout marker. Its one 4096-byte
stack page moves with the input snapshot. Two x86-64 leaf routines use
the page containing their return address. With the red zone disabled,
fill only the bytes below that address before entering the application.
Scan upward from the page base on return. Report the distance from the
page top to the lowest byte that changed. Repeat with complementary
patterns 0xA5 and 0x5A and keep the deeper observation for each input.

After sampling, request all 16384 bytes of the NIL arena in one C
allocation, require the next byte to be refused and free the block.
The next task must start with a fresh arena.

## Tradeoffs

The observed stack write depth is a lower bound for the instrumented
run. It includes the wrapper, can miss restored bytes and untouched
frame space, and excludes startup and the pressure test. It cannot
establish a safe stack size for other inputs or for the ordinary binary.
The two probes and the original application share the same pinned HAG C
source. No production runtime or kernel instrumentation is needed.

## Verification

With `NIL_SDK`, `HAG_ROOT` and `ANOMALOUS_ROOT` set, run
[`code/tests/hag-usage.sh`](../../code/tests/hag-usage.sh).
Each boot alternates the ordinary guest with one probe. Compare all
application output and statuses with Linux for 64 KiB of repeated input,
256 distinct words, rejection of word 257 and a fresh empty task.
Expect HAG offsets of 48, 12288, 12288 and 0 bytes, a 12288-byte NIL
reservation each time, and a nonzero write depth below 4096 bytes.
The launcher also checks each task's retirement and frame reclamation.
