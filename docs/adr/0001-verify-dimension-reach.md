<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0001 · Verify reach at the public interface

Accepted for the local kit on 2026-12-25. This implements the distinction
between proven and specified operations in Anomalous ADR 0177.

## Context

The first two manifests could not be parsed by NILData 1. Both put
`comment` fields inside arrays. The rite module also declared private
functions with names the actual host did not supply. A kernel operation
can work in another service while remaining unreachable from this kit.
For example, the vessel symbol ending in `input_read` delivers session
text. It does not read the physical input device.

## Decision

The catalog pins each distributed dimension to an exact version. A manifest
states reach **from the supplied public module** in its documented execution
environment. A local helper must run under a consumer. A host function must
cross the corresponding boundary. Evidence for a narrower operation such as
`display_fill` never establishes the broader `display_update` contract.

Use one Ny implementation for Ny and Matrix. Both import the same public
functions, so changes in one source cannot leave a second implementation
behind. `dimension check` compares public functions with `reach.proven` in
both directions using the compiler's checked, untruncated reflection.
Constants and records supply vocabulary. They do not establish an operation.
Tests exercise behavior separately. The C adapter checks actual callback
availability and keeps the current binding generation in the host-owned scope.

Opening the manifest yields a shared metadata handle. Closing releases that
snapshot for every alias. Closing a C binding also invalidates outstanding
handles before its optional release callback runs. Neither mechanism changes
kernel permissions. A hostile caller in the same process could write its
own fields or call a statically linked symbol directly. Host admission and
the kernel remain responsible for enforcement.

## Alternatives and consequences

Publishing every kernel declaration would make the native object depend
on symbols absent from the host. Keeping speculative names in the manifest
lets a developer discover them without introducing unresolvable imports.
The cost is that a new operation requires a working consumer, a manifest
change and a check against its host before it can move to proven.

A general dynamic loader and unloading of executable code are separate OS
work. The current implementation binds manifest snapshots and C callback
tables. Ny and Matrix code is compiled into the consumer.

## Evidence

The installed Linux x86-64 SDK came from a clean NIL Framework build at
`167ae3a6b0abb69c26e943a008ee6eb1eac8f13d`. The matching validator passed
`--require-rc-checks` with this exact revision, 11 tools, 19 library modules
and 76 documentation pages. Its evidence names an earlier source path.
The 31 fixture digests matched the archived revision, mounted read-only
at that path for validation. This checks SDK evidence and makes no language
release declaration.

The kit also passed consumer tests against development SDKs `241eb76`
(the OS pin) and `dfb7ad7`. Both report uncommitted inputs. Native OS
release qualification still requires an independently reviewed toolchain
pin. The kit archive ships source only.

`make check` exercised the three modules, real compiler
reflection, invalid manifests, closed aliases, C callback failures, and
the standalone VM's refusal of host calls. With `ANOMALOUS_ROOT` set, both
Ny and Matrix consumers linked against the vessel assembly. The C adapter
resolved all four symbols in a relocatable link.

`make vessel` used Anomalous revision
`f166596230bc765f36dbe350627682ac4a1104eb` and its pinned NIL runtime.
[The runner](../../code/tests/vessel.sh) stages a Git archive, replaces the
four direct calls with the kit's public wrappers and adjusts the build
inspector to require the wrapper names in the original yield, reply and
write order. It preserves the kernel, host assembly, import allowlist,
memory layout checks, runtime pins and transcript verifier.

QEMU reported `kernel.ny_vessel.passed` after three runs and a peer task.
The normal run delivered 11 bytes of session input and wrote a 21-byte
Matrix reply after yielding. The bounded failure run exited 70. In the
drawing run all 144 RGB bytes matched and a zero-area request was refused.
The fixture omits its linking run because the host cannot answer it.
These results cover this specific vessel. They do not establish arbitrary
application admission or a booted C program.
