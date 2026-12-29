<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0025 · Compile C and C++ for the x86-64 vessel with NIL and Clang

Accepted on 2026-12-28 for development builds. Related records include
[the Ny vessel proof](0003-vessel-links.md) and NIL Framework design record
NIL-0230.

## Problem

The C adapter could bind seven symbols from the OS entry assembly. That
relocatable link left the runtime unresolved and did not exercise C inside
the guest. C++ callers also needed standard C++ initializers and unmangled
linkage. A Linux compiler's normal startup, headers and library search
would bring assumptions that the supervised vessel cannot satisfy.

## Decision

Keep the reusable compiler driver in the NIL SDK. Use its Clang frontend
and LLVM code generation for C and C++. Dimension supplies the target
include paths, C ABI and final link. The shared headers serve C11 and
C++20 or later. The manifests record `c++` alongside `c` in `interop`.
The `proven` list continues to describe operations performed by the Ny
fixture. No operation gains authority or a broader proof from a header.

Build one translation unit at a time. The freestanding profile selects
x86-64 ELF, the large code model, general registers and no red zone.
The kit provides six C memory and string operations. Three use the existing
NIL runtime. The other three implement byte fill, unsigned byte comparison
and overlapping copy at the C pointer boundary. The linker pulls the
adapter from an archive only when required.

For a full image, compile the [Ny entry](../../code/kit/entry.ny) with
`nilcompiler` and `nilassembler`. The OS entry installs the memory region.
`__ny_entry` owns the NIL context and calls `int32_t anomalous_main(void)`.
Use the OS's own entry assembly and linker script with GNU binutils. Keep
the high address, static link, RX budget, forbidden-section assertions and
orphan rejection. Publish the ELF only after the complete link succeeds.

The installed kit also runs Ny tools through a separate interpreter.
For SDKs where `nilbuild` bundles executables by default, request
`--no-bundle` for these VM artifacts. Detect that option through the
tool's help so existing pinned SDKs can still build the kit.

## Tradeoffs

Clang and the host library installation are external dependencies.
Hosted programs can use that installation with `--host`. The guest has
Clang's resource headers and a small C library subset. The optional GNU
C++ header configuration supplies an empty OS policy for this target.
Only the tested header subset is claimed. It supplies neither a Linux ABI
nor a C++ runtime. In particular, code requiring unwinding, RTTI, TLS,
global constructors, standard streams, files or a general allocator
needs additional work. A successful link establishes no right to launch.

## Verification

Follow [the C and C++ build guide](../../readme.md#build-c-and-c-for-anomalous).
With a matching OS checkout, a NIL SDK containing `nilcc`, Clang 18 or
later and the OS build prerequisites, run these checks.

```sh
make c cc
make cc-vessel
```

The [driver tests](../../code/tests/cc.sh) execute the actual freestanding
objects using a Linux test entry and no libc. They also check linked symbol
names, address and segment permissions and preservation of the old output
after failed links. The [QEMU test](../../code/tests/cc_vessel.sh) stages
a copy of the OS and replaces only the assembly text comparison with
[C23](../../code/examples/compare.c) calling
[C++23](../../code/examples/compare.cpp). It retains the OS's Ny import
checks, runtime digests, kernel, fixed call sequence and transcript oracle.
It does not boot the standalone example ELF.

With Clang 18.1.3 the test passed on OS revisions `21f7364c` and
`0f24885b`. The 7,132-byte RX image completed six runs and 26 calls.
The attended run preserved a message after a denied receive and consumed
five bytes under the permitted purpose before exiting 43. A separate
negative control that rejected that five-byte comparison failed the guest
exit check. The ordinary OS build and its runtime pins remain unchanged.
