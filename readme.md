<!-- Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
SPDX-License-Identifier: MIT -->

# Anomalous Dimension

Dimension is the application development kit for
[Anomalous](https://github.com/exec-software/exec-anomalous). Ny, Matrix, C and
C++ developers can use named operations and interpret permission decisions
without hard-coding kernel operation numbers or binary layouts. Each
**dimension** groups related interfaces, a manifest and a guide. The
manifest distinguishes tested operations from specifications.

**Status · v1-rc.1 · pre-alpha OS.** The compiler runs on Linux.
[Build C and C++](#build-c-and-c-for-anomalous) for a freestanding x86-64
vessel or a hosted executable.
Seven kernel operations have been exercised in the x86-64 Ny vessel
(supervised service) under QEMU. The [console profile](docs/integrations.md#run-a-reviewed-console-elf)
runs reviewed C and C++ programs, including the original HAG Info C
utility, with console and exit rights.
The [portability roadmap](docs/roadmap.md#production-cross-porting) tracks
the remaining C and C++ work and the [CPython C ABI checks](docs/integrations.md#check-the-cpython-built-in-table).

The Darwin C11 consumer exercises three
calls with a static archive, one dynamic library and two dynamic
libraries that initialize in dependency order. One disk runs five
separately supplied Darwin programs at different addresses. The loader
resolves an indirect dependency for four of them. Three return from
`main` after writing `Hello, Darwin!`. One chooses its write pattern
by checking the arguments and environment supplied at launch.
These tests cover specific programs. There is no general application
installer or production host.

[Support Execute Software on Ko-fi](https://ko-fi.com/execsoftware)

## Build your first program

Use an x86-64 Linux [NIL Framework](https://github.com/exec-software/exec-nilf)
SDK containing `nilcompiler`, `nilinterpreter`, `nilassembler`, `nilbuild` and
`nilstd`. An Anomalous checkout with a populated `runtime/` also supplies this
SDK for Ny and Matrix. The C and C++ commands require the newer
`nilcc` driver, tested at NIL Framework revision `dc334f5`.
With Bash 5, GNU coreutils and jq, run these commands
from the kit root.

```sh
export NIL_SDK=/path/to/sdk
./dimension list
mkdir -p build
./dimension build code/examples/hello.matrix build/hello.nil anomalous.warrant
"$NIL_SDK/nilinterpreter" --no-ai build/hello.nil
```

The [example](code/examples/hello.matrix) asks whether an unattended
agent should take an action visible to others. It prints
`Queue the outward action for review.` No kernel or network is involved.

To install a private copy of the SDK in this checkout, run
`./setup.sh --offline` with `NIL_SDK` set. Setup checks the catalog and
builds the bundled Execute project tool. Subsequent kit commands can run
with `NIL_SDK` unset. The installed interpreter is
`.execute/toolchain/nil-sdk/bin/nilinterpreter`. The equivalent explicit setup
command is `./setup.sh --no-clone --project-type nil-module`. Run
`.execute/toolchain/execute/scripts/execute.sh --help` to see the Execute
commands.

Without an SDK, `./setup.sh` can fetch `exec-software/exec-nilf` and its
pinned source units into `.execute/runtime/exec-nilf`. Run the build
command printed by setup, then rerun `./setup.sh --offline`. Existing
`.execute/runtime/exec-nil-framework` checkouts still work. Setup leaves
both layouts in place. See [ADR 0015](docs/adr/0015-nil-source-units.md)
for the source layout, SDK selection and compatibility checks.

## Build C and C++ for Anomalous

On x86-64 Linux use Clang 18 or later, GNU binutils and an LLVM NIL SDK
with the freestanding runtime archive. Check that `nilcc --help` lists
`-ffunction-sections`. The GNU Make and CMake examples also need
`-MD|-MMD`. For `-g`, Debug, RelWithDebInfo and `make cc-make`, use
[NIL dc334f5](https://github.com/exec-software/exec-nilf/commit/dc334f5eb192659fe1f47acced65f37f34d2f71d)
or a compatible driver. Set `NIL_SDK` to that SDK or install it using
the offline instructions above. To keep an older pinned SDK, set `NILCC` to the
new driver executable. `NIL_CLANG` selects a Clang executable by path.

```sh
mkdir -p build
./dimension cc -c code/examples/compare.c -o build/compare.o
./dimension c++ -c code/examples/compare.cpp -o build/bytes.o
./dimension c++ -S -emit-llvm code/examples/compare.cpp -o build/bytes.ll
```

These are freestanding x86-64 builds. C23 and C++23 are the defaults.
Use `-std=c11` or `-std=c++20` for older source, and `-fsyntax-only` for
diagnostics. Supply `-o FILE` or `-o -` for `-c` and `-S`. An unsuccessful
freestanding build preserves the previous output. Clang 18 also accepts
`-std=c++26` for experimental language features. Library support depends
on the selected headers and runtime.

Language features also depend on the selected Clang. For example, Clang
18.1.3 rejects C23 `constexpr`. With the [expanded OS](docs/integrations.md#link-a-larger-program)
and `NIL_CLANG` set to a compatible compiler, run `make cc-standards`.
The [mixed C23 and C++23 test](docs/adr/0057-mixed-language-features.md)
passed on Clang 21.0.0.

Use `<assert.h>` or `<cassert>` for runtime checks. Failed assertions
report the source location, function and expression to the console
before aborting. Define `NDEBUG` to disable evaluation. See
[assertion behavior](docs/adr/0047-assertions.md).

The C and C++ examples above exchange a bounded byte count
through C linkage. They are components of the [guest test](docs/adr/0025-clang-vessel-builds.md).

For [GNU Make projects](docs/integrations.md#use-gnu-make-in-a-c-or-c-project),
set `CC` to the kit's `dimension cc --make` and `CXX` to
`dimension c++ --make`. Supply an absolute path to `dimension` when
the project builds from another directory. To compile and link the
[line filter](code/examples/lines.c) with a single command, run
`./dimension cc --make code/examples/lines.c -o build/lines.elf`
with the installed binding or `ANOMALOUS_ROOT` set.

For CMake projects, use the [CMake toolchain](docs/integrations.md#build-an-application-with-cmake).
The [word counter](code/examples/count) links a C static library to a
C++23 `main()`. After installing the pinned entry once, you can compile
and link without an OS checkout.

```sh
ANOMALOUS_ROOT=/path/to/exec-anomalous ./dimension vessel-install
cmake -G Ninja --toolchain "$PWD/code/kit/anomalous.cmake" -S code/examples/count -B build/count
cmake --build build/count
```

Debug and RelWithDebInfo builds keep source information beside the
guest ELF. Use [`vessel-addr2line`](docs/integrations.md#resolve-native-addresses)
to resolve an address to a C or C++ source location on the host.

To use the native entry, implement `int32_t anomalous_main(void)` once.
Include [vessel.h](code/anomalous.rite/vessel.h) before the definition
so C++ uses C linkage. Both direct and CMake links use the installed
binding when `ANOMALOUS_ROOT` is unset. Set it to a trusted, assembled
Anomalous checkout to use its Ny vessel sources directly.

```sh
./dimension c++ -c code/examples/vessel.cpp -o build/vessel.o
./dimension vessel-link -o build/vessel.elf build/vessel.o
readelf -lW build/vessel.elf
```

For existing C and C++ programs, select the signature already in the source.
`--main-void` calls `int main(void)`. For `int main(int, char **)`, use
`--main NAME`. By default the program receives one writable name and
a terminating null pointer. Add [`--startup`](#pass-arguments-and-named-files)
to supply additional arguments. The linker cannot infer a prototype
from an object file.

```sh
./dimension cc -c code/examples/hello.c -o build/hello.o
./dimension vessel-link --main-void -o build/hello.elf build/hello.o
```

The static ELF uses the OS entry, a Ny bridge, NIL's freestanding archive
and the vessel memory map. The linker accepts C or C++ objects and
static archives. The entry may live in an archive. Supply a path or use
`-L build/libs -lcounter` to select `build/libs/libcounter.a`. See
[ADR 0033](docs/adr/0033-explicit-archive-search.md) for search order.
The linker rejects unresolved calls, unsupported sections and an image
larger than the OS budget. To boot the linked program, use
a [console-enabled OS checkout](docs/integrations.md#run-a-reviewed-console-elf).
After reviewing your build, record its digest and run the exact ELF.

```sh
approved=$(sha256sum < build/hello.elf | cut -d' ' -f1)
./dimension vessel-run --sha256 "$approved" build/hello.elf
```

The command prints `Hello from Anomalous Dimension!` after the OS has
released the task. A program may exit silently or make up to 15 writes
of 511 UTF-8 bytes each. See [ADR 0024](docs/adr/0024-console-vessel.md)
for the grant, exit status and failure behavior.

For a Linux executable use `--host` first. That selects the local C and C++
libraries. For example, run the included console program with these commands.

```sh
./dimension cc --host code/examples/hello.c -o build/hello-c
./build/hello-c
```

If you already have a reviewed console disk, use the **disk** digest with
`./dimension vessel-replay --sha256 "$DISK_SHA256" program.img`.
[Replay](docs/integrations.md#replay-a-reviewed-console-disk) needs only
Bash, Python 3 and QEMU on x86-64 Linux.

### Compile with floating-point registers

Add [`--x87-sse2`](docs/integrations.md#use-floating-point-arithmetic)
when compiling C and C++ for the dedicated floating-point loader. Link
with `--large` or `--expanded`. Use one CPU profile per disk. The default
remains general registers only. Run `make cc-hag-fp` to exercise the
original HAG long double regression without its integer substitution.
The same profile provides [scalar math](docs/adr/0066-scalar-math.md)
and [decimal output](docs/adr/0067-floating-format.md) for C and C++.
Try the [statistics example](docs/integrations.md#summarize-measurements)
to read decimal and hexadecimal measurements and compute the mean and
population standard deviation.

### Launch several programs in one boot

Use [the post-boot loader](docs/integrations.md#launch-programs-after-boot)
to approve up to eight different ELFs together. After the kernel starts,
`vessel-launch` delivers your selection in order. You can repeat programs
and change the order without rebuilding the disk. Every task gets a fresh
address space. The command releases output only after the last task has
exited and the kernel has accounted for all memory.

For a small program close to its code limit, try
[`--compact-headers`](docs/integrations.md#reduce-the-code-used-by-ny-requests)
at link time. It shares the code for preparing Ny requests.

For larger ports, choose [a memory layout](docs/integrations.md#link-a-larger-program)
at link time. `--large` provides 32 KiB for code and constants, 8 KiB of
state and a 16 KiB arena. `--expanded` provides 128 KiB for code and
constants, 640 KiB of state, a 256 KiB arena and a 64 KiB stack.
Programs using all three layouts can share a post-boot disk.

C globals and C++ `constinit` objects can start with nonzero values,
including pointers to tables and functions. Each launch restores its own
copy. The initializer and its padding count toward both the code and state
limits. See [initialized state](docs/integrations.md#initialize-writable-state)
for examples, including the optional GNU integer atomic checks.

### Read a launch snapshot

Pass `--input FILE` before the program that should receive it. Read
`stdin` directly or open `"input"` with mode `"rb"` from C or C++.
The [line filter](code/examples/lines.c) uses `getchar`, `fprintf` and
`fputs` without a platform-specific filename. Both output streams share
one console. See [standard streams](docs/integrations.md#use-standard-streams). The [C++ example](code/examples/inspect.cpp)
counts bytes and sums their values. A second launch can use a different
file or omit it entirely. Each attachment is a private copy of up to
64 KiB. See [the commands and OS revision](docs/integrations.md#supply-a-file-to-one-launch).

The [total example](code/examples/total.cpp) reads signed decimal integers
from a document of up to 256 bytes. It uses `std::isspace` to separate
fields and `std::from_chars` to parse them without a trailing NUL. It
formats the 64-bit sum with `std::to_chars`. Either C++ header profile works.

### Pass arguments and named files

Link with `--startup --main delta` to give a program a writable `argv`,
an explicit environment and up to eight read-only files per launch. Use
`--arg`, `--env`, `--file` and `--input` before each executable. Everything
shares one 64 KiB snapshot, including names and framing. Use the launcher
from this kit for programs linked with `--startup`.

The [file comparison example](docs/integrations.md#pass-arguments-environment-values-and-named-files)
uses a C++ entry point, a C routine that reads `TOLERANCE` with `getenv`
and an exit handler that reports the result. Run `make cc-startup` to
compare it with Linux.

With `--expanded --startup --writable`, use `tmpfile()` for scratch space.
[Save a binary result](docs/integrations.md#save-a-binary-result) of up to
4,096 bytes using `--output NAME PATH` or `--stdout-file PATH`. With the
[ELF3 loader](https://github.com/exec-software/exec-anomalous/pull/93),
replace `--writable` with `--writable-64k` for up to 65,536 bytes and all
15 console writes. A failed session leaves the previous result in place.

The [UTC example](docs/integrations.md#format-a-utc-timestamp) uses the
same startup environment to format a timestamp. Pass a fixed Unix time
with `--env ANOMALOUS_UTC=1609459200.123`. The console has no live clock.

### Existing C programs

Run [the zpipe compression test](docs/integrations.md#compress-and-recover-a-file)
with the zlib sources from Nibz. An unchanged C filter compresses a
65,280-byte file on Anomalous and restores it during the next boot.
The test compares both files with Linux, then checks a full 64 KiB
result, an oversized result and a damaged input stream.

Use `make cc-hag` to compile the original HAG Info C utility and compare
the output with a hosted build. Run `make cc-hag-vessel` to boot its
ELF under the [dedicated OS test profile](docs/adr/0023-hag-info-vessel.md).
With `make cc-hag-snapshot`, the same C source reports a captured PCI
vendor and device from a file supplied at launch.
The [HAG registry test](docs/integrations.md#cross-compile-the-hag-driver-registry)
links the original C driver selector with a C++ frontend. It reads
a six-byte record from standard input and scores test callbacks.
The [word-frequency tool](code/tests/hag/words/main.cpp) combines
the original HAG C allocator with a C++23 reader. Run
`make cc-hag-words` to compare its output with the hosted program.
Run [`make cc-hag-usage`](docs/adr/0064-hag-memory.md) to measure the
arena and observe stack writes under pressure.
Run [the standalone allocator regression](docs/integrations.md#run-the-standalone-hag-allocator-regression)
to compare successful allocation and a nested error exit with Linux.
Linux A2E can also select this compiler
for its C delivery guest. See the [integration guide](docs/integrations.md#compile-an-existing-c-application)
for checkouts, commands and the limits of each test.

The [NDK sample](docs/integrations.md#compile-the-ndk-example-as-native-c)
also builds unchanged as native Anomalous C. It calls `write` on standard
output. This path compiles its source without an Android runtime.

### Library coverage

| Environment | Tested facilities |
| --- | --- |
| Host | Installed libc and C++ library, including ranges, vectors and C++23 `string_view::contains`. |
| Freestanding C | Clang resource headers, checked arithmetic, all 14 C23 `<stdbit.h>` operations, 22 string and memory functions, and allocation with resizing and reuse. |
| Sorting and search | [`qsort` and `bsearch`](docs/adr/0040-sort-and-search.md) for arbitrary record widths in C and both C++ header profiles. |
| Integer parsing | C23 binary, octal, decimal and hexadecimal input, end pointers and range errors. Both C++ header profiles expose the same seven conversions in `std`. |
| Character processing | All 14 `<ctype.h>` and `<cctype>` functions in the C locale, including `isblank`, `isspace` and `tolower`. |
| C++ integer ranges | `<charconv>` supports `from_chars` and `to_chars` for 11 integer types, bases 2–36 and constant evaluation. [ADR 0030](docs/adr/0030-integer-ranges.md) describes the `std::errc` subset. |
| Standard streams | `stdin`, `stdout`, `stderr`, `getchar`, `fwrite`, `fputc`, `putc`, `fputs`, `fprintf`, `vfprintf` and `fflush` in C and both C++ header profiles. |
| [Nonlocal jumps](docs/adr/0069-nonlocal-jumps.md) | `setjmp` and `longjmp` support error recovery within a live call chain, including HAG's allocator test runner. |
| [Program termination](docs/adr/0043-program-termination.md) | `exit`, `quick_exit`, `_Exit`, `abort`, `EXIT_SUCCESS` and `EXIT_FAILURE`. Each task can register 32 normal and 32 quick handlers. |
| [File descriptors](docs/integrations.md#use-file-descriptors) | Use `open`, `read`, `write`, `lseek`, `fileno` and `close` on the standard streams and four shared file slots. |
| Vessel console | `printf`, `vprintf`, `puts`, `putchar`, `snprintf` and `vsnprintf` for text and integers. With `--x87-sse2`, format doubles with `%f`, `%e`, `%g` and uppercase variants. |
| Launch input | Four independent read cursors with block, byte and line reads, seeking, EOF and error handling in `<stdio.h>` and the kit's `<cstdio>`. |
| [Startup](docs/adr/0060-console-startup.md) | Up to 63 extra arguments, 32 environment entries and eight named files. `getenv` and `std::getenv` see only explicitly supplied values. |
| [Calendar time](docs/adr/0062-utc-calendar.md) | `<time.h>` and `<ctime>` support signed 64-bit Unix seconds, UTC dates, ISO weeks and C-locale formatting. Clock reads require an explicit launch sample. |
| [C++ static lifetimes](docs/integrations.md#initialize-c-objects-before-main) | With a compatible NIL driver, globals run before `main`, local statics initialize on first use and up to 32 static destructors interleave with C exit handlers. Guards assume one thread. |
| [Floating-point ABI](docs/adr/0065-x87-sse2.md) | Opt in to scalar float, double and extended-precision long double arithmetic, including `difftime`, square roots, rounding, classification, signs and extrema. [Numeric input](docs/adr/0068-floating-input.md) supports `strtod`, `strtof` and `atof`. |
| Freestanding C++ | `<cstddef>`, `<cstdint>`, `<cstring>`, allocation in `<cstdlib>`, and `<new>` with ordinary, nonthrowing, aligned and placement forms. |
| [C++ console output](docs/integrations.md#write-to-the-console-in-c) | C++17 and later support narrow text, decimal integers and flushing with `std::cout`, `std::cerr` and `std::clog`. The GNU profile also accepts strings and string views. |
| Optional GNU C++ | Tested libstdc++ 13 and 14 with arrays, spans, sorting, integer limits, accumulation, tuples, `std::byteswap`, `optional::transform`, narrow `std::string_view` and `std::string`, integer `std::to_string`, [`std::deque`](docs/adr/0082-gnu-deque.md), `std::vector`, `std::unique_ptr` and `std::make_unique`. |

One console call can send up to 511 bytes of NUL-free UTF-8 to a
host that has granted the console right. On failure, character, string
and formatted output functions return `EOF`. A failed `fwrite` returns
zero elements and sets the stream error. A failed `write` returns `-1`.
Use `snprintf` for a caller-owned buffer. See [ADR 0022](docs/adr/0022-c-entry-and-console.md) for the
supported conversions and entry contracts.

Include `<stdlib.h>` in C or `<cstdlib>` in C++. Returning from the entry
or calling `exit` runs `atexit` handlers in reverse registration order.
`quick_exit` runs only `at_quick_exit` handlers. `_Exit` skips all handlers.
Return from `main` for normal C++ automatic destruction. The transcript
records the full signed status. The shell receives its low eight bits.

The [readings example](code/examples/readings.c) uses `strtol` with base
zero and checked addition to total four fields. It prints `Total = 42`.
For a checked conversion, clear `errno` first, check that the end pointer
advanced and handle `ERANGE` before using the value. Each new task starts
with its own zeroed error cell. See [ADR 0028](docs/adr/0028-integer-conversions.md).

```sh
./dimension cc -c code/examples/readings.c -o build/readings.o
./dimension vessel-link --main-void -o build/readings.elf build/readings.o
```

**Ny, C and C++ share one arena.** Its capacity is 4 KiB by default,
16 KiB with `--large` and 256 KiB with `--expanded`.
A call to `free` or `delete`
makes the released slots available to subsequent C and C++ allocations.
Ny keeps its own live objects until the context ends. Requests use 16-byte
slots, so fragmentation and alignment can limit the largest available
block. On exhaustion, C allocation and `new (std::nothrow)` return null.
On exhaustion, ordinary `new` throws `std::bad_alloc` with `--exceptions`.
Otherwise it invokes the NIL failure hook.

The [C storage example](code/examples/storage.c) copies a fixed-width
reading with `strndup`, grows the string with `realloc` and frees it
after use. Keep the original pointer until a nonzero resize succeeds.
The example repeats 320 times in one context. Run `make cc` to execute
it under the Linux test entry, or link its vessel image with the OS checkout.

```sh
./dimension cc -c code/examples/storage.c -o build/storage.o
./dimension vessel-link -o build/storage.elf build/storage.o
```

To use selected GNU headers from a matching Ubuntu installation, pass
`--libstdc++` first. The kit uses `g++` to locate headers and Clang to
compile the program. Try the [trimmed sum example](code/examples/samples.cpp).

```sh
./dimension c++ --libstdc++ -c code/examples/samples.cpp -o build/samples.o
./dimension vessel-link -o build/samples.elf build/samples.o
make cc-gnu
```

The [C++23 log reader](docs/integrations.md#parse-log-records-with-gnu-string-views)
uses the same profile and the large layout. Run `make cc-string-view`
with the matching OS checkout to test it. The [A2E pattern adapter](docs/integrations.md#run-the-a2e-pattern-adapter)
runs the original C++ application with GNU deque support and binary output.
The [percentile reader](docs/integrations.md#calculate-percentiles-with-a-gnu-vector)
sorts up to 4,096 readings in a vector. Run `make cc-vector` to test it.

For text that must survive a change to its input, use `<string>` with
the GNU profile. Run `make cc-string` to check copies, moves, growth,
integer formatting and storage reuse. The [binding classifier](docs/integrations.md#build-the-nil-binding-classifier)
uses an existing NIL compiler header to parse type names from `argv`.

For a custom header installation, set both variables below. They select
the GNU profile for all freestanding C++ compilations in that environment.

```sh
export ANOMALOUS_GXX_INCLUDE=/usr/include/c++/13
export ANOMALOUS_GXX_CONFIG=/usr/include/x86_64-linux-gnu/c++/13
make cc
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
```

The GNU profile adapts temporary header copies for the vessel's
register rules and [allocation functions](docs/adr/0041-gnu-vector.md).
It disables the Linux wide-character dependency for
[GNU string views](docs/adr/0039-gnu-string-view.md). It leaves the
installed library untouched. Both profiles use the kit's `<cstdio>`,
integer `<charconv>` and `<cstdlib>` operations. Use
`c++ --make --libstdc++` or configure CMake with
`-DANOMALOUS_GNU_HEADERS=ON` to select the
[combined headers](docs/adr/0042-gnu-project-headers.md).
Enable [C++ runtime type information](docs/integrations.md#identify-c-objects-at-runtime)
with `--rtti` for `typeid` and `dynamic_cast`.
For [C++ exception handling](docs/integrations.md#catch-c-exceptions)
use `--exceptions --x87-sse2` and link with `--expanded`.
With GNU 13 or 14 headers, the [inventory example](docs/integrations.md#recover-from-container-errors)
catches invalid indexes and continues processing the batch.
[Measure stack writes](docs/integrations.md#measure-stack-writes) during
initialization, execution and shutdown with the linker’s `--stack-usage` option.
Use [`--heap-usage`](docs/integrations.md#measure-live-and-peak-heap-use)
to measure the bytes still allocated at exit and the most held at once.
Use [`--arena-usage`](docs/integrations.md#measure-arena-reservations) to
report bytes reserved in the shared Ny region at application exit.
Hosted I/O and the full C and C++ standard libraries remain outside this profile. See
[ADR 0026](docs/adr/0026-vessel-standard-library.md) for library selection
and [ADR 0021](docs/adr/0021-vessel-storage-reuse.md) for the allocation
rules and QEMU checks.

## Try a permission check

An unattended agent can rearrange a window, but starting a program requires
approval. An application can check this rule before offering to queue a launch.

With the [NIL SDK](https://github.com/exec-software/exec-nilf)
installed, set `NIL_SDK` to the directory containing `nilcompiler` and
`nilinterpreter`. From the repository root, create `build/` with
`mkdir -p build` and save this example as `build/example.ny`.

```ny
module warrant_demo
import anomalous.warrant

fn main() -> i32
    println(link_name(link_connect))
    if not unattended_may(consequence_execute) then
        println("Wait for approval")
    end if
    return 0
end fn
```

Compile the example with the [warrant module](code/anomalous.warrant/open.ny)
and run it locally. No Anomalous guest is required.

```sh
"$NIL_SDK/nilcompiler" --no-bundle -o build/example.nil \
    code/anomalous.warrant/open.ny build/example.ny
"$NIL_SDK/nilinterpreter" --no-ai --strict-bounds build/example.nil
```

```text
connect
Wait for approval
```

The result is a prediction. Only the host can grant permission. If the host
refuses a request, display the verdict’s `because` field and offer its `remedy`
when `is_grantable` returns true.

## Build the interfaces

To compile the rite and warrant modules as NIL libraries, run this from the
repository root.

```sh
mkdir -p build
for name in rite warrant; do
    "$NIL_SDK/nilcompiler" --emit-library --emit-binary-nil --no-bundle \
        -o "build/$name.nillib" "code/anomalous.$name/open.ny"
done
```

The [rite declarations](code/anomalous.rite/open.ny) depend on host bindings.
The [rite manifest](code/anomalous.rite/dimension.nildata) records seven
operations exercised by the [QEMU fixture](docs/adr/0003-vessel-links.md),
including `port_declare`, `endpoint_send` and `endpoint_receive`. The
[warrant manifest](code/anomalous.warrant/dimension.nildata) records the
limits of local checks. See [Choose a dimension](#choose-a-dimension) for
Matrix, C and C++ support and the other modules.

## Build a package for Reactor

An application can offer several independent modules. In the
[Studio declaration](code/examples/studio.nildata), a person can place the
editor and preview together, place the editor alone, or find an export verb
with no card. A second [package](code/examples/tools.nildata) has no view at
all. These hosted previews use the Lambda package model. The guest ABI,
normal launch and system-wide settings service remain in development.

```sh
./dimension reactor code/examples/studio.nildata
./dimension palette code/examples/studio.nildata proofread
./dimension build code/examples/tools.ny build/tools.nil anomalous.application
"$NIL_SDK/nilinterpreter" --no-ai build/tools.nil -- "one two three"
```

The palette finds `place.example.studio.preview`. The [Reactor host API](code/anomalous.reactor/readme.md)
checks the current desk before it places cards. The optional Lambda
adapter can add a whole view while keeping the desk's existing cards.
The [hosted workbench strip](code/anomalous.reactor/readme.md#select-a-workbench)
selects a project or a child view with its own UNIBAR context.
The [native guest check](docs/integrations.md#native-uniscreen-controls)
covers search and shortcuts for built-in instruments.

The last command prints `3`. See the [application guide](code/anomalous.application/readme.md)
for typed inputs, context, capabilities and the optional Lambda checks.
The [Matrix example](code/examples/settings.matrix) keeps settings in
memory. A trusted Linux host can also opt into
[durable settings](code/anomalous.settings/readme.md). For native workers
and shared stores, use `open_portable_settings` and run `make portable-settings`.

## Edit a local text file

A trusted Linux host chooses the directory and authorizes access to the
file. Use [anomalous.editor](code/anomalous.editor/readme.md) to edit up
to 1 MiB of UTF-8 text, check for external changes and inspect the save
result. The [Matrix example](code/examples/editor.matrix) takes an
absolute directory as its only argument. Run it in a fresh directory
alongside the Ny checks with `make editor`. Use a Linux NIL SDK with
verified rooted I/O, such as `7666887` or `49977115`.

For a client that already talks to a document service,
[anomalous.document](code/anomalous.document/readme.md) can match a
save reply to the pending revision without opening a file.

## Keep applications available across restarts

Use the [inventory API](code/anomalous.inventory/readme.md) inside a trusted
Linux host. Review a complete set of builds, publish the change and recheck
the objects before restoring a menu. Updating a build retires old menus
and inventory-bound approvals, even when the public version stays the same.

```sh
make inventory
./dimension stage build/inventory-include anomalous.inventory
```

After the host closes an existing inventory, use
`./dimension inventory DIRECTORY SCOPE_ID` to list its saved references.
Inspection never launches a program or grants an action.

## Review permissions

The [permission hub](code/anomalous.permissions/readme.md) lists known
requests and current grants supplied by a trusted host. It can direct
a person to review a request or to review revocation of an existing
grant. Those destinations are separate. Following a link leaves the
permission unchanged until the host authorizes a decision.

Run `make permissions` to exercise the Ny and Matrix clients and the
[review example](code/examples/permissions.ny).

## Authorize a hosted action

A trusted host can approve **one use of one verb** for a principal, session,
placement and target generation. See the [Fission example](code/examples/fission.ny)
for separate rules for guest status, start, pause, resume and shutdown.
The example reads a declaration and exercises decisions without starting a VM.
The optional [live checks](docs/integrations.md#live-fission-guests) boot
two disposable guests and verify that an approval cannot follow a replaced guest.

```sh
make admission
FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission make fission
```

The [host API](code/anomalous.admission/readme.md) spends the approval on
the first attempt, including a refused attempt. Linux A2E can separately
[compare Fission transitions and warrant checks](docs/integrations.md#fission-and-a2e).
The kernel can also withdraw a right on a running supervised channel.
There is no automatic connection between these hosts and kernel grants.

For [Storage Cleanup](code/anomalous.cleanup/readme.md), a person or
Atoma can request a local estimate. Applying the reviewed preview needs
separate approval and a person present. Run `make cleanup` to exercise
both decisions without touching storage.

For [Covenant](code/anomalous.covenant/readme.md), authorize a local
package check separately from an update or rollback. Each change needs
the reviewed plan digest, the live environment generation and a person
present. Run `make covenant` to check the decisions without changing an
installation.

For [hardware observations](code/anomalous.hardware/readme.md), a host
can disclose boot display geometry, Radeon BAR0 visibility, PCIe
resources, a clock measurement, AHCI link counts or the result of a DMA
check. Each reading has its own permission. Run `make hardware` to check
captured records without accessing any device.

For [network observations](code/anomalous.network/readme.md), approve
a device report, an IPv4 lease or one ordered firewall report separately.
Run `make network` to check real boot records offline. The host selects
the observation. No socket or policy change is available through this API.

Use [Atom presentation](code/anomalous.presentation/readme.md) to check
a control's shape, pointer target and keyboard focus order. Run
`./dimension presentation` for a [headless example](code/examples/presentation.ny).
The host supplies the layout and input and remains responsible for drawing
and dispatch. See the [integration guide](docs/integrations.md#atom-presentation).

The [desk command catalogue](code/anomalous.desk/readme.md#commands-and-shortcuts)
lets a shell search action titles and keywords, show disabled commands
and validate shortcut changes together. Resolve the enabled ID on the
current desk and check authorization again before dispatch.

Atoma is the default agent on Anomalous. See the [Atoma integration
guide](docs/integrations.md#atoma) for readiness, platform authorization
and the current limits of native execution.

## Guide a person through a task

[Tutor](code/anomalous.tutor/readme.md) lets an assistant suggest a
known guide. The host displays each instruction beside a current,
enabled control and checks the person's own action before advancing.
Try the [two-step menu](code/examples/tutor.ny) or run `make tutor` to
exercise both Ny and Matrix, including cancellation and replay.

## Connect two cards

```sh
make wiring
LAMBDA_ROOT=/path/to/exec-lambda DIMENSION_CONSUMERS=1 ./code/tests/wiring.sh
```

A host can approve a Studio draft for Preview, or the CPU card's usage
reading for Signal's Peak card. A saved layout cannot authorize either
transfer. [The wiring API](code/anomalous.wiring/readme.md) checks the
live connection and both endpoint sessions again before releasing a value.
[The Oculus test](docs/integrations.md#headless-oculus-wiring) drives
the real desk controls without opening a display.

## Share one property with an assistant

```sh
./dimension reactor code/examples/studio.nildata theme
make properties
```

Reactor finds the editor's public theme declaration. The Linux check
runs a Ny host, a writer and a read-only assistant in separate processes.
It checks sender credentials, a disconnected writer's queued edit, expiry
and reopening a saved value with fresh authorization. See the
[properties guide](code/anomalous.properties/readme.md) for the API,
test policy and host responsibilities. This check uses Python 3 on Linux.

## Restore a desk in an external project

[Workbench](code/examples/workbench.ny) joins a checked Studio declaration,
the desk API and a persistent preference. Each launch creates a new desk.
The shell remembers the view by package and profile. Try the following
commands in Bash with `NIL_SDK` set to an absolute SDK directory.
The helper requests a separate `.nil` file on drivers that bundle by default.

```bash
mkdir -p build
project=$(mktemp -d "$PWD/build/workbench.XXXXXXXX")
mkdir -p "$project/code/examples"
cp code/examples/workbench.ny code/examples/studio.nildata "$project/code/examples/"
cp code/examples/nil.project.nildata "$project/"
./dimension stage "$project/dimensions" anomalous.application anomalous.desk anomalous.settings
source code/kit/nilbuild.sh
dimension_nilbuild_options "$NIL_SDK"
(
    source code/kit/nilbuild.sh
    dimension_nilbuild_options "$NIL_SDK"
    cd "$project"
    "$NIL_SDK/nilbuild" build --project nil.project.nildata --sdk "$NIL_SDK" "${nilbuild_flags[@]}"
    mkdir -m 700 state
    "$NIL_SDK/nilinterpreter" --no-ai build/workbench.nil -- create "$PWD/state" default
    "$NIL_SDK/nilinterpreter" --no-ai build/workbench.nil -- select "$PWD/state" a2e focus
    "$NIL_SDK/nilinterpreter" --no-ai build/workbench.nil -- show "$PWD/state" default
    "$NIL_SDK/nilinterpreter" --no-ai build/workbench.nil -- show "$PWD/state" a2e
)
```

The last two processes report `edit` for `default` and `focus` for `a2e`.
These names represent sample contexts. The example runs entirely on the
Linux host. It never starts a compatibility runtime. An unknown or removed
view is refused without replacing the saved preference.

`stage` checks the selected exports and creates a **new** include directory
with regular Ny sources, manifests, license and notice. It refuses an existing
destination. The [project](code/examples/nil.project.nildata) sets `includePaths`
to `dimensions` so `nilbuild` resolves `anomalous.desk` as `anomalous/desk.ny`.
The [integration guide](docs/integrations.md) covers Djinn and the optional
desktop and language checks.

## Choose a dimension

| Dimension | What you can use | Where it runs |
| --- | --- | --- |
| [anomalous.admission](code/anomalous.admission/readme.md) | Check, consume or revoke a scoped approval | Ny and Matrix · trusted host |
| [anomalous.application](code/anomalous.application/readme.md) | Validate packages, find modules, select layouts, check arguments and plan verbs | Ny and Matrix · hosted preview |
| [anomalous.cleanup](code/anomalous.cleanup/readme.md) | Approve a storage preview or one attended cleanup | Ny · trusted host |
| [anomalous.covenant](code/anomalous.covenant/readme.md) | Authorize a local package check or one reviewed update or rollback | Ny and Matrix · trusted host |
| [anomalous.desk](code/anomalous.desk/readme.md) | Inspect shapes and ports, select, reorder or close desks, search commands and remap shortcuts | Ny and Matrix · hosted preview |
| [anomalous.hardware](code/anomalous.hardware/readme.md) | Read a checked hardware observation under a one-use approval | Ny and Matrix · trusted host |
| [anomalous.editor](code/anomalous.editor/readme.md) | Open, edit and save bounded UTF-8 files in a host-selected directory | Ny and Matrix · trusted Linux host |
| [anomalous.inventory](code/anomalous.inventory/readme.md) | Remember installed builds and bind menus and approvals to verified editions | Ny · trusted Linux host |
| [anomalous.network](code/anomalous.network/readme.md) | Read a captured device, address or firewall report under a one-use approval | Ny and Matrix · trusted host |
| [anomalous.presentation](code/anomalous.presentation/readme.md) | Inspect Atom surfaces, test pointer hits and resolve keyboard focus | Ny and Matrix · hosted preview |
| [anomalous.permissions](code/anomalous.permissions/readme.md) | Inspect known requests and grants and resolve a human review destination | Ny and Matrix · trusted host |
| [anomalous.properties](code/anomalous.properties/readme.md) | Bind one declared property to a revocable person or agent session | Ny · trusted host |
| [anomalous.reactor](code/anomalous.reactor/readme.md) | Find installed cards and resolve a layout for the active desk | Ny · trusted host |
| [anomalous.settings](code/anomalous.settings/readme.md) | Share typed, versioned preferences within an explicit scope | Ny and Matrix · trusted Linux host, memory or disk |
| [anomalous.tutor](code/anomalous.tutor/readme.md) | Discover a guide and match each step to a person using the current control | Ny and Matrix · trusted host |
| [anomalous.wiring](code/anomalous.wiring/readme.md) | Approve, deliver and revoke text or usage readings between live cards | Ny · trusted host |
| [anomalous.warrant](code/anomalous.warrant/readme.md) | Name links and consequences, preview policy, read a verdict | Ny, Matrix, C11, C++20 · local |
| [anomalous.document](code/anomalous.document/readme.md) | Validate bounded text and match a save reply while editing continues | Ny, Matrix · local |
| [anomalous.rite](code/anomalous.rite/readme.md) | Write text, read session input, yield, fill a rectangle, declare a port, send and receive | Ny and Matrix · native vessel host. C11 and C++20 · checked callback adapter |

The optional [folder picker](code/anomalous.folder/readme.md) lets a
hosted Ny or Matrix application request a folder from a window. The
returned selection carries no filesystem permission. Inspect the
contract with `./dimension show anomalous.folder`. Explicit `build` and
`stage` requests need an SDK that exposes `nil.std.ui.choose_folder`.
Existing applications and the default catalog do not depend on the picker.

The optional [anomalous.html](code/anomalous.html/readme.md) source preview
can open explicit HTTP and HTTPS addresses through `load_web`. It
requires a separate Linux host SDK, WebView provider and web sources.
Its dependencies are outside the pinned catalog. Inspect the contract with
`./dimension show anomalous.html`. To build a browser card, follow the
[host setup](code/anomalous.html/readme.md#build-and-verify) and request
`anomalous.html anomalous.application` explicitly in `build` or `stage`.
For persistent website data, request
[anomalous.html.profile](code/anomalous.html.profile/readme.md). It includes
the base HTML module and needs a profile-capable SDK and provider.

For the x86-64 guest, the [Darwin C declarations](code/interop/darwin/readme.md)
cover `write`, `__error` and `_exit`. The kit's C11 consumer sees −1 and
errno 9 after an invalid write, writes ten bytes to stdout with errno
still 9 and exits with status zero. Run `make darwin` to check the object
without a vendor SDK. [Boot the same consumer](code/interop/darwin/readme.md#boot-the-c-consumer)
with `make darwin-guest` for a static link, `make darwin-dynamic-guest`
for one dynamic library or `make darwin-startup-guest` for two libraries
with a rebased pointer and ordered initializers. Run
[`make darwin-discovery-guest`](code/interop/darwin/readme.md#two-external-programs-on-one-disk)
to boot both the original consumer and a second program that imports
only `write` and `_exit`. To try a C program that imports only `write`,
run [`make darwin-main-guest`](code/interop/darwin/readme.md#return-from-main).
Run [`make darwin-writes-guest`](code/interop/darwin/readme.md#write-the-greeting-in-three-calls)
to check three consecutive writes of 7, 6 and 2 bytes.
Run [`make darwin-process-guest`](code/interop/darwin/readme.md#read-arguments-and-environment-entries)
to pass two sets of arguments and environment entries to one executable.
In all three cases the runtime passes the return value of `main` to `_exit`.

Ny and Matrix import the same public module. The [C example](code/examples/hello.c)
uses a local console callback and needs only a C11 compiler.

```sh
mkdir -p build
cc -std=c11 -Wall -Wextra -Werror -Icode code/examples/hello.c -o build/hello
./build/hello
```

## Check what exists before depending on it

```sh
./dimension show anomalous.rite
./dimension reach anomalous.rite endpoint_send
./dimension reach anomalous.rite input_read
./dimension json anomalous.document
./dimension check
```

The two reach queries print `proven` and `specified` respectively.
**Proven** describes the documented test environment. **Specified** identifies
a contract whose operation the kit cannot perform. A manifest also lists
limitations under `reach.open`. None of these claims grants permission.
The kernel decides which calls an admitted vessel may make.

`reach` exits 0 for either known classification, 1 for `unknown` or an error.
Check the returned word when selecting a feature. `json` emits the validated
manifest for tooling. `check` compares each version pin and public function
with compiler reflection. `build` accepts a Ny or Matrix entry point, an
output path and one or more dimension names. Choose a `.nil` file for a
hosted program. Include `--reflect` before the names to add the runtime
manifest reader, or use that switch alone for a metadata tool.

For a freestanding x86-64 vessel object, choose a `.o` file.
Hosted dimensions require `.nil` output. The following
builds the same Matrix probe used in the native link checks.

```sh
./dimension build code/tests/languages/rite.matrix build/probe.o anomalous.rite
```

The object still requires the native runtime, a vessel entry point and host
admission. The hosted reader relies on the standard library, so `--reflect`
is available only for `.nil` output.

## Verification and support

- [Build, test and package the kit](contributing.md)
- [Manifest contract and runtime reflection](code/readme.md)
- [Design and qualification evidence](docs/adr/0001-verify-dimension-reach.md)
- [Guest permission checks](docs/adr/0003-vessel-links.md) · [Settings recovery](docs/adr/0004-hosted-settings.md)

## Project information

[Contributing](contributing.md) · [Report a security issue](security.md) · [Contributors](contributors.md) · [MIT license](license) · [Notices](notice.md)

## Source package

[Package Dimension with Djinn](docs/djinn.md).
