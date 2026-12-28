<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Darwin C calls for the static x86-64 fixture

Include [`<interop/darwin/open.h>`](open.h) with `-Icode` when compiling
a freestanding C11 object for `x86_64-apple-macos11`. The header declares
three functions. The compiler adds one leading underscore to external C
names. Use the spelling in the first column in a C program.

| C declaration | External symbol | Contract in the single guest thread |
| --- | --- | --- |
| `long write(int, const void *, unsigned long)` | `_write` | The first call uses descriptor −1 and returns −1 without output. The retry on descriptor 1 returns 10 for the ten bytes of `"anomalous\n"`, excluding the terminator. |
| `int *__error(void)` | `___error` | Each call returns the same pointer to a 32-bit integer. Its initial value is 0. The failed write sets it to 9 (`EBADF`). The successful retry leaves it at 9. |
| `_Noreturn void _exit(int)` | `__exit` | The fixture calls `_exit(0)` once. It never resumes. |

The [reach record](reach.nildata) lists all three C calls as **specified**.
The [Anomalous runtime](https://github.com/exec-software/exec-anomalous-grimoire-darwin)
provides the static bindings and its own assembly caller. Compiling a C
consumer checks the requested names and types. A guest boot of that assembly
caller supplies separate evidence about the runtime. Its build resolves
ELF objects before packaging the code in a Mach-O image. The Mach-O object
produced by the C test cannot be linked directly to that internal archive.

The OS admits one fixed image and call sequence. The header supplies no
loader, object library, thread-local storage service or additional native
[rite](../../anomalous.rite/readme.md) authority. Arbitrary programs,
other descriptors, other buffers and multiple threads remain outside this
fixture. Do not link the test to the local host's C library.

## Check the declarations

From the kit root, run `make darwin` with Clang and LLVM nm. The test
compiles [a C consumer](../../tests/darwin.c) without system headers or
an SDK, inspects the undefined symbols in its Mach-O object and checks
that the header rejects Linux x86-64 and Darwin arm64 targets.

If a built runtime checkout is available, compare both callers directly.

```sh
DARWIN_CALLER=/path/to/exec-anomalous-grimoire-darwin/target/caller.o make darwin
```

Use `CLANG` or `LLVM_NM` to select a particular tool. To run the assembly
fixture, use `./djinn run -- darwin-runtime-smoke` from an Anomalous checkout
with the runtime proof and the export-capable NIL assembler described in
the [runtime build guide](https://github.com/exec-software/exec-anomalous-grimoire-darwin#build-and-verify). [ADR 0014](../../../docs/adr/0014-darwin-c-interop.md)
explains what would qualify the C interface for proven reach.
