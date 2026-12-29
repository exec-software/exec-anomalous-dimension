<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Darwin C calls on x86-64

Include [`<interop/darwin/open.h>`](open.h) with `-Icode` when compiling
a freestanding C11 object for `x86_64-apple-macos11`. The header declares
three functions. The compiler adds one leading underscore to external C
names. Use the spelling in the first column in a C program.

| C declaration | External symbol | Contract in the single guest thread |
| --- | --- | --- |
| `long write(int, const void *, unsigned long)` | `_write` | The first call uses descriptor −1 and returns −1 without output. The retry on descriptor 1 returns 10 for `"anomalous\n"` or `"relocated\n"`, excluding the terminator. |
| `int *__error(void)` | `___error` | Each call returns the same pointer to a 32-bit integer. Its initial value is 0. The failed write sets it to 9 (`EBADF`). The successful retry leaves it at 9. |
| `_Noreturn void _exit(int)` | `__exit` | The fixture calls `_exit(0)` once. It never resumes. |

The [static](reach.nildata), [one-library](dynamic-reach.nildata) and
[two-library](startup-reach.nildata) records mark these calls **proven**
for the same C11 object at 96 and 320 MiB. The [second client](../../tests/darwin_discovery.c)
writes `"relocated\n"`. Its [discovery record](discovery-reach.nildata)
covers only `write` and `_exit`. The evidence covers one thread and the
tested buffers, descriptors and call order. The header grants no additional
native [rite](../../anomalous.rite/readme.md) authority. General file descriptors, library search and multithreaded
errno storage remain open.

## Check the declarations

Run `make darwin` from the kit root with Clang and LLVM nm. The test
compiles both consumers without system headers or an Apple SDK. It checks
each Mach-O object's only public entry (`_darwin_consumer`), all three
imports of the [original client](../../tests/darwin.c) and the two imports
of the [second client](../../tests/darwin_discovery.c). The header
rejects Linux x86-64 and Darwin arm64 targets. Use `CLANG` or `LLVM_NM` to select tools.
To compare the import names with the older assembly caller, run

```sh
DARWIN_CALLER=/path/to/exec-anomalous-grimoire-darwin/target/caller.o make darwin
```

## Boot the C consumer

Use a trusted [Anomalous checkout](https://github.com/exec-software/exec-anomalous/tree/b5c0a80a2838d7d393dea0a61dc2abb68ba0080c)
with its source units, pinned guest SDK, QEMU and the
[Mach-O runtime prerequisites](https://github.com/exec-software/exec-anomalous/blob/b5c0a80a2838d7d393dea0a61dc2abb68ba0080c/docs/optional-runtime.md#darwin-image-discovery).
Select the NIL assembler with freestanding Mach-O exports. The reference
build uses LLVM 18.1.3 on x86-64 Linux. From the kit root, run

```sh
export ANOMALOUS_ROOT=/path/to/exec-anomalous
export ANOMALOUS_DARWIN_NILASSEMBLER=/path/to/nilassembler
export LLVM_BIN=/usr/lib/llvm-18/bin
make darwin-guest
make darwin-dynamic-guest
make darwin-startup-guest
make darwin-discovery-guest
```

Each target can run independently. All require `jq` and GNU coreutils.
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

### Executable with two dynamic libraries

`make darwin-startup-guest` runs `./djinn run -- darwin-startup-smoke`
in the OS checkout. The executable lists two bundled libraries. The
first provides `_write` and `__exit`. The second provides `___error` and
the Ny write result function that the first library imports.

The kit compares `build/darwin-startup/consumer.o` with its own object
and checks the digests of `consumer.macho`, `libanomalous_darwin.dylib`
and `libanomalous_reply.dylib` in that directory. LLVM nm and objdump
check which library owns each symbol, all four binds, a rebase in the
reply library and one initializer offset in each library.

In user mode the reply initializer reads through the rebased pointer.
The other initializer checks that the reply initializer ran first.
The OS verifies the binding and initialization records, the
`c11-startup` caller and the same C results as before. The kit replays
`build/qemu_darwin_startup_96M.log` and `build/qemu_darwin_startup_320M.log`
through `verify-darwin-startup-log` and requires `verify-darwin-dynamic-log`
to reject the extra record. [ADR 0017](../../../docs/adr/0017-darwin-startup-guest.md)
describes the scope of the startup test.

### Two external programs on one disk

`make darwin-discovery-guest` uses the same environment plus Python 3.
The kit runs `./djinn run -- darwin-discovery-smoke` in Anomalous. QEMU
supplies each program separately through `fw_cfg`. Both libraries must
appear exactly once in `build/darwin-discovery-test.img`. Neither
executable may appear in it.

| Client | Object and executable in the OS checkout | Direct dependencies | Stdout |
| --- | --- | --- | --- |
| [Original](../../tests/darwin.c) | `build/darwin-startup/` | Bindings and reply | `"anomalous\n"` |
| [Second](../../tests/darwin_discovery.c) | `build/darwin-discovery/` | Bindings | `"relocated\n"` |

Each directory contains `consumer.o`, `consumer.macho` and the same two
dylibs. Only the original program imports `___error`. Both need the Ny
result function in reply through the write wrapper in bindings. The
second program names only bindings, so the loader must discover reply
by following that library's dependency. Reply must initialize first.

The kit compares both compiled objects and all linked files against
the two reach records. It reads the import lists and library names with
LLVM and compares the programs' output and three load addresses across
the two RAM sizes. Each image must move between the runs.

The logs stay in `build/qemu_darwin_discovery_{direct,transitive}_{96M,320M}.log`.
Each log must pass replay with its own executable and fail with the
other executable and the earlier startup verifier. To replay the
second client at 96 MiB from the OS root, run

```sh
./djinn run -- verify-darwin-discovery-log build/darwin-discovery/consumer.macho \
    build/qemu_darwin_discovery_transitive_96M.log
```

[ADR 0018](../../../docs/adr/0018-darwin-discovery-guest.md) explains
why the two programs have separate reach records. The runtime's
[standalone C example](https://github.com/exec-software/exec-anomalous-grimoire-darwin/blob/93e2377574ffc3664dea39d24b6873d5b6e8182c/readme.md#link-a-separate-c-object)
shows how to compile a compatible object and run it against the same
two libraries.
