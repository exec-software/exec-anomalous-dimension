<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Darwin C calls on x86-64

Include [`<interop/darwin/open.h>`](open.h) with `-Icode` when compiling
a freestanding C11 object for `x86_64-apple-macos11`. The header declares
three functions. The compiler adds one leading underscore to external C
names. Use the spelling in the first column in a C program.

| C declaration | External symbol | Contract in the single guest thread |
| --- | --- | --- |
| `long write(int, const void *, unsigned long)` | `_write` | The first call uses descriptor −1 and returns −1 without output. The retry on descriptor 1 returns 10 for the ten bytes of `"anomalous\n"`, excluding the terminator. |
| `int *__error(void)` | `___error` | Each call returns the same pointer to a 32-bit integer. Its initial value is 0. The failed write sets it to 9 (`EBADF`). The successful retry leaves it at 9. |
| `_Noreturn void _exit(int)` | `__exit` | The fixture calls `_exit(0)` once. It never resumes. |

The [static](reach.nildata) and [dynamic](dynamic-reach.nildata) records
mark these calls **proven** for the same C11 object at 96 and 320 MiB.
The evidence covers one thread and only the buffer, descriptors and
call order above. The header grants no additional native [rite](../../anomalous.rite/readme.md)
authority. General file descriptors, library search and multithreaded
errno storage remain open.

## Check the declarations

Run `make darwin` from the kit root with Clang and LLVM nm. The test
compiles the [C consumer](../../tests/darwin.c) without system headers
or an Apple SDK. It checks the Mach-O object's one public entry
(`_darwin_consumer`), the three imports and rejection of Linux x86-64
and Darwin arm64 targets. Use `CLANG` or `LLVM_NM` to select tools.
To compare the import names with the older assembly caller, run

```sh
DARWIN_CALLER=/path/to/exec-anomalous-grimoire-darwin/target/caller.o make darwin
```

## Boot the C consumer

Use a trusted [Anomalous checkout](https://github.com/exec-software/exec-anomalous/tree/1e546519bcffa8c8f54bbce2e478f6a22ed283d1)
with its source units, pinned guest SDK, QEMU and the
[Mach-O runtime prerequisites](https://github.com/exec-software/exec-anomalous/blob/1e546519bcffa8c8f54bbce2e478f6a22ed283d1/docs/optional-runtime.md#darwin-dynamic-linking).
Select the NIL assembler with freestanding Mach-O exports. The reference
build uses LLVM 18.1.3 on x86-64 Linux. From the kit root, run

```sh
export ANOMALOUS_ROOT=/path/to/exec-anomalous
export ANOMALOUS_DARWIN_NILASSEMBLER=/path/to/nilassembler
export LLVM_BIN=/usr/lib/llvm-18/bin
make darwin-guest
make darwin-dynamic-guest
```

Each target can run independently. Both require `jq` and GNU coreutils.
They supply the kit root as `ANOMALOUS_DARWIN_DIMENSION` and check the
header, C source and independently compiled object against the selected
reach record.

### Static executable

The kit runs `./djinn run -- darwin-c-smoke` in the OS checkout.
The OS links the C consumer with its Mach-O runtime archive, then boots
the static executable.
The kit replays both serial logs through the OS verifier, compares
`build/darwin-c/consumer.o` with the independent object and checks the
digest of `build/darwin-c/fixture.macho`. The logs stay under the OS
checkout at `build/qemu_darwin_c_96M.log` and `build/qemu_darwin_c_320M.log`.

A passing guest must observe the failed write, the successful retry
and the same errno pointer throughout. It must exit with status zero.
[ADR 0015](../../../docs/adr/0015-darwin-c-guest.md) explains the evidence
and the limits of this run.

### Executable with one dynamic library

`make darwin-dynamic-guest` compiles the same object as the static test.
The dynamic link uses the macOS 12.0 minimum version for chained fixups.
Its only library is `@rpath/libanomalous_darwin.dylib`. Anomalous matches
this name against the bundled library and binds the three imports before
guest entry. It does not search the host filesystem or start Apple dyld.

The kit runs `./djinn run -- darwin-dynamic-smoke` in the OS checkout.
It compares `build/darwin-dynamic/consumer.o` with the independent object,
checks the SHA-256 digests of `consumer.macho` and `libanomalous_darwin.dylib`
in the same directory, and matches the executable's three imports against
the library's exports. The library must have no imports of its own.

The OS verifier checks the binding record, the `c11-dynamic` caller and
the same write, errno and exit results as the static run. Both retained
logs, `build/qemu_darwin_dynamic_96M.log` and
`build/qemu_darwin_dynamic_320M.log`, must pass dynamic replay and fail
static replay. [ADR 0016](../../../docs/adr/0016-darwin-dynamic-guest.md)
describes the evidence and its limits.
