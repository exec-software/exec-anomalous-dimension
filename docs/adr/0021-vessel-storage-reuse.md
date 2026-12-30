<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0021 · Reuse C and C++ storage inside a Ny vessel

Accepted on 2026-12-28 for the single-threaded x86-64 development
profile. Revises the allocation lifetime in
[ADR 0026](0026-vessel-standard-library.md).

## Problem

The vessel gives Ny, C and C++ one 4 KiB region. With the original
allocator, a loop that allocated and deleted one 16-byte message at a
time exhausted the page after 256 iterations. Rewinding the NIL cursor
on each deletion could overwrite Ny objects allocated after the message.
The host can also reinstall exactly the same page for a new context.

## Decision

Keep NIL responsible for every advance of the allocation cursor. The
[Dimension allocator](../../code/kit/freestanding/alloc.c) tracks 256
slots of 16 bytes each in the separate writable state page. A live C
block records its exact byte count in its first slot. Below the rounded
NIL cursor, only slots explicitly released by C or reserved as alignment
padding can be reused. A first-fit scan can combine adjacent free blocks
and reserve any missing suffix through `nyrt_alloc`. The allocator never
moves the cursor backward. C and C++ share these released slots.

`realloc` can shrink a block, extend it in place or copy it to a new
allocation. A failed nonzero resize preserves the original. This target
treats a zero resize of a non-null block as release followed by a null
return. Use `free` directly in portable code. Zero-byte allocations
consume one slot. `calloc` clears reused bytes. The C23 `strdup` and
`strndup` functions return owned strings that the caller can free.

When the program needs the allocator, the
[library builder](../../code/kit/vessel-library.sh) retains two wrappers
and emits GNU linker flags for `nyrt_heap_init` and `nyrt_context_end`.
Each wrapper calls the original function and clears the slot table.
This handles identical region addresses and cursor values across resets.
The normal vessel link and the QEMU fixture use the same flags. The
fixture adjusts the linker invocation in its private OS export. The
kernel, pinned runtime, ABI and admission checks stay unchanged.

## Tradeoffs

The table, base and limit occupy 528 bytes of writable state. Up to 256
slots are inspected per allocation. The entire aligned page can still
serve one request. A fragmented page can fail a large request even when
enough individual slots are free. Ny can reclaim C reservations only on
context reset. The profile assumes one thread, a 16-byte-aligned base,
a region of at most 4 KiB and lifecycle calls through the vessel link.
A replacement allocator should supply the matching allocation and
release family. It cannot rely on this table to resize its own blocks.

## Verification

With a compatible SDK, Clang and an assembled OS checkout, run the
commands in [the contributor guide](../../contributing.md).

```sh
make cc
make cc-gnu
make cc-vessel
```

The Linux entry links the freestanding objects without libc. It checks
2,048 mixed operations, 320 rounds of C++ scalar, array and aligned
allocation, and the [C storage example](../../code/examples/storage.c).
A 17-byte Ny allocation remains intact while a string grows across
released slots and unused storage to the end of the page. The tests
also exercise failed resizes, same-address resets, exhaustion and a
replacement `malloc` used by C++ allocation. A string-only vessel omits
both wrappers. With 320 successive 16-byte snapshots the NIL cursor
stays at 16 bytes.

The QEMU test repeats the C++ snapshot 320 times per successful text
comparison. Even an empty string forces reuse. Both the refused and
delivered messages must pass for the linking run to exit with code 43.
Each profile completed six runs, 26 calls, six denials and one revocation.

| OS revision | C++ headers | Image bytes | Bytes left of 8,192 |
| --- | --- | ---: | ---: |
| `21f7364c` | Dimension | 8,140 | 52 |
| `0f24885b` | GNU libstdc++ 13 | 8,108 | 84 |

These figures describe the mixed Ny fixture. Independent example ELFs
still require their own OS admission.
