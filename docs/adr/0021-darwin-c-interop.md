<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0021 · Publish the Darwin C declarations separately from native rites

Accepted for the freestanding declaration check on 2026-12-28.

## Context

The first Anomalous Darwin runtime binds three functions to a fixed,
single-threaded assembly caller. A C caller on the same target spells
each name with one fewer leading underscore. A developer needs the C types
and a way to check which symbols the compiler will actually request.

[ADR 0001](0001-verify-dimension-reach.md) requires a consumer of each
public interface to exercise its documented host boundary. The v1 catalog
also compares Ny functions with each manifest's proven operations. It has
no C-only module type and its operation names begin with a letter.

## Decision

Ship an independently written [C11 header](../../code/interop/darwin/open.h)
and a [scoped NILData reach record](../../code/interop/darwin/reach.nildata)
in the source kit. Use the target's LP64 types and normal external name
prefix. Compile without platform headers. Keep the native rite manifest,
host callbacks and CLI catalog unchanged.

List `write`, `__error` and `_exit` as specified. Moving them to proven
requires a guest consumer built against this header, linked to the runtime
and observed through the checked refusal, retry and exit. The same errno
cell must read 0, then 9, then 9. The caller must see −1 and 10 as signed
64-bit results and complete with status zero. A passing assembly caller
alone cannot establish C reach.

## Alternatives and consequences

Adding these names to the vessel callback table would suggest an extra
route to kernel authority. Publishing substitute Ny function names would
conceal the external spelling a compiler needs. A separate declaration
keeps both contracts precise. Developers must select the header explicitly,
and the kit offers no dynamic loader or general application admission.

## Verification and limits

Run `make check` with the NIL SDK to validate the declaration record and
the independent native catalog. Run `make darwin` to compile the C consumer
and inspect the exact three undefined symbols. See the
[interop guide](../../code/interop/darwin/readme.md) to compare them with
the runtime caller object. The checks inspect object files without
executing a foreign binary or using a vendor SDK.
