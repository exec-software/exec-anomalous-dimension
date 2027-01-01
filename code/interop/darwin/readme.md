<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Darwin C calls on x86-64

Include [`<interop/darwin/open.h>`](open.h) with `-Icode` when compiling
a freestanding C11 object for `x86_64-apple-macos11`. The header declares
three functions. The compiler adds one leading underscore to external C
names. Use the spelling in the first column in a C program.

| C declaration | External symbol | Contract in the single guest thread |
| --- | --- | --- |
| `long write(int, const void *, unsigned long)` | `_write` | The original clients get −1 for descriptor −1, then write ten bytes to descriptor 1. The three `main` programs write 15 bytes to descriptor 1 in one call or three. Counts exclude the terminator. |
| `int *__error(void)` | `___error` | Each call returns the same pointer to a 32-bit integer. Its initial value is 0. The failed write sets it to 9 (`EBADF`). The successful retry leaves it at 9. |
| `_Noreturn void _exit(int)` | `__exit` | The client or its entry code calls `_exit(0)` once. It never resumes. |

The [static](reach.nildata), [one-library](dynamic-reach.nildata) and
[two-library](startup-reach.nildata) records mark these calls **proven**
for the same C11 object at 96 and 320 MiB. The [second client](../../tests/darwin_discovery.c)
writes `"relocated\n"`. Its [discovery record](discovery-reach.nildata)
covers only `write` and `_exit`. The [main program](../../tests/darwin_main.c)
imports only `write` and returns to the runtime. Its
[reach record](main-reach.nildata) covers that single call. The
[three-write client](../../tests/darwin_writes.c) sends the same bytes
in three calls and has [its own record](writes-reach.nildata).
The [process example](../../tests/darwin_process.c) selects the write
pattern from `argc`, `argv` and `envp`. Its [record](process-reach.nildata)
pins both launch files to the same image.
The evidence covers one thread and the tested buffers, descriptors and
call order. The header grants no additional native
[rite](../../anomalous.rite/readme.md) authority. General file descriptors,
library search and multithreaded errno storage remain open.

## Check the declarations

Run `make darwin` from the kit root with Clang and LLVM nm. The test
compiles five objects without system headers or an Apple SDK. It checks
the `_darwin_consumer` entry and all imports of the
[original](../../tests/darwin.c) and [second](../../tests/darwin_discovery.c)
clients. All three returning programs must define `_main` and import only
`_write`. The header rejects Linux x86-64 and Darwin arm64 targets. Use `CLANG` or `LLVM_NM` to select tools.
To compare the import names with the older assembly caller, run

```sh
DARWIN_CALLER=/path/to/exec-anomalous-grimoire-darwin/target/caller.o make darwin
```

## Return from main

The [C11 example](../../tests/darwin_main.c) writes `Hello, Darwin!` and
a newline. It returns zero if the write completed all 15 bytes and one
otherwise. The trailing NUL stays in the constant section. The object
uses C11 `_Alignas(1)` to request byte alignment for that section.

Run `make darwin-main` to compile the object and check its external
names with only Clang and LLVM nm. To boot it, use the environment
[below](#boot-the-c-consumer) with an Anomalous checkout that includes
the `codex/darwin-main` changes and their pinned Darwin runtime. The
earlier discovery revision alone supports only `darwin_consumer`.
Run the following command in the kit root.

```sh
make darwin-main-guest
```

The test builds the object, asks the runtime to link it with
[`link-main`](https://github.com/exec-software/exec-anomalous-grimoire-darwin/blob/8cd88102d9f132937c26bdab2eb15c2213c7ec14/readme.md#link-a-returning-c-main)
and checks the executable and both libraries against
[the pinned digests](main-reach.nildata). The C code imports only
`_write`. The linked executable also imports `__exit` because the runtime
must terminate the process when `main` returns. Both symbols come from
the bindings library. The loader finds the reply library through bindings.

The OS boots the executable at 96 and 320 MiB with `darwin-discovery-run`.
Each log must show one write, a return to the entry code and a clean exit.
The guest checks the saved return addresses and observes zero errno
before and after the write. The kit verifies both logs against the
executable, rejects a different client and the startup profile, and
checks that all three images moved. The OS retains the transcripts
in `build/qemu_darwin_discovery_external_{96M,320M}.log`.

[ADR 0058](../../../docs/adr/0058-darwin-main-guest.md) explains which
operations belong to the client and which belong to the entry code.

## Write the greeting in three calls

The [three-write program](../../tests/darwin_writes.c) sends the same
`Hello, Darwin!` line as the single-write example. Each call uses a
different slice of the same array and checks the result before continuing.

| Call | Offset in bytes | Bytes | Expected return |
| --- | --- | --- | --- |
| 1 | 0 | `Hello, ` (including the space) | 7 |
| 2 | 7 | `Darwin` | 6 |
| 3 | 13 | `!\n` | 2 |

Run `make darwin-writes` to compile the object and inspect its symbols.
For the guest test, use the [environment below](#boot-the-c-consumer)
with an Anomalous checkout that includes `codex/darwin-writes` and its
pinned Ny service. Run the two targets separately because the OS reuses
the external-client log paths.

```sh
make darwin-main-guest
make darwin-writes-guest
```

The second target checks the [client and provider digests](writes-reach.nildata).
At each memory size it checks three alternating `held` and `write` records,
the relative buffer addresses and the exact bytes in each reply. It
requires four traps, three replies, zero errno, one clean exit and
resource restoration. A single write with the same stdout fails this test.

The returning guest allows one to eight nonempty writes in order over
one constant array. Each call starts where the previous call ended. A
completed message may start again at offset zero. The program must end
on a complete message and write at most 256 bytes in total.
[ADR 0059](../../../docs/adr/0059-darwin-writes-guest.md) explains what
the three-call example verifies.

## Read arguments and environment entries

The [process example](../../tests/darwin_process.c) defines
`int main(int argc, char **argv, char **envp)`. It checks every string
and the null pointers at the ends of both vectors. An unexpected value
makes it return one before writing anything.

| Launch file | Arguments, including `argv[0]` | Environment, in order | Bytes per write |
| --- | --- | --- | --- |
| [Full](../../tests/darwin_process.txt) | `"Hello"`, `"Hello, Darwin!"`, `""` | `NAME=Darwin`, `EMPTY=` | 7, 6, 2 |
| [Short](../../tests/darwin_process_short.txt) | `"Darwin"` | None | 15 |

Both paths write `Hello, Darwin!` and a newline from the same constant
array. The calls distinguish the launch inputs even though the final
line is the same. The full file includes an argument with a space,
an empty argument and a variable with an empty value. The short file
checks that `envp` points to an empty vector.

Run `make darwin-process` to check the object. To exercise both paths,
use the [guest environment](#boot-the-c-consumer) with an Anomalous
checkout that supports `darwin-process-run`. From the kit root, run

```sh
make darwin-process-guest
```

The kit links the executable once. For each input it runs
`./djinn run -- darwin-process-run PROGRAM INPUT` at 96 and 320 MiB
and replays both logs with
`./djinn run -- verify-darwin-process-log PROGRAM INPUT LOG`. The test
checks the input digest, counts and length, each write and the final
return through the runtime. It also requires replay to reject a swapped
file and a same-size change to an environment value. The short run
reuses the two external-client log paths after the full run finishes.

Each file ends every line with LF. Use one to eight `arg=VALUE` lines
followed by up to eight `env=NAME=VALUE` lines. The first argument must
be nonempty. Names must be unique and start with a letter or underscore,
followed by letters, digits or underscores. The 512-byte limit includes
line endings. Use printable ASCII with literal spaces and omit shell
quotes. The guest receives only the supplied entries. This example
accepts exactly the two sets of values above.

[ADR 0071](../../../docs/adr/0071-darwin-process-guest.md) records the
scope of these checks.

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
[ADR 0052](../../../docs/adr/0052-darwin-c-guest.md) explains the evidence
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
static replay. [ADR 0053](../../../docs/adr/0053-darwin-dynamic-guest.md)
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
to reject the extra record. [ADR 0054](../../../docs/adr/0054-darwin-startup-guest.md)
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

[ADR 0055](../../../docs/adr/0055-darwin-discovery-guest.md) explains
why the two programs have separate reach records. The runtime's
[standalone C example](https://github.com/exec-software/exec-anomalous-grimoire-darwin/blob/93e2377574ffc3664dea39d24b6873d5b6e8182c/readme.md#link-a-separate-c-object)
shows how to compile a compatible object and run it against the same
two libraries.
