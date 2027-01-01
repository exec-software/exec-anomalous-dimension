<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Building against other Anomalous projects

Use the [external workbench](../readme.md#restore-a-desk-in-an-external-project)
to exercise application discovery, desk selection and durable preferences
together. The compatibility checks below use separate runtimes. None
changes the installed SDK or grants an application permission to run.

## Use GNU Make in a C or C++ project

Set the standard compiler variables to the [Dimension driver](../dimension)
with `--make` first. Use the installed Ny binding or set `ANOMALOUS_ROOT`
as described below. The [counter](../code/examples/count/Makefile) uses
Make's built-in C and C++ compile rules, GNU ar and dependency files.
Use the [compiler prerequisites](../readme.md#build-c-and-c-for-anomalous)
and the default headers for this first build. The single-command example below
also needs a driver that supports `-g`.

Make and CMake run commands in other directories. Use absolute paths
for any `NIL_SDK`, `NILCC` or `ANOMALOUS_ROOT` overrides. Leave them
unset to use the installed kit.

```sh
mkdir -p build/make-count
cp -R code/examples/count/. build/make-count/
make -C build/make-count CC="'$PWD/dimension' cc --make" CXX="'$PWD/dimension' c++ --make"
readelf -lW build/make-count/count
```

In a project of your own, set `LDFLAGS="--main myprogram"` for a main
function taking argc and argv. Use `--native` for `anomalous_main`. The
default is a no-argument main. Supply `-o` for links. The output may have
an `.elf` suffix or no extension. Explicit `-c` and `-S` accept one source.
With `-MD` or `-MMD` the driver derives a missing `.d` file from the
output path. Use these switches at compile time.

For a short project the same driver can compile and link in one command.

```sh
./dimension cc --make -g code/examples/count/main.cpp code/examples/count/counter.c -o build/count.elf
```

A link selects C for `.c` and C++ for `.cpp`, `.cc`, `.cxx`, `.c++` and
`.C`. All source files in that command share the compiler flags. Compile
separately for different language-specific flags. Standalone compile
phases use the explicitly selected compiler. See [ADR 0037](adr/0037-gnu-make-driver.md).

For GNU containers, use `CXX="'$PWD/dimension' c++ --make --libstdc++"`.
Keep `CC` unchanged. Start with fresh objects when changing Make's
compiler commands. A direct build can use the same selection.

```sh
./dimension c++ --make --libstdc++ --large code/examples/percentiles.cpp -o build/percentiles.elf
```

## Build an application with CMake

Use x86-64 Linux, CMake 3.22 or later, GNU binutils, Ninja or GNU Make,
Clang 18 or later and [NIL with dependency file support](https://github.com/exec-software/exec-nilf/commit/1985bc6b407e2c3a7f73a94b09b358027f438da0).
For a project-local header choice, first run
`unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG`. Explicit roots
select the GNU profile for all C++ builds in that environment.
From the kit root, install the
[Ny vessel binding](https://github.com/exec-software/exec-anomalous-vessels-ny-vessel/tree/f8aad674c2c5302700dec29c5b915a2421f23286)
once from an assembled checkout. Skip this step if it is already installed.

```sh
ANOMALOUS_ROOT=/path/to/exec-anomalous ./dimension vessel-install
```

The installation contains only the entry assembly, linker script and
licence. Each offline link verifies the pinned files. The [current
binding](adr/0087-offline-binding.md) takes precedence over an existing
`12a7ab6` install. Both support all three memory layouts. You can also set
`ANOMALOUS_ROOT` to link directly against a different trusted checkout.
Keep the SDK location available at configure and build time.

The [word counter](../code/examples/count) has an ordinary C++ `main()`
and a C static library. It counts newline bytes, whitespace-delimited
words and total bytes. The same project builds under Ninja or Unix Makefiles.

```sh
cmake -S code/examples/count -B build/count -G Ninja \
  --toolchain "$PWD/code/kit/anomalous.cmake"
cmake --build build/count
readelf -lW build/count/count.elf
```

To use [GNU 13 or 14](../readme.md#library-coverage) alongside Dimension's
`<cstdio>`, `<cstdlib>` and integer `<charconv>`, change the setting and
rebuild. The option also applies to CMake compiler checks.

```sh
cmake -S code/examples/count -B build/count -DANOMALOUS_GNU_HEADERS=ON
cmake --build build/count
```

Set the option to `OFF` to restore the default headers. Keep the same
GNU installation available during configuration and subsequent builds.
See [ADR 0042](adr/0042-gnu-project-headers.md).

Use the same toolchain with your own `project(... LANGUAGES C CXX)`,
`add_library(... STATIC ...)`, `add_executable` and `target_link_libraries`.
Use a clean build directory for each generator and toolchain. The
counter has been tested with the default configuration, Release,
MinSizeRel, Debug and RelWithDebInfo. Debug information requires
[NIL revision dc334f5](https://github.com/exec-software/exec-nilf/commit/dc334f5eb192659fe1f47acced65f37f34d2f71d)
or a compatible driver. The Debug configuration keeps the driver's
default size optimization unless the project sets another level.

Prefer a CMake library target or the path of a target archive so the build
system knows when to relink. For existing `-lNAME` builds, supply one or
more `-L DIR` options. Dimension searches those directories for
`libNAME.a` in the order listed. Either option can be joined or separate.
No host paths are implicit. Shared libraries and arbitrary linker options
are unsupported. An object supplied directly
can define the entry point. Otherwise the linker searches the archives
for the requested entry. If both C and C++ entries match, supply just
one of them.

| Application entry | CMake configuration |
| --- | --- |
| C `main(void)` or C++ `main()` | Default |
| `main(int, char **)` | Add `-DCMAKE_EXE_LINKER_FLAGS="--main counter"` to supply the program name |
| `anomalous_main(void)` | Add `-DCMAKE_EXE_LINKER_FLAGS=` to select native startup without a main adapter |

An executable still needs an approved disk. After reviewing the build,
set `ANOMALOUS_ROOT` to a snapshot-enabled OS and run the example.

```sh
elf=build/count/count.elf
approved=$(sha256sum < "$elf" | cut -d' ' -f1)
disk=$(./dimension vessel-loader -o build/count.img --sha256 "$approved" "$elf")
printf 'first word\nsecond line\n' > build/message
./dimension vessel-launch --sha256 "$disk" build/count.img --input build/message "$elf"
```

To repeat the same link by library name using the Ninja build above, run

```sh
./dimension vessel-link --main-void -o build/by-name.elf \
    build/count/CMakeFiles/count.dir/main.cpp.obj -L build/count -lcounter
cmp build/by-name.elf build/count/count.elf
```

The counter prints `2 lines, 4 words, 23 bytes`. For later launches, keep
the reviewed disk, digest, ELF, kit launcher and chosen file. The host
needs Bash, Python 3.8 or later and QEMU with x86-64 TCG support.

Run `make cc-cmake` to check incremental builds and offline linking.
This test uses both Ninja and GNU Make.
`make cc-cmake-guest` also needs an assembled OS, the pinned NDK source
and QEMU. Set `HAG_ROOT` for the [archived HAG source](#compile-an-existing-c-application).
The test rebuilds HAG Info with CMake, compares the entire ELF with the
direct build, and links the upstream allocator as a separate C library.
The allocator probe exercises alignment, growth, reuse, overflow
refusal and reset. `make cc-hag-allocator` builds just that probe and the
hosted reference. See [ADR 0032](adr/0032-cmake-vessel-builds.md).

### Resolve native addresses

GNU binutils can map an address to a source line without a running OS.
Use the debug companion beside the guest executable. For example, locate
the counter's C function using its address in the final guest.

```sh
cmake -S code/examples/count -B build/debug -G Ninja -DCMAKE_BUILD_TYPE=Debug \
  --toolchain "$PWD/code/kit/anomalous.cmake"
cmake --build build/debug
elf=build/debug/count.elf
address=$(nm -P "$elf" | awk '$1 == "count_block" {print $3}')
./dimension vessel-addr2line "$elf" "$address"
```

The command verifies that removing the debug sections from
`count.elf.debug` reproduces the full guest file. It should report
`count_block` and a line in `counter.c`. The same procedure works with
direct `cc -g` and `c++ -g` builds. Keep the companion on the host and
approve only the guest ELF. For path remapping, pass
`"-ffile-prefix-map=${PWD}=/src"` when compiling. This changes `__FILE__`
too. See [ADR 0034](adr/0034-host-debug-companions.md).

## Run a reviewed console ELF

Use x86-64 Linux, Python 3, QEMU with TCG and a trusted checkout of
[Anomalous with the console profile](https://github.com/exec-software/exec-anomalous/tree/codex/console-vessel).
Revision [f59264c](https://github.com/exec-software/exec-anomalous/commit/f59264c8a995e1e85b8f9b471a90b53d446206f1)
contains the disk readback and gate checks. Run `./setup.sh` at the OS
root and install its pinned Rust toolchain and boot build tools.
The image builder uses the linked ELF directly. It does not rebuild the
standard Ny fixture or require the separate pinned runtime used by that test.

From the kit root, use the [C and C++ compiler prerequisites](../readme.md#build-c-and-c-for-anomalous)
and build a program from reviewed inputs.

```sh
export ANOMALOUS_ROOT=/path/to/console-enabled-os
mkdir -p build
./dimension c++ -c code/examples/vessel.cpp -o build/vessel.o
./dimension vessel-link -o build/vessel.elf build/vessel.o
sha256sum build/vessel.elf
```

Retain the approved 64-digit lowercase SHA-256 as `APPROVED_SHA256`.
For a supplied program obtain the digest from the reviewer. Computing a
fresh digest of an unknown file cannot establish its origin.

```sh
./dimension vessel-run --sha256 "$APPROVED_SHA256" build/vessel.elf
```

Expect `Hello from C++` with no trailing newline and exit 0. Each run
builds the OS test disk, checks its digest and boots a private copy with
networking disabled and a 75-second limit. The command uses the OS build
directory. Avoid unrelated OS builds there during the run. Verified console
text goes to stdout. A harness failure returns 125 and writes a diagnostic
to stderr. A completed guest returns the low eight bits of its signed exit
code, so a guest can also exit 125. See [ADR 0024](adr/0024-console-vessel.md).

Use `make cc-console` to exercise both languages and rejection cases.
Set `ANOMALOUS_TEST_GXX=1` for the GNU C++ headers and `HAG_ROOT` for
the utility below. The tests approve their own locally built fixtures.

### Replay a reviewed console disk

After `vessel-run`, the last test image is in the OS build directory.
Keep a copy before another build overwrites it. The image builder reports
its SHA-256 on the `Console vessel disk verified` line when run directly.
For a disk supplied by someone else, obtain the approved **disk** SHA-256
from the reviewer. The ELF digest covers a different file.

```sh
cp "$ANOMALOUS_ROOT/build/console-vessel-test.img" program.img
sha256sum program.img
# After approving the disk, set DISK_SHA256 to the retained value.
./dimension vessel-replay --sha256 "$DISK_SHA256" program.img
```

Replay runs an entire boot disk. Use only trusted images. It checks the
digest of a private 16 MiB snapshot, boots it under QEMU and verifies the
same console transcript as `vessel-run`. The guest reports its executable
size within the 8 KiB limit. There is no independent ELF comparison during
replay. The OS source tree, Cargo, NIL SDK and compiler are unnecessary.

## Reduce the code used by Ny requests

If a program barely exceeds its code limit, try `--compact-headers` at
the final link. It shares the code that prepares request headers for
eight Ny calls. It works with any of the three layouts and leaves the
data, arena and stack limits unchanged. Each request makes an extra
call and return. Install [Ny binding f8aad67](adr/0087-offline-binding.md)
or use a matching checkout. Older bindings reject the option.

```sh
mkdir -p build
./dimension c++ --make --native code/examples/inspect.cpp -o build/inline.elf
./dimension c++ --make --native --compact-headers code/examples/inspect.cpp -o build/shared.elf
size build/inline.elf build/shared.elf
```

For a split build, add `--compact-headers` to `vessel-link`, Make's
`LDFLAGS` or CMake's `target_link_options`. Leave compilation flags alone.
Use `readelf -lW` to check the actual executable segment including
alignment gaps. On the compact layout its limit is 8,192 bytes.
Recompute the approval digest after linking. See
[ADR 0089](adr/0089-compact-headers.md).

## Link a larger program

Use [Anomalous eb16dd4](https://github.com/exec-software/exec-anomalous/tree/eb16dd407033509d17db5471acd778db2eb9043f)
with its pinned Ny binding for all three layouts. Set `ANOMALOUS_ROOT`
when installing the binding and creating disks. Run `./dimension vessel-install`
again to install the new binding alongside earlier offline installations.
Existing bindings still support their original layouts.

| Per task | Default | `--large` | `--expanded` |
| --- | ---: | ---: | ---: |
| Code and constants | 8 KiB | 32 KiB | 128 KiB |
| Writable state including runtime tables | 4 KiB | 8 KiB | 640 KiB |
| Shared Ny, C and C++ arena | 4 KiB | 16 KiB | 256 KiB |
| Stack | 4 KiB | 4 KiB | 64 KiB |
| Complete ELF for post-boot delivery | 64 KiB | 64 KiB | 256 KiB |
| Read-only input | 64 KiB | 64 KiB | 64 KiB |

Select the layout at the final link. Use `--large` or `--expanded` with
`vessel-link` or `cc --make`, add the option to Make's `LDFLAGS`, or use
`target_link_options(myapp PRIVATE --expanded)` with the CMake toolchain.
There is no automatic upgrade when a program is too large. For large and
expanded programs, the linker checks the complete guest file after
separating debug information. An oversized symbol table can exceed the
transfer limit even when both segments fit. A refused link preserves
the previous ELF and debug companion.

```sh
mkdir -p build
./dimension cc --make --large code/examples/count/main.cpp code/examples/count/counter.c -o build/big.elf
approved=$(sha256sum < build/big.elf | cut -c1-64)
disk=$(./dimension vessel-loader -o build/big.img --sha256 "$approved" build/big.elf)
printf 'one two\nthree\n' > build/message
./dimension vessel-launch --sha256 "$disk" build/big.img --input build/message build/big.elf
```

Expect `2 lines, 3 words, 14 bytes`. Use `vessel-loader` and
`vessel-launch` for large and expanded executables. The embedded
`vessel-run` command accepts compact programs only.

Run `make cc-expanded` to build a [16-bit histogram](../code/tests/expanded/histogram.c)
with a generated calibration curve. The test compares the guest with
hosted C and an independent Python calculation. It exercises a full
64 KiB input, a 60 KiB stack buffer, 512 KiB of counters and the entire
256 KiB arena. Allow 64 KiB of state for the expanded allocator table.

Run `make cc-arena` to exercise the same C allocator workload with
4 KiB, 16 KiB and 256 KiB of storage. Each boot starts three tasks on
one layout. They refill a full arena one slot at a time, reclaim
alignment padding and move a C allocation across live Ny storage.
[ADR 0079](adr/0079-arena-search.md) describes the search cost and the
limits of the measurement.

For a larger example, export `HAG_ROOT` as described in the
[HAG instructions](#compile-an-existing-c-application) and run
`make cc-hag-words`. The [C++23 example](../code/tests/hag/words)
requests 12 KiB through HAG's C arena allocator. It folds ASCII case,
counts alphanumeric words of up to 43 characters and reports the ten
most frequent, breaking ties alphabetically. It exits 2 on an overlong
word or 3 on a 257th distinct word. Each error produces one diagnostic
without a partial report.

### Measure the word counter under pressure

With the same prerequisites, run `make cc-hag-usage`. It compares the
hosted word counter with an ordinary guest and two instrumented guests
across 16 launches. Each instrumented run reports HAG storage in use,
the NIL reservation and the deepest observed stack write. It then
allocates the entire 16 KiB arena, checks that a further byte is refused
and releases the block. The next run checks for a fresh arena.

For example, 64 KiB of one repeated word occupies just 48 bytes of the
12 KiB HAG reservation. A full set of 256 words occupies all 12 KiB.
The two probes use different stack fill patterns. The larger observed
depth includes the wrapper and can miss untouched or restored bytes.
Treat it as a lower bound for that instrumented run. See
[ADR 0064](adr/0064-hag-memory.md) for the measurement method.

## Sort and look up scores in C

The [score reader](../code/examples/rank.c) reads a query and up to
1,024 unsigned decimal scores separated by whitespace. It uses
`qsort` for descending order and `bsearch` to find the query. Ties
share the first position in their group.

```sh
mkdir -p build
./dimension cc --make --large -std=c23 code/examples/rank.c -o build/rank.elf
approved=$(sha256sum < build/rank.elf | cut -c1-64)
disk=$(./dimension vessel-loader -o build/rank.img --sha256 "$approved" build/rank.elf)
printf '80 80 100 55 90 80 43\n' > build/scores
./dimension vessel-launch --sha256 "$disk" build/rank.img --input build/scores build/rank.elf
```

Expect `80 ranks 3 of 6`. Invalid input or a missing query exits 1.
A 1,025th score exits 2. Run `make cc-sort-guest` to compare with the
host library. See [ADR 0040](adr/0040-sort-and-search.md) for C and
C++ return types and comparator requirements.

## Parse log records with GNU string views

Use the [large layout](#link-a-larger-program) with
[GNU 13 or 14](../readme.md#library-coverage). The
[log reader](../code/examples/log-summary.cpp) takes a snapshot of up
to 6,144 bytes. It splits lines with `std::string_view` and compares
each level in place. Empty lines and lines beginning with `#` are ignored.

```sh
mkdir -p build
./dimension c++ --libstdc++ -std=c++23 -c code/examples/log-summary.cpp -o build/log.o
./dimension vessel-link --main-void --large -o build/log.elf build/log.o
approved=$(sha256sum < build/log.elf | cut -c1-64)
disk=$(./dimension vessel-loader -o build/log.img --sha256 "$approved" build/log.elf)
printf '[INFO] Booted\n[WARN] Late\n[ERROR] Offline\n' > build/events
./dimension vessel-launch --sha256 "$disk" build/log.img --input build/events build/log.elf
```

Expect `info=1 warnings=1 errors=1`. Oversized or unreadable input
exits 1. A malformed record, unknown level or embedded NUL exits 2.
With exceptions disabled, an out-of-range `at()` call terminates the
task with status 70. Use `make cc-string-view` to check that failure
and the next seven launches on one disk.

## Write to the console in C++

Include `<iostream>` in C++17 or later. Each nonempty insertion writes
one console record. Use at most 15 records per task and at most 511
bytes of NUL-free UTF-8 per record. An insertion can contain newlines.

```cpp
#include <iostream>

int main() {
    std::cout << "Complete rows " << 42 << std::endl;
    return std::cout ? 0 : 1;
}
```

This example uses three records. Use `std::cout` for output and
`std::cerr` or `std::clog` for diagnostics. They share one unbuffered
console. Check the stream after a write. A refused record sets the
stream's failure state and suppresses later writes until `clear()`.
The C stream has its own error indicator. Closing it also closes the
underlying destination for C++.

The default headers support characters, C strings, booleans, decimal
integers, `put`, `write`, `flush`, `std::flush` and `std::endl`.
With GNU 13 or 14, insert `std::string` and `std::string_view` directly.
Use `<cstdio>` for input or floating-point formatting. Wide streams,
locales, stream buffers and formatting flags are outside this profile.
Run `make cc-ostream` to compare the two header sets across an archive.

## Run the NIL compiler contract tests

Use the [expanded floating-point console](#use-floating-point-arithmetic)
with GNU 13 or 14 headers and a NIL SDK supporting `--exceptions`.
Set `NIL_FRAMEWORK_ROOT` to the [NIL Framework checkout](https://github.com/exec-software/exec-nilf/tree/a44efb21a6e9c4ed119b4926e8534075062733cc)
including its [nilcompiler source](https://github.com/exec-software/exec-nilf-compiler/tree/9f2fba732e5bf364f7e0d55122b07fcc47b58174).
Then run `make cc-nil-contracts`.

The [runner](../code/tests/cc-nil-contracts.sh) checks five source
digests, builds both original tests on Linux and compares the reports
and exit codes with six guest launches. The inline assembly parser
runs all 351 checks unchanged. The Windows target test verifies ordinary
COFF and bigobj headers. Its [only guest edit](../code/tests/ostream/windows-return.patch)
adds the successful return that a hosted compiler supplies for `main`.
Each suite runs once uninstrumented and twice with different stack
fill bytes. The greater depth is a lower bound for those runs.
See [ADR 0081](adr/0081-console-streams.md) for the scope of the comparison.

## Run the A2E pattern adapter

The [Linux A2E adapter](https://github.com/exec-software/exec-anomalous-linux-a2eruntime/blob/a899f1f0e4ea65fed5324fd650f2f28a3923b63f/native/probe_pattern.cpp)
accepts a single binary request. Four signed little-endian 64-bit words
give the pattern length, input length, byte offset and full-match flag.
The pattern and input follow and together occupy up to 1,024 bytes.
A successful process writes a status word and any capture offset/length
pairs. The longest reply in the test is 1,016 bytes.

Set `A2E_ROOT` to the [A2E checkout](https://github.com/exec-software/exec-anomalous-linux-a2eruntime/tree/a899f1f0e4ea65fed5324fd650f2f28a3923b63f)
and `NIL_COMPILER_ROOT` to the [NIL compiler checkout](https://github.com/exec-software/exec-nilf-compiler/tree/2c30cc51d24512f23c487a613764e8f16df15182)
with the single-use pattern engine and instruction preflight. Use the
[expanded floating-point loader](#use-floating-point-arithmetic), a NIL
SDK supporting `--exceptions`, GNU 13 or 14 headers and Linux `cc` and
`c++` for the reference build.

Run `make cc-a2e-pattern`. The [test](../code/tests/cc-a2e-pattern.sh)
checks all nine source digests before invoking A2E's own search suite.
It cross-compiles the original adapter and matcher with C++23. Only
the guest matcher gets `-DNIL_PATTERN_NO_CACHE=1`. The Linux run checks
the SDK API and the adapter's wire format. The guest must reproduce
all 30 replies and the exit codes of nine rejected requests. Six more
launches measure arena reservations and stack writes. See [ADR 0083](adr/0083-a2e-pattern.md)
for the limits of this comparison.

## Build the NIL binding classifier

The [classifier](../code/tests/bindings.cpp) calls the NIL compiler's
original functions to remove whitespace, recognize scalar types and
extract the value type of a cell or reference. The functions use
`std::string` for copies and substrings and return
`std::optional<std::string>`. Use the [GNU profile](../readme.md#build-c-and-c-for-anomalous)
with GNU 13 or 14, the large memory layout and the post-boot loader.

Set `NIL_COMPILER_ROOT` to the
[compiler checkout](https://github.com/exec-software/exec-nilf-compiler/tree/c0ad613ec58f245fb6f0c9ba8501db958963803c).
In a recursive NIL Framework checkout this is the `nilcompiler` directory.
Run `make cc-bindings` to check the header digest and compare eight launches
with Linux. To try your own arguments, review the header and executable
before building the approval disk.

```sh
mkdir -p build
./dimension c++ --make --libstdc++ --large --startup --main bindings -Os \
  -I "$NIL_COMPILER_ROOT/src" code/tests/bindings.cpp -o build/bindings.elf
approved=$(sha256sum < build/bindings.elf | cut -c1-64)
disk=$(./dimension vessel-loader -o build/bindings.img --sha256 "$approved" build/bindings.elf)
./dimension vessel-launch --sha256 "$disk" build/bindings.img \
  --arg ' u 8 ' --arg '$nil.binding.cell.i32' --arg 'ref < $nil.binding.cell.text >' build/bindings.elf
```

Expect three lines, `scalar u8`, `cell i32` and `reference text`. Quote
the dollar sign to keep the shell from expanding it. The classifier exits
0 for recognized types, 1 for any unrecognized type and 2 for no arguments.

Run `make cc-string` without a compiler checkout for the self-contained
string workload. The program grows strings with embedded zero bytes,
moves them through a vector and formats integer limits. It checks
`resize_and_overwrite` in C++23. The profile uses the installed GNU
implementation and the task's own arena. A checked bounds or length
failure terminates the task with status 70. See [ADR 0061](adr/0061-gnu-strings.md)
for the supported operations and limitations.

## Calculate percentiles with a GNU vector

The [reader](../code/examples/percentiles.cpp) takes one to 4,096
unsigned 16-bit readings in little-endian order. It grows a vector,
sorts it and uses nearest ranks for the median and 95th percentile.
Use GNU 13 or 14 with the [large layout](#link-a-larger-program).

```sh
mkdir -p build
./dimension c++ --libstdc++ -std=c++23 -c code/examples/percentiles.cpp -o build/stats.o
./dimension vessel-link --main-void --large -o build/stats.elf build/stats.o
approved=$(sha256sum < build/stats.elf | cut -c1-64)
disk=$(./dimension vessel-loader -o build/stats.img --sha256 "$approved" build/stats.elf)
python3 -c 'import struct, sys; sys.stdout.buffer.write(struct.pack("<5H", 80, 12, 5, 30, 60))' > build/readings.bin
./dimension vessel-launch --sha256 "$disk" build/stats.img --input build/readings.bin build/stats.elf
```

Expect `samples=5 p50=30 p95=80 max=80`. Empty input exits 1.
An incomplete sample or a 4,097th sample exits 2. The vector uses the
same arena as C allocations and Ny objects. Growth may temporarily
need both the old and new buffers. For known sizes, `reserve` can help.
See [ADR 0041](adr/0041-gnu-vector.md) for the GNU header requirements,
failure behavior and limits.

## Launch programs after boot

For multiple applications, use the [loader-enabled OS](https://github.com/exec-software/exec-anomalous/tree/c9654326ae450577ea1ed75cb3e473c71ad7daf0)
and the prerequisites above. Build `build/vessel.elf` as shown earlier,
then add a C program. After reviewing both local builds, keep their
complete ELF digests.

```sh
./dimension cc -c code/examples/hello.c -o build/hello.o
./dimension vessel-link --main-void -o build/hello.elf build/hello.o
hello=$(sha256sum < build/hello.elf | cut -d' ' -f1)
vessel=$(sha256sum < build/vessel.elf | cut -d' ' -f1)
disk=$(./dimension vessel-loader -o build/console.img \
  --sha256 "$hello" build/hello.elf --sha256 "$vessel" build/vessel.elf)
printf '%s\n' "$disk"
```

Keep the printed digest alongside the reviewed disk. The catalog records
one to eight distinct approved ELFs. The [per-layout file limit](#link-a-larger-program)
includes symbols and padding. An expanded catalog accepts up to 256 KiB
for expanded files. Compact and large files still have a 64 KiB limit.
A changed file, even with identical instructions, needs a new
approval and disk. Use a destination outside the OS build directory.

On x86-64 Linux with Bash, Python 3.8 or later and QEMU, run any selection
of one to eight approved files. Only the disk, its trusted digest, these
files and the kit are needed. The examples use the value of `disk` above.

```sh
./dimension vessel-launch --transcript build/boot.jsonl \
  --sha256 "$disk" build/console.img build/hello.elf build/hello.elf build/vessel.elf
```

Expect two lines from C followed by `Hello from C++` without a newline.
The kernel requests each file after boot, releases the source before
user entry and retires the task before requesting another. Output is
concatenated without separators after the whole session succeeds. A
nonzero exit allows later tasks to run. The shell receives the low byte
of the first nonzero result, or zero if all succeed. The optional JSON
lines file records every signed exit, file digest and release. Keep it
private if program output is sensitive.

A failed launch writes a diagnostic, returns 125 and publishes neither
partial text nor a replacement transcript. A single deadline covers the entire
boot. Allow 75 seconds or 30 seconds plus one second per 8 KiB of selected
ELFs and snapshots rounded up, whichever is longer. Eight maximal expanded
launches get 350 seconds. Guest replies cannot extend this budget.
Run `make cc-loader` to test ordering, repeats and refusals,
optionally with `HAG_ROOT` set. See [ADR 0027](adr/0027-post-boot-console.md).

## Pass arguments, environment values and named files

Use the compiler and loader prerequisites above. The [C++ entry point](../code/tests/startup/main.cpp)
opens two files and registers an exit handler. The [C comparison](../code/tests/startup/delta.c)
counts bytes whose absolute difference exceeds `TOLERANCE`. An unmatched
tail always counts. Review the executable before approving it for the disk.

```sh
mkdir -p build
./dimension c++ --make --startup --large --main delta -Os \
  code/tests/startup/main.cpp code/tests/startup/delta.c -o build/delta.elf
approved=$(sha256sum < build/delta.elf | cut -c1-64)
disk=$(./dimension vessel-loader -o build/delta.img --sha256 "$approved" build/delta.elf)
printf 'abc' > build/left.bin
printf 'acc' > build/right.bin
./dimension vessel-launch --sha256 "$disk" build/delta.img \
  --arg --label --arg sample --arg before --arg after \
  --env RUN=trial --env TOLERANCE=1 \
  --file before build/left.bin --file after build/right.bin build/delta.elf
```

Expect `Delta [trial] Sample 0 of 3 bytes differ` and exit 0. Repeat the
launch without `--env TOLERANCE=1` to see `1 of 3 bytes differ` and exit 1.
You can reuse the disk when only the launch options or input bytes change.
Each option applies to the next executable, even when it runs several
times in one boot.

| Option | What the program receives |
| --- | --- |
| `--arg VALUE` | Up to 63 extra writable arguments in order. Each option consumes one value, even an empty string or a flag. `argv[0]` is the name from `--main`. |
| `--env NAME=VALUE` | Up to 32 unique names matching `[A-Za-z_][A-Za-z0-9_]*`. Values may be empty or contain `=`. Unknown names return null from `getenv` and `std::getenv`. |
| `--file NAME PATH` | A private copy of a regular file. Use `fopen(NAME, "rb")` or mode `"r"`. Names are unique and match exactly, with 1 to 255 bytes each. |
| `--input PATH` | Standard input and the reserved file `input`. Opening that name gives an independent cursor. This counts toward the eight-file limit. |

The guest can have four files open in addition to standard input. It has
no access to other host files or environment values. Host tools can show
command-line arguments, so keep secrets out of the options.

Add `--startup` only at the final link. Use `--main NAME` for an argument
vector or `--main-void` for a program that needs only environment and
files. All three memory layouts support this option. Use the matching
launcher so the program receives the [startup format](adr/0060-console-startup.md).
Arguments, environment, file names, contents and framing share 65,536
bytes per launch. A lone `--input` can carry 65,514 bytes.

For a GNU Make project that uses the driver above, set
`LDFLAGS='--startup --large --main delta'`. With the Dimension CMake
toolchain, configure with
`-DCMAKE_EXE_LINKER_FLAGS='--startup --large --main delta'` to replace
the default `--main-void`. For a no-argument entry, keep the default
and use `target_link_options(myapp PRIVATE --startup)`.

## Use file descriptors

Include `<fcntl.h>` and `<unistd.h>` to open the names supplied at launch.
A program without structured startup can still open `"input"`. Include
`<stdio.h>` for `fileno`. Read from a separate handle to preserve stdin's
position, for example when inspecting the last byte of a nonempty input.

```c
int last_byte(void) {
    int fd = open("input", O_RDONLY);
    if (fd < 0)
        return -1;
    unsigned char c;
    int ok = lseek(fd, -1, SEEK_END) >= 0 && read(fd, &c, 1) == 1;
    close(fd);
    return ok ? c : -1;
}
```

For the granted output use `O_WRONLY` or `O_RDWR` and select `O_CREAT`,
`O_TRUNC`, `O_EXCL` with `O_CREAT`, or `O_APPEND` as needed. Supply a
creation mode with `O_CREAT`. Private files have no permission bits.
`O_CLOEXEC` is accepted. A descriptor and its associated stream share
one cursor. Each independent open takes one of four available slots,
including temporary files. Closing either handle releases its slot.
See [ADR 0090](adr/0090-file-descriptors.md) and `make cc-descriptors`.

## Save a binary result

Use `--startup --expanded --writable` at the final link. A program can
open four files at a time in addition to its standard streams. This
includes private `tmpfile()` streams, each with up to 64 KiB of storage.
A temporary file starts empty and disappears on close or task exit.

The following example builds the [mixed C and C++ report](../code/tests/writable/main.c)
and saves a binary file. The second boot receives a snapshot of that
file, updates it and writes the new result to a different destination.

```sh
mkdir -p build
./dimension cc --make --expanded --startup --writable --main report -Os \
    code/tests/writable/main.c code/tests/writable/scratch.cpp -o build/report.elf
approved=$(sha256sum < build/report.elf | cut -c1-64)
pin=$(./dimension vessel-loader -o build/report.img --sha256 "$approved" build/report.elf)
./dimension vessel-launch --sha256 "$pin" build/report.img \
    --arg create --output report.bin build/first.bin build/report.elf
./dimension vessel-launch --sha256 "$pin" build/report.img \
    --arg update --file report.bin build/first.bin \
    --output report.bin build/second.bin build/report.elf
wc -c build/first.bin build/second.bin
```

Expect 372 and 4,096 bytes. The first `fopen` can create the granted
name with `w` or `a`, including binary, update and exclusive-create
modes where applicable. A matching `--file` provides an existing file.
Other names remain read-only. The guest sees only the exact logical name.
Host paths, including the destination, stay with the launcher.

For a filter that already writes binary data to `stdout`, pass
`--stdout-file PATH` in place of `--output NAME PATH`. This captures
standard output including descriptor 1. Standard error stays on the
text console. Each invocation accepts at most one output option, scoped
to the following executable. The destination must be a regular file or
a new name in an existing directory, separate from the inputs, disk,
executables and transcript. Do not use symlinks.

Select the result size when linking the executable. Both launch options
support either size.

| Final link with `--expanded --startup` | Maximum result | Console capacity |
| --- | ---: | --- |
| [`--writable`](adr/0080-writable-streams.md) | 4,096 bytes | A full result leaves two writes. Reserve the prefixes `DMO1+` and `DMO1=` for the runtime. |
| [`--writable-64k`](adr/0086-console-result.md) | 65,536 bytes | All 15 writes remain available. Requires the [ELF3 loader](https://github.com/exec-software/exec-anomalous/pull/93). |

For the larger result, change the link option above and rebuild the
approved disk with the matching OS. Use the same launch commands.
The larger buffer costs 60 KiB more task state. Input still shares
a separate 65,536-byte limit with the startup header, arguments,
environment and file names. A single `--input` with `--stdout-file`
and no other options can supply 65,514 bytes.

Check every write. An oversized write fails with `ENOSPC` and leaves
the file unchanged. Return a nonzero status to discard a partial result.
Return from main or use `exit` to include normal shutdown callbacks.
The host replaces the destination only after a verified session with
all tasks exiting zero. A saved transcript includes the encoded bytes.
Run `make cc-result` to compare a sparse update and binary stdout with Linux.

## Compress and recover a file

Use the [ELF3 loader](https://github.com/exec-software/exec-anomalous/pull/93)
and a checkout of Nibz at `88b13703cde0c6ec8789b9a5533dd33d2a2934d0`.
The [build](../code/tests/cc-zpipe.sh) reads zlib 1.3.2 from
`engine/thirdparty/zlib`. It also needs Mark Adler's zpipe 1.4.
The example supplied with Ubuntu's `zlib1g-dev` is the default.
Set `ZPIPE_SOURCE` for another path to the same file. The test
[checks every source and header](../code/tests/zpipe/SHA256SUMS)
before compiling anything.

```sh
export NIBZ_ROOT=/path/to/exec-nibz
export ANOMALOUS_ROOT=/path/to/exec-anomalous
make cc-zpipe
```

The script builds an eight-object static archive with `MAX_MEM_LEVEL=7`
and keeps zlib's full 32 KiB history window. It links the unmodified
filter with `--expanded --startup --writable-64k --main zpipe --heap-usage --arena-usage`.
The Linux build uses the same sources and configuration. The first guest
boot compresses 65,280 bytes. The next boot runs `zpipe -d` with that saved
stream as input. The test compares both files byte for byte with Linux,
then decodes a 65,536-byte result and checks that an overflow and a
truncated stream preserve that file. The guest must have zero live
C heap bytes on all five exits. Peak payload is 202,576 bytes for
compression and 39,928 for decompression.

With an installed Ny binding, run `code/tests/cc-zpipe.sh --link-only`
for the archive, Linux comparisons and unresolved import check without
booting a guest. See [ADR 0088](adr/0088-zpipe.md) for memory limits.

## Use floating-point arithmetic

Use a [NIL driver with floating-point support](https://github.com/exec-software/exec-nilf/pull/147)
and the [matching post-boot OS loader](https://github.com/exec-software/exec-anomalous/pull/78).
Compile each source file that uses floating-point arguments, returns or
arithmetic with `--x87-sse2`. The linker discovers the requirement from
the selected object files, including static archive members. Choose
`--large` or `--expanded` for the final link. Use a separate catalog for
general-register programs.

```sh
mkdir -p build
./dimension cc -c code/tests/fp/state.c -o build/state.o
./dimension c++ --x87-sse2 -c code/tests/fp/calculate.cpp -o build/calculate.o
./dimension vessel-link --large --main-void -o build/fp.elf build/state.o build/calculate.o
elf=$(sha256sum < build/fp.elf | cut -c1-64)
disk=$(./dimension vessel-loader -o build/fp.img --sha256 "$elf" build/fp.elf)
./dimension vessel-launch --sha256 "$disk" build/fp.img build/fp.elf build/fp.elf
```

Expect four lines reading `gate` and a zero exit status. The C observer
uses only general registers around its explicit state saves. The C++
routine checks arithmetic and `std::difftime`. Each launch starts with
clean numeric registers even though the preceding task leaves them dirty.

For a mixed Make build add `--x87-sse2` to both `CFLAGS` and `CXXFLAGS`.
With the Dimension CMake toolchain use `-DANOMALOUS_X87_SSE2=ON` and
`-DCMAKE_EXE_LINKER_FLAGS='--large --main-void'`. For direct GNU C++
compilation put `--libstdc++` before `--x87-sse2`. See
[ADR 0065](adr/0065-x87-sse2.md) for the ABI and limits.

Include `<math.h>` or `<cmath>` for classification, comparisons and
[scalar math](adr/0066-scalar-math.md). The three floating types support
`sqrt`, `fabs`, `copysign`, `floor`, `ceil`, `trunc`, `round`, `fmin` and
`fmax`. A negative nonzero square root returns a NaN and sets `errno`
to `EDOM`.

The [printf family](adr/0067-floating-format.md) accepts `%f`, `%e`, `%g`
and their uppercase forms for a double or promoted float. Literal widths,
zero padding and decimal precision work, as in `%09.3f`. Rounding uses
nearest with ties to even. Long double formatting, hexadecimal output,
dynamic widths and dynamic precision remain unavailable.

## Summarize measurements

The [statistics example](../code/examples/statistics.cpp) reads
whitespace-separated measurements from a file supplied as standard input.
It updates the mean and population variance in one pass using long double,
then prints the count, range, mean and population standard deviation.

```sh
mkdir -p build
./dimension c++ --make --large --x87-sse2 -Os -std=c++23 code/examples/statistics.cpp -o build/statistics.elf
elf=$(sha256sum < build/statistics.elf | cut -c1-64)
disk=$(./dimension vessel-loader -o build/statistics.img --sha256 "$elf" build/statistics.elf)
printf '2.0 4 4 4 .5e1 5 7 0x1.2p3\n' > build/readings
./dimension vessel-launch --sha256 "$disk" build/statistics.img --input build/readings build/statistics.elf
```

Expect `count=8 min=2 max=9 mean=5 sd=2`. Each measurement can use up
to 95 bytes. The program returns 1 for empty input, 2 for malformed or
overlong fields, 3 for nonfinite values or range errors and 4 for an
I/O error. Run `make cc-statistics` to compare twelve launches with Linux.

[Numeric input](adr/0068-floating-input.md) uses the C locale. In C,
include `<stdlib.h>` for `strtod`, `strtof` and `atof`. Their C++ equivalents
are in `<cstdlib>`. Both destination formats round directly to nearest
with ties to even. Check the end pointer and `errno` to detect partial
conversions or out-of-range input. Conversion to long double is unavailable.

## Format a UTC timestamp

The [UTC example](../code/examples/utc.cpp) reads a fixed launch timestamp
with `std::timespec_get` and prints its calendar and ISO week dates. Use
the compiler and loader prerequisites above.

```sh
mkdir -p build
./dimension c++ --make --large --startup -Os code/examples/utc.cpp -o build/utc.elf
digest=$(sha256sum < build/utc.elf | cut -c1-64)
disk=$(./dimension vessel-loader -o build/utc.img --sha256 "$digest" build/utc.elf)
./dimension vessel-launch --sha256 "$disk" build/utc.img \
  --env ANOMALOUS_UTC=1609459200.123 build/utc.elf
```

Expect `2021-01-01T00:00:00.123000000Z 2020-W53-5`. Omit the environment
entry to see `UTC unavailable` and status 1. The value is signed Unix
seconds with up to nine fractional digits. For example, `-0.5` represents
half a second before 1970. The host clock and environment are never
inherited. Each read returns the same user-supplied sample for that launch.

Calendar conversion and formatting work without a sample or `--startup`.
Both `gmtime` and `localtime` use UTC. Without a sample, `time`,
`timespec_get(TIME_UTC)` and `clock_gettime(CLOCK_REALTIME)` fail with
`ENOSYS`. Monotonic and CPU clocks and clock resolution are unavailable.
See [ADR 0062](adr/0062-utc-calendar.md) for the limits and tests.

## Supply a file to one launch

The default link keeps the full 65,536 bytes for one raw input file.

Build the disk with [OS revision 2275ce3](https://github.com/exec-software/exec-anomalous/tree/2275ce33a371d57f1571a687285cddcae9f3baa8)
or a compatible later checkout. Use the compiler and loader prerequisites
above. Build the [C++ reader](../code/examples/inspect.cpp) with the kit's
default headers and review it before creating the catalog.

```sh
mkdir -p build
./dimension c++ -c code/examples/inspect.cpp -o build/inspect.o
./dimension vessel-link -o build/inspect.elf build/inspect.o
reader=$(sha256sum < build/inspect.elf | cut -d' ' -f1)
disk=$(./dimension vessel-loader -o build/input.img --sha256 "$reader" build/inspect.elf)
printf 'ABC' > build/letters
./dimension vessel-launch --sha256 "$disk" build/input.img \
  --input build/letters build/inspect.elf build/inspect.elf
```

Expect `Read 3 bytes, sum = 198` followed by `No input`. Each `--input`
applies only to the next ELF. Select a regular file of 0 through 65,536
bytes. The launcher takes a copy before boot and sends it after the kernel
confirms the recipient. Changing the file needs no new program approval.
The program can print its contents. Keep transcripts private.

| Operation | Guest behavior |
| --- | --- |
| `fopen("input", "rb")` or `"r"` | Both preserve bytes. Missing input or another name sets `ENOENT`. An empty file opens normally. Write modes fail with `EROFS`. |
| `fread`, `fgetc`, `getc`, `fgets` | Each open has its own position. `fread` returns the number of complete elements. |
| `fseek`, `ftell`, `rewind` | Seek relative to start, current position or end. A successful seek clears EOF. |
| `feof`, `ferror`, `clearerr`, `fclose` | Each cursor has separate flags. Close frees one of four slots. A fifth simultaneous open sets `EMFILE`. |

Use `<stdio.h>` in C or `<cstdio>` and `std::` names in C++.
There is no host path lookup, device handle or writeback. See
[ADR 0029](adr/0029-launch-input.md) for the memory and transfer contract.

### Use standard streams

Read the optional snapshot with `getchar()`, `fread(..., stdin)` or
`read(STDIN_FILENO, ...)`. They share a position. With no attachment,
`getchar` returns `EOF` and `fread` and `read` return zero. Open `"input"`
separately to distinguish a missing file from an empty one.

By default `stdout` and `stderr` write unbuffered records to the same guest
console. The launcher returns both on its standard output in order.
Launcher diagnostics still go to the host's standard error. Each
nonempty operation must fit the 511-byte UTF-8 limit. Both streams
share the budget of fifteen writes. `fflush(NULL)` and flushing an open
output stream succeed without making a console call. See
[ADR 0035](adr/0035-standard-streams.md).

The [line filter](../code/examples/lines.c) numbers up to fifteen lines,
each containing at most 480 bytes before the newline. It adds a final
newline when needed. With the loader prerequisites above, run

```sh
./dimension cc -c code/examples/lines.c -o build/lines.o
./dimension vessel-link --main-void -o build/lines.elf build/lines.o
approved=$(sha256sum < build/lines.elf | cut -d' ' -f1)
disk=$(./dimension vessel-loader -o build/lines.img --sha256 "$approved" build/lines.elf)
printf 'first\nlast' > build/message
./dimension vessel-launch --sha256 "$disk" build/lines.img --input build/message build/lines.elf
```

### Total a document in C++

Build the [integer example](../code/examples/total.cpp) with the same
prerequisites and review the ELF before adding it to a disk.

```sh
./dimension c++ -c code/examples/total.cpp -o build/total.o
./dimension vessel-link -o build/total.elf build/total.o
total=$(sha256sum < build/total.elf | cut -d' ' -f1)
disk=$(./dimension vessel-loader -o build/total.img --sha256 "$total" build/total.elf)
printf '  -12\t23\r\n31' > build/numbers
./dimension vessel-launch --sha256 "$disk" build/total.img --input build/numbers build/total.elf
```

Expect `Total = 42`. Supply up to 256 bytes of whitespace-separated
32-bit decimal integers. The example accepts a leading minus and rejects
leading pluses, embedded NULs, joined fields and values out of range.
An empty document sums to zero. Missing input returns 1, an incomplete
or oversized read returns 2 and invalid text returns 3. The parser works
directly on the byte range supplied by `std::fread`.

## Compile an existing C application

The [HAG device utility](https://github.com/exec-software/exec-hag/blob/93c464c6c6256b142bb0cef3bae3f3eb03b63326/legacy/tools/hag-info/main.c)
is an archived Execute C program. Its source stays unchanged. Use a trusted
HAG Git checkout containing revision `93c464c6`, the [compiler prerequisites](../readme.md#build-c-and-c-for-anomalous)
and an assembled Anomalous OS checkout.

```sh
export HAG_ROOT=/path/to/exec-hag
export ANOMALOUS_ROOT=/path/to/exec-anomalous
make cc-hag
readelf -lW build/hag-info.elf
cat build/hag-info.txt
```

The [build](../code/tests/hag.sh) exports only the program and its two
headers from that commit. The target uses `vessel-link --main hag-info`.
The [platform interface](../code/tests/hag/platform.c) reports zero
Linux DRM nodes because the program has no device namespace in this
profile. It does not inspect the computer's GPU. The Linux driver advice
printed by HAG is part of the original application.

The check reuses the two freestanding objects with a Linux test entry
and a write adapter. It compares all 172 output bytes against a hosted
build of the same source with the same device policy. The ELF contains
the OS assembly entry, Ny startup, the unmodified C program, the target
platform interface, the selected C library functions and the NIL runtime.
The Linux adapter is absent from that ELF.

### Run the standalone HAG allocator regression

Keep the same `HAG_ROOT` and `ANOMALOUS_ROOT` settings. Use a large-layout
console loader checkout, GNU patch and QEMU. Run `make cc-hag-standalone`.
The [test](../code/tests/hag-standalone.sh) compares a successful run,
a deliberately failed allocation and another successful launch with
the hosted regression. It leaves the successful guest in
`build/hag-standalone.elf`.

The allocator and header stay unchanged. The guest test uses integer
stores with the same size and alignment for two `long double` probes.
The failure path prints HAG's original source location and calls
`exit(EXIT_FAILURE)`. See [ADR 0044](adr/0044-hag-standalone-allocator.md).

With the [floating-point loader](#use-floating-point-arithmetic), run
`make cc-hag-fp` to use the original long double probes unchanged.

### Recover from a failed HAG allocator test

Run `make cc-hag-slab` with the same checkouts to compile HAG's three
slab and arena tests and its bundled Unity stub. The [runner](../code/tests/hag/slab/main.c)
selects those tests from the archived suite. A second build redirects
allocation to a function that always returns null. The first assertion
fails and the harness uses `longjmp` to return to the runner. Both
remaining tests must pass, followed by a fresh successful launch.

Use `<setjmp.h>` in C or `<csetjmp>` in C++. A jump can only resume a
live caller in the same task. It cannot unwind C++ destructors. See
[ADR 0069](adr/0069-nonlocal-jumps.md) for the register contract.

### Initialize writable state

Use ordinary static initializers, including C++ `constinit` and pointers
to other objects or functions. The [C source](../code/tests/data/state.c)
and [C++ entry](../code/tests/data/main.cpp) form one program.

```sh
mkdir -p build
./dimension cc --make --main data code/tests/data/state.c code/tests/data/main.cpp -o build/data.elf
make cc-data-guest
ANOMALOUS_TEST_GXX=1 make cc-data-guest
```

Each launch restores the initial bytes from the approved read-only image.
Their size, including alignment padding, counts against both code and
writable state. Prefer zero-initialized storage for sparse tables. The
linker still rejects TLS and sections requiring read-only protection
after relocation. See
[ADR 0045](adr/0045-initialized-state.md).

The default test checks 32-bit C atomics. The GNU variant also checks
`std::atomic<unsigned>` in C++23. Both exercise lock-free operations in
a single task. There is no thread creation, blocking wait or scheduler
test. See [ADR 0046](adr/0046-integer-atomics.md).

### Initialize C++ objects before main

Use a [NIL driver with static lifetimes](https://github.com/exec-software/exec-nilf/pull/144)
and GNU ld with `READONLY` support. Dimension automatically requests
`--static-lifetimes` when the freestanding C++ driver advertises it.
Older SDKs keep their existing compiler diagnostics.

Choose `--main-void` or `--main NAME` for programs with global constructors
or static destructors. A constructor can use initialized data, allocation
and launch inputs. The [example](../code/tests/lifetimes/library.cpp)
constructs a global string and caches a second string on first use.
Build it with GNU 13 or 14 headers and the large binding.

```sh
mkdir -p build
./dimension c++ --make --libstdc++ --large --startup --main lifetime -Os \
  code/tests/lifetimes/main.cpp code/tests/lifetimes/library.cpp \
  code/tests/lifetimes/handlers.c -o build/lifetime.elf
make cc-lifetimes
```

Pass `--arg return` when launching the example. The local cache is
destroyed first, followed by the C cleanup callback and the two global
objects in reverse order. Use `--env STOP=1 --arg stop` to exit during
construction. Only the first completed object is destroyed in that case.

Each task may register 32 static destructors in addition to its C exit
handlers. Overflow and recursive local initialization terminate the task
with status 70. Guards assume one thread. The native `anomalous_main`
entry supports local statics with trivial destruction. It has no startup
array or destructor service. See [ADR 0063](adr/0063-cxx-lifetimes.md).

### Identify C++ objects at runtime

Use a [NIL driver with RTTI](https://github.com/exec-software/exec-nilf/pull/152)
and compile every polymorphic C++ translation unit with `--rtti`. The
[example](../code/tests/rtti/main.cpp) identifies classes defined in
another file and navigates private, repeated and virtual bases.

```sh
mkdir -p build
./dimension c++ --make --rtti --expanded -Os code/tests/rtti/main.cpp \
  code/tests/rtti/library.cpp -o build/types.elf
make cc-rtti
```

For CMake set `-DANOMALOUS_RTTI=ON` with the Dimension toolchain. C sources
keep their usual options. The linker selects the [LLVM runtime](../notice.md#third-party-work)
from object markers, including members pulled from static archives.
Both the bundled and GNU header profiles provide `<typeinfo>`.

A failed pointer cast returns null. In this profile a failed reference
cast ends the task with `C++ bad_cast`, and applying `typeid` to a null
polymorphic dereference ends it with `C++ bad_typeid`. Both return 70.
See [ADR 0072](adr/0072-cxx-rtti.md) for linking rules and
[ADR 0076](adr/0076-incomplete-type-identity.md) for type identity across
forward declarations.

### Catch C++ exceptions

Use [NIL with DWARF exceptions](https://github.com/exec-software/exec-nilf/pull/153)
and the expanded [floating-point loader](#use-floating-point-arithmetic).
The [example](../code/tests/exceptions/main.cpp) catches a derived object
through its second base and rethrows it across an archive boundary.

```sh
mkdir -p build
./dimension c++ --make --expanded --x87-sse2 --exceptions -Os \
  code/tests/exceptions/main.cpp code/tests/exceptions/library.cpp \
  code/tests/exceptions/bridge.c -o build/exceptions.elf
make cc-exceptions
```

Use `--exceptions --x87-sse2` for each C++ unit. This includes RTTI.
When compiling a C bridge separately, pass `--unwind-tables --x87-sse2`
to `./dimension cc`. The mixed-source Make command above supplies unwind
tables to the C source automatically. For CMake, configure with
`-DANOMALOUS_EXCEPTIONS=ON -DANOMALOUS_X87_SSE2=ON` and give the
executable `target_link_options(program PRIVATE --expanded)`.

With this profile a failed reference cast throws `std::bad_cast` and
a null polymorphic type query throws `std::bad_typeid`. Ordinary allocation
failure throws `std::bad_alloc`. The nothrow forms still return null.
A throw that escapes the program or a `noexcept` function terminates the
task. See [ADR 0073](adr/0073-cxx-exceptions.md) for propagation boundaries,
the emergency allocation reserve and verification steps.

### Recover from container errors

With GNU 13 or 14 headers and the [exception profile](#catch-c-exceptions),
`at()` on an array, deque, vector, string or string view can throw
`std::out_of_range`. An excessive vector or string reservation can throw
`std::length_error`. The [inventory caller](../code/tests/checked/main.cpp)
catches individual errors after a [separate archive](../code/tests/checked/library.cpp)
records and rethrows them. The archive only needs the bundled headers.

```sh
mkdir -p build
./dimension c++ --exceptions --x87-sse2 -Os -c code/tests/checked/library.cpp -o build/stock.o
ar rcs build/stock.a build/stock.o
./dimension c++ --make --libstdc++ --exceptions --x87-sse2 --expanded -Os \
  code/tests/checked/main.cpp build/stock.a -o build/checked.elf
printf 'q0q9a1a9p2p9c2c9z1z9v-s-d0x1q2' > build/requests.bin
make cc-checked
```

Launch the ELF with `--input build/requests.bin`. Each pair selects a
field and index. For example, `q0` reads the first quantity, `q9` requests
an invalid element, and `v-` asks the vector to reserve more than its
maximum size. The final `q2` must still succeed.
See [ADR 0074](adr/0074-checked-errors.md) for message ownership and
the behavior of exception-disabled programs.

### Measure live and peak heap use

Add `--heap-usage` at the final link to measure the payload of live
allocations served by the Dimension allocator. This includes C++ objects
and arrays allocated through the supplied `new` operators. Link with
`--arena-usage` as well to compare payload with the shared Ny cursor.

```sh
mkdir -p build
./dimension cc --make --large --heap-usage --arena-usage -Os \
  code/tests/arena-usage/holes.c -o build/holes.elf
pin=$(./dimension vessel-loader -o build/holes.img \
  --sha256 "$(sha256sum < build/holes.elf | cut -c1-64)" build/holes.elf)
./dimension vessel-launch --sha256 "$pin" build/holes.img build/holes.elf
```

Expect these two lines.

```text
heap live = 000000 bytes, peak = 008226 bytes
arena reserved = 008256 bytes
```

At the peak the program holds 33 and 8,193 bytes. It releases both
before returning. The arena still contains alignment gaps and reusable
slots. A moving `realloc` counts the old and new blocks during the copy.
An in-place resize replaces just the old size. A successful zero-size
allocation counts as one byte. A failed allocation adds nothing.

The sample follows the callbacks and destructors for the selected exit
path. Remaining bytes can include deliberately retained storage.
Direct Ny allocations and replacement allocators that bypass the
Dimension allocator are excluded. A region reset starts both counters
over. See [ADR 0091](adr/0091-heap-usage.md) and `make cc-heap-usage`.

### Measure arena reservations

Pass `--arena-usage` to `vessel-link` or to the final `--make` command.
For example, the large version of the reuse test reserves 8,256 bytes.

```sh
mkdir -p build
./dimension cc --make --large --arena-usage -Os \
  code/tests/arena-usage/holes.c -o build/holes.elf
make cc-arena-usage
```

The final console record reads `arena reserved = 008256 bytes`, even
though the test frees every C block. The cursor includes Ny allocations,
padding and space available for reuse. It measures the active region at
application exit. A reset starts a new count. Fatal failures can prevent
reporting. See [ADR 0084](adr/0084-arena-usage.md).

Reserve one console record per measurement. After file writeback, the
heap report comes first, then the arena report, then the stack report.
Formatting can contribute to the observed stack depth. The reports go
to the console even when `--stdout-file` saves a binary reply.

### Measure stack writes

Pass `--stack-usage` to `vessel-link` or to the final `--make` command.
Build both patterns from the same source and launch each with the same input.
The [test program](../code/tests/stack-usage/probe.cpp) deliberately uses
a 1,536-byte local buffer and returns 17.

```sh
mkdir -p build
for pattern in 0xa5 0x5a; do
  ./dimension c++ --make --large --stack-usage "$pattern" -Os \
    code/tests/stack-usage/probe.cpp -o "build/stack-$pattern.elf"
done
make cc-stack-usage
```

A normal return appends `stack write depth >= NNNNN bytes` as a separate
console record. Keep the higher reading. It includes the measurement frame
and can miss unwritten or restored stack space. Fatal task failures bypass
reporting. See [ADR 0075](adr/0075-stack-usage.md) for the exact interval.
Run `make cc-checked-usage` to measure the same inventory input with
both patterns and verify the application output against Linux.

### Check the CPython built-in table

Use x86-64 Linux with CPython 3 and the matching development headers and
generated `config.c`. This optional test was exercised with CPython 3.12.3.
Set `NIL_SDK` and `ANOMALOUS_ROOT` as for a large guest.

```sh
PYTHON_FOR_BUILD=python3.12 make cc-python-table
```

The test uses the interpreter's `sysconfig` paths. Set `PYTHON_INCLUDE` to
the directory containing `Python.h` and `PYTHON_CONFIG_C` to the generated
source if they live elsewhere. The guest compiles the original table and
CPython's own import headers. A [test-only prelude](../code/tests/python-table/Python.h)
supplies static linkage declarations without importing Linux configuration.
Generated callbacks report which function pointer was invoked.

On the tested installation, the 60 built-ins included 58 callbacks and
two null entries. Each record occupied 16 bytes with 8-byte alignment
and offsets 0 and 8. The two guest launches must reproduce the matching
host's results even after the first launch mutates the table. Counts vary
by build. This does not run the Python interpreter or load an extension.
See [ADR 0048](adr/0048-cpython-table.md).

With CPython 3.12, the same command runs a second C program using
`object.h` and the 3.11 limited API setting. It compares `PyObject` and
`PyVarObject` layout with the host and exercises 64 allocation, reference
and release cycles per launch. A test deallocator checks the final count
and releases raw storage. The program creates no Python types. See
[ADR 0049](adr/0049-cpython-objects.md).

### Check the CPython numeric calling convention

Use a standard CPython 3.12 release build with matching development
headers and shared library. Set up the [floating-point console](#use-floating-point-arithmetic),
then run the numeric C probe.

```sh
PYTHON_FOR_BUILD=python3.12 make cc-python-numeric
```

The host passes live float and complex objects to a [freestanding C reader](../code/tests/python-table/numeric.c).
The same compiled reader runs twice on Anomalous with raw records. Each
run checks 28,672 calls with register and stack arguments and two-double
return values. See [ADR 0070](adr/0070-cpython-numeric-abi.md) for the
measured layouts and limits. No interpreter runs in the guest.

### Cross-compile the HAG driver registry

Set `HAG_ROOT` and `ANOMALOUS_ROOT` as above. Use the debug-capable NIL
driver, the snapshot-enabled OS, CMake, Ninja, GNU binutils and QEMU.

```sh
make cc-hag-registry
elf=build/hag-registry.elf
address=$(nm -P "$elf" | awk '$1 == "hagDriverFind" {print $3}')
./dimension vessel-addr2line "$elf" "$address"
```

The [original registry](https://github.com/exec-software/exec-hag/blob/93c464c6c6256b142bb0cef3bae3f3eb03b63326/legacy/hag/driver/registry.c)
selects a driver by probe result and score. The [C++ frontend](../code/tests/hag/registry/main.cpp)
loads a writable table of test callbacks and checks lock calls on one
thread. The CMake build
links the registry as `-lhag-dispatch`. Compare four launches with the
host and check six input refusals. The selection uses fixture records
read through `stdin`. No GPU is opened. A private empty include supplies
an unused header missing in the archived tree. See
[ADR 0036](adr/0036-hag-driver-registry.md).

### Report a captured render node

Use the snapshot-enabled OS above and set `HAG_ROOT` as shown. The
following build uses the same archived source with a different platform
provider. It writes a deterministic Intel fixture, its hosted report
and a guest ELF. Keep the digest returned by the loader.

```sh
make cc-hag-snapshot
hag=$(sha256sum < build/hag-snapshot.elf | cut -d' ' -f1)
disk=$(./dimension vessel-loader -o build/hag-input.img --sha256 "$hag" build/hag-snapshot.elf)
./dimension vessel-launch --sha256 "$disk" build/hag-input.img \
  --input build/hag-snapshot.bin build/hag-snapshot.elf > build/guest.txt
cmp build/hag-snapshot.txt build/guest.txt
```

To use a Linux render node present on your machine, capture its metadata
and run the same disk and ELF again.

```sh
python3 -B code/tests/hag/capture.py --node renderD128 > build/node.bin
./dimension vessel-launch --sha256 "$disk" build/hag-input.img \
  --input build/node.bin build/hag-snapshot.elf
```

The host reads the PCI vendor and device attributes from sysfs. It
never opens the GPU. The record holds three little-endian 16-bit values
for the render minor (128–191), vendor and device. The adapter rejects
missing, short or extra data, invalid minors and reserved vendors 0 and
65535 with status 2 before HAG prints anything. The path in the report
is a label for the source device.

Run `make cc-input` with `HAG_ROOT` set for guest and hosted comparisons.
Set either `HAG_RENDER_NODE=renderD128` or `HAG_SNAPSHOT=/path/to/node.bin`
to select your own record. Both variables also work with `make cc-hag-snapshot`.

### Boot the C program under QEMU

Use an OS clone containing commit `21f7364c` and its pinned runtime.
Set `ANOMALOUS_RUNTIME` if the runtime is installed outside that clone.
Install the OS Rust build prerequisites, GNU patch and QEMU for x86-64.
With the same environment as above, run these commands from the kit root.

```sh
make cc-hag-vessel
cat build/hag-info.json
```

The [test](../code/tests/hag/boot.sh) runs in a private OS export.
The kernel checks each of the four console writes against the original
HAG text and checks exit status zero. Changing one title byte must cause
a rejection. The two transcripts are `build/qemu_hag_info.log` and
`build/qemu_hag_info_rejected.log`. The successful image can be replayed
without rebuilding it.

```sh
qemu-system-x86_64 -machine q35 -accel tcg -m 96M \
    -drive format=raw,file=build/hag-info.img,snapshot=on \
    -nic none -no-reboot -display none -monitor none -serial stdio \
    -device isa-debug-exit,iobase=0xf4,iosize=0x04
```

Expect the final serial event `kernel.hag_info.passed` and QEMU status
33 from the debug-exit device. The guest program itself exits 0.
[ADR 0023](adr/0023-hag-info-vessel.md) describes the scope of the
test profile. It cannot launch an arbitrary ELF.

## Compile the NDK example as native C

Set `ANOMALOUS_ROOT` to an assembled OS checkout with the
[Android NDK sample](https://github.com/exec-software/exec-anomalous-tools-android-ndk/blob/f57f75f6791d4720cee2d525d8a2fd286aa40307/hello.c)
in `tools/android-ndk`. To select its repository separately, set
`NDK_SAMPLE_ROOT`. The test reads only the pinned source file.

```sh
make cc-ndk
approved=$(sha256sum < build/ndk-hello.elf | cut -d' ' -f1)
./dimension vessel-run --sha256 "$approved" build/ndk-hello.elf > build/guest-hello.txt
cmp build/ndk-hello.txt build/guest-hello.txt
```

The expected line is `Android on Anomalous`. It comes from the original
C program. The compiled ELF uses the native Ny entry and the
[console write adapter](adr/0031-descriptor-output.md). It contains no
Android binary or Bionic runtime.

## A2E delivery guest

The Linux A2E runtime supports Dimension for the C program that loads an
ANPG edition. With a compatible clone of
[the A2E runtime](https://github.com/exec-software/exec-anomalous-linux-a2eruntime/commit/a4724e7b3ca89cedcaf1449dc057b20ddc32a37d),
use an absolute path to the kit driver. Run from the kit root with the
SDK installed or `NIL_SDK` set to an absolute path.

```sh
export A2E_DIMENSION="$PWD/dimension"
cd /path/to/exec-anomalous-linux-a2eruntime
python3 -B -m unittest discover -s tests -p test_guest.py -v
```

This executes the delivery guest through ANPG on Linux. The Linux host
and the interpreter still use the original toolchain. The delivery test
covers both server and desktop editions, multiple reads, malformed
compression and invalid NIL sections.

## Execute and Djinn

Use the [Djinn package guide](djinn.md) to inspect, check and package the
Dimension source checkout. For a self-contained kit with the setup script
and Execute tool sources, use `make verify-package` in a Git checkout.

The [project manifest](../code/examples/nil.project.nildata) uses
`nil.project.v1` with a project name, entry point, `includePaths` and
`outputDirectory`. Stage a new include directory from the kit root.

```sh
./dimension stage "$project/dimensions" anomalous.application anomalous.desk anomalous.settings
```

Use regular files. The module resolver maps a dotted module name to a
nested path. The kit's authoring directories use a different layout.
The staging command checks the requested pins and compiler reflection
before copying. Choosing a fresh output directory prevents accidental
mixing of editions.

For a development project already managed by Djinn with a local
`.execute` directory, point `DJINN` at the trusted CLI and run the checks
on a synthetic project.

```sh
"$DJINN" check --project "$project"
"$DJINN" build --project "$project"
```

The Djinn check used a separate synthetic Matrix entry and a Ny module
under `dimensions/anomalous/sample.ny`. Its audit refused an in-project
symlink. The shipped workbench uses `nilbuild` directly. A project can
use `projectReferences` for local projects. Git dependencies identify
the name, Git source and one tag or commit. A `nil.package.v1` library
publishes `importPaths`. None of these build fields authorizes a verb.

## Atoma

Anomalous selects Atoma as its default agent. The independently versioned
`exec-anomalous-vessels-atoma` package mounts at `vessels/atoma` in the OS
checkout. It supplies the native default identity and readiness used by
the guest presentation. The installed name stays visible while the
agent is offline, and ordinary desk controls remain usable.

Applications should declare typed operations with discoverable effects.
Use the same host-controlled preview and authorization path when a
person or an agent asks to run an operation. The platform broker must
resolve the current principal, attendance and grants from the live
session, then recheck them before dispatch. It must attribute decisions
and outcomes in the audit trail, honor revocation and cancel work when
the authorized request is withdrawn.

Treat model text and requests from a paired phone or Atoma Host as
inputs to the conversation. A pairing or chat identity grants no native
warrant. For the existing hosted patterns, see the [warrant
guide](../code/anomalous.warrant/readme.md) and [admission
guide](../code/anomalous.admission/readme.md).

Current validation covers native default selection and offline guest
presentation. Authenticated native operations and their transport
remain specified. The kit defines no Atoma client API, host binding or
transport. See [the decision record](adr/0008-atoma-default-agent.md).

## Covenant package management

Check the [Covenant approval contract](../code/anomalous.covenant/readme.md)
against a provider checkout. The host reads its declaration without
running provider code or switching generations.

```sh
export COVENANT_ROOT=/path/to/exec-anomalous-vessels-covenant
./dimension reactor "$COVENANT_ROOT/code/covenant.nildata" packages
make covenant
```

An approved check reads local state. A separate, attended approval covers
one update or rollback. Resolve the live plan under the provider lock
before use. The provider owns package verification and activation.

## Storage Cleanup

Run the hosted checks against the [cleanup service](https://github.com/exec-software/exec-anomalous-vessels-cleanup).
The kit reads the service declaration and compiles the test client from
its own sources. The check never invokes storage operations.

```sh
export CLEANUP_ROOT=/path/to/exec-anomalous-vessels-cleanup
./dimension reactor "$CLEANUP_ROOT/code/cleanup.nildata" storage
make cleanup
```

See [the host sequence](../code/anomalous.cleanup/readme.md) for the
approval boundary and the provider's responsibilities.

## Atom presentation

Run the [hosted example](../code/examples/presentation.ny) or stage the
[contract](../code/anomalous.presentation/readme.md) for a Ny or Matrix
client. Choose an unused path for the include directory.

```sh
./dimension presentation
./dimension show anomalous.presentation
./dimension reach anomalous.presentation resolve_control
./dimension stage build/atom-include anomalous.presentation
make presentation
DIMENSION_PRESENTATION_NATIVE=1 make presentation
```

The example prints `Atom presentation ready.` after checking the sample
controls. The last command requires a Linux LLVM SDK with `nilassembler`
and `nillinker`. It compares the two staged clients with the strict VM.
The [presentation decision](adr/0092-atom-presentation.md) describes
the host's role. This API does not grant input, draw a surface or execute
the selected command.

## Lambda, desk and profiles

- `make lambda` checks the projected manifest and Reactor search against
  Lambda's own sources. The interpreter at `167ae3a` passed. Native
  compilation of the same bridge requires record arrays. With Lambda at
  `4d53730`, Linux host SDKs `d4441ae` and `dfd0800` both matched the VM.
  Set `DIMENSION_LAMBDA_NATIVE=1` and `NIL_SDK` for the native comparison.
- `make consumers` additionally reads Monitor, Signal and Antimatter Next from
  their own checkouts. It checks the CPU and memory cards, metric access
  requests, three Next layouts, conversation ports and the headless
  interface preference. It refuses an undeclared send action. Only package
  data crosses this boundary. These checks neither run the worker nor
  start a chat. The [wire example](../code/examples/monitor_wire.ny)
  supplies synthetic readings and host approvals. It checks the two
  Lambda v1 descriptors as unescaped ASCII files of at most 8192 bytes.
  Set `DIMENSION_WIRING_NATIVE=1` with a compatible host SDK to compare
  native and interpreted wire delivery.
- A tab's `id` identifies a live desk. A package ID and view ID identify a
  reusable layout. A title is mutable. A host must recheck desk generation
  and active ID before routing an action. Drawer settings use an edge and
  an anchor from 0 through 1000. See [desk](../code/anomalous.desk/readme.md).
- For independent modules such as system monitor cards, let the trusted
  host resolve and supervise the worker. A discovery record cannot specify
  the executable, restart policy or permission to inspect another process.
- The workbench uses separate contexts for `default`, `a2e` and
  `named.review`. Antimatter Next can isolate its own profiles the same
  way. It should keep a large layout in private storage and save a compact
  versioned reference in a setting. Check the reference and the caller's
  access again on every resolution. This is an integration pattern. The
  workbench does not load Antimatter or verify a Reliquary.

From the kit root, supply either checkout override if it is not a sibling.

```sh
LAMBDA_ROOT=/path/to/exec-lambda ANTIMATTER_ROOT=/path/to/exec-antimatter-next make consumers
```

## Reactor placement

```sh
export LAMBDA_ROOT=/path/to/exec-lambda
export FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission
export ANOMALOUS_ROOT=/path/to/exec-anomalous
export OCULUS_ROOT="$ANOMALOUS_ROOT/oculus"
./dimension palette "$FISSION_ROOT/code/fission.nildata"
make reactor fission-placement
# With a compatible Linux LLVM SDK in NIL_SDK
DIMENSION_REACTOR_NATIVE=1 make reactor fission-placement oculus-reactor
```

For Photon, set `PHOTON_ROOT` to its checkout and `LAMBDA_ROOT` to Lambda.
Run `make photon-placement` to read the package declaration and check
both the shipped stack and the placement of `org.anomalous.photon.page`
on a personal field. The check exercises Lambda's actual layout code
without launching a browser. Use `DIMENSION_REACTOR_NATIVE=1` for the
native comparison. The check also moves a tab, verifies that the old menu
is stale and confirms that a same-position drop preserves a fresh menu.
See [ADR 0012](adr/0012-desk-removal-and-free-placement.md) and
[ADR 0018](adr/0018-desk-reordering.md).

The [Reactor API](../code/anomalous.reactor/readme.md) exposes Fission's
status and lifecycle cards. Its headless host stays out of the placement
list. The Lambda adapter appends both cards to an existing Studio desk
or leaves the page and names unchanged. No VM is started by this check.

Run `DIMENSION_LAMBDA_NATIVE=1 make lambda` with only `LAMBDA_ROOT` and
the SDK to test the package header drop. The bridge appends the default
view to a matching tile, preserves a one-card stack and rejects a field
or mismatched arrangement. The host owns replacement and undo.

With `OCULUS_ROOT` set, the Oculus check exports the Anomalous and Lambda
heads from local Git history. It reads the Oculus and Cleanup revisions
from the OS gitlinks and the desk source list from the OS Djinn driver.
Supply a separate Oculus checkout if it contains the pinned commit.
Initialize `vessels/cleanup` in the OS checkout. Leave `OCULUS_ROOT` unset
to use the legacy monorepo pins Anomalous `519a097` and Lambda `0285106`.
Override `OCULUS_REVISION` (the OS commit) and `LAMBDA_REVISION` to test
another pair. The check compares the IDs, order and availability of six
commands, creates a profile and places Monitor on Signal's desk. Undo
and redo must each cover the entire change. The test runs in memory
with a temporary home and no connection to the running desktop.

## Installed applications

```sh
make inventory
FISSION_PREFIX=/path/to/packaged/fission make fission-inventory
ANOMALOUS_ROOT=/path/to/exec-anomalous make program-inventory
# Optional native comparison with a matched Linux LLVM SDK in NIL_SDK
FISSION_PREFIX=/path/to/packaged/fission DIMENSION_INVENTORY_NATIVE=1 make inventory fission-inventory
ANOMALOUS_ROOT=/path/to/exec-anomalous DIMENSION_INVENTORY_NATIVE=1 make program-inventory
```

The [host API](../code/anomalous.inventory/readme.md) persists a scoped
set of object references. The [Fission example](../code/examples/fission_inventory.ny)
uses a trusted Linux package with `lib/fission` under its prefix. The
test copies 15 specified regular files to private storage, measures their
relative names and bytes, and checks a relocation and a change to
`machine.py` alone. It resolves four commands and a two-card view, then
simulates an attended status read and checks replay and revocation.
This test never runs the supplied Fission code. Measure all inputs to a
real launch under the provider's own policy.

The Anomalous check archives revision `18bd5294917f679be1d54a33a4f8db0e14178bd0`
by default. Set `ANOMALOUS_REVISION` to select a different compatible
commit. It needs the OS toolchain, cached Cargo dependencies and `jq`.
The OS inspector refuses the unsigned console fixture under an empty
service ceiling. With `console_write` it supplies an image measurement and
a service decision. A fixed host mapping checks that requirement against
a headless declaration before activation and on restart. The image digest
alone cannot approve publication. The example contributes no placement
commands and the inspector reports no execution.

## Native Uniscreen controls

```sh
ANOMALOUS_ROOT=/path/to/exec-anomalous make uniscreen
```

Use a checkout containing the full-word search fix from Anomalous
`4421df1` or its equivalent. The test uses the checkout's committed
`HEAD` unless you set `ANOMALOUS_REVISION`. At `18bd529`, the prefix
`react` worked but the full query `reactor` faulted on its seventh
character and returned to the bootstrap shell. The test keeps the
full query as a regression check.

The test exports the OS to a private build directory and uses the
checkout's pinned runtime for the guest. The host SDK reads the same
desk actions as the guest build.
It finds Reactor by title, predicts the shortcut conflict with Settings
and supplies a valid replacement key.

The test boots a disposable QEMU image with networking and the display
window disabled. It compares the menu pixels after direct invocation,
search, remapping and session restart. The shell must report resource
release and the first frame must return unchanged. The native guest
offers built-in instruments. Installed third-party cards still use the
hosted path above.

## Headless Oculus wiring

`make oculus-wiring` exports trusted Git revisions of the two projects,
compiles the Oculus desk with Lambda's host code, and drives permission
and cable controls in memory. Both revisions default to their respective
`HEAD`. This requires the newer Linux host SDK. The pinned kit compiler
can run `make wiring` and the declaration example independently.

```sh
export ANOMALOUS_ROOT=/path/to/exec-anomalous LAMBDA_ROOT=/path/to/exec-lambda
export NIL_SDK=/path/to/compatible/linux/sdk
OCULUS_REVISION=c0e6304 LAMBDA_REVISION=ffa31a5 DIMENSION_WIRING_NATIVE=1 make oculus-wiring
```

This combination passed with NIL development build `b4003ee`. Use local
clones containing those commits or select compatible revisions. Build
fresh NIL files with a matching compiler, VM and native tools. Some older
binary NIL editions lack the typed array metadata the newer VM requires.

The fixture compares independent Lambda and Dimension deliveries of a
synthetic 614-permille reading. It parks the connection by withdrawing
Monitor access, then exercises deletion on a fresh desk. Both paths
withhold a pending sample. The comparison uses the real desk code and
synthetic sessions. It neither installs a provider nor changes the running
desktop. Hosts must call the API themselves at their delivery boundary.

## Private preferences on a Linux host

Use [`open_portable_settings`](../code/anomalous.settings/readme.md#keep-settings-across-restarts)
for Fission machine defaults and other preferences shared with a native
host. Integer, boolean and NUL-free text settings use the same bytes under
both runtimes. A binding still requires an independent host decision.

```sh
make portable-settings properties
# With a matched Linux LLVM SDK in NIL_SDK
DIMENSION_SETTINGS_NATIVE=1 DIMENSION_PROPERTIES_NATIVE=1 make portable-settings properties
```

The cross-runtime check updates a machine memory value from 512 to 1024
and reopens it from the other runtime. It also checks version conflicts,
the 256-byte boundary and refusal of a legacy value containing NUL.
The native property check runs the same editor and assistant processes
through a compiled host, including restart and reauthorization.

`make properties` checks a real editor process and a read-only assistant
against [a Ny preferences host](../code/examples/property_host.ny).
The supervisor checks Linux credentials and selects the corresponding
authority for each request. A single-property binding also serves a
trusted host that stores an opaque pointer. For example, Oculus can use
`bind_setting(store, scope, "private", "layout", "read_write")` for its
two-slot layout pointer. Before publishing a spare it can call
`settings_current(session)` and verify the selected companion object.
A successful versioned write commits the new pointer. These calls do
not make the two objects an atomic filesystem transaction.

## Native Linux presentation

The optional [HTML preview](../code/anomalous.html/readme.md) ships as
source. It needs the mount-capable host SDK, external web sources and a
trusted WebKitGTK provider. The tested combination was Oculus host
`d4441ae`, web `082af3a` and WebView `90f953f`. The VM and native client
both passed `make html-https` on an isolated Linux display. Stage
`anomalous.html` alongside `anomalous.application` for a browser card.
Supply both web source directories separately to the project. Photon can call
`load_web(view, address)` after `Ready`. The [navigation contract](adr/0010-explicit-web-navigation.md)
leaves redirect and link approval with the host. The offline fixture
checks HTTP and HTTPS success, refusal of an untrusted certificate and
separate events in two mounted views. [ADR 0011](adr/0011-hosted-html-consumers.md)
describes the private trust setup. No provider binaries are distributed. A host must verify the
private server before calling `load_local`. A page message is never proof
of caller identity.

For a persistent Photon view, explicitly stage
[anomalous.html.profile](../code/anomalous.html.profile/readme.md). The
host supplies a private directory and imports both the base and profile
modules. `mount_profile_html` returns the standard pending HTML control.
Keep the temporary mount path for older SDKs. See
[ADR 0019](adr/0019-optional-website-profiles.md) for the lifetime and
verification requirements.

## Hivemind

Run `HIVE_SDK=/path/to/Hivemind/sdk make hivemind` with the graph-enabled
development SDK. The pinned default compiler cannot read `.hvb`. The
[Ny host](../code/tests/hivemind/main.ny) owns three sample warrant
verdicts and a 64-bit count. A typed graph function receives just the count
and a boolean. It counts one refusal eligible for review. Only a trusted
decision maker can actually approve it.

The binary graph source can be regenerated from
[author.py](../code/tests/hivemind/author.py) using the matching SDK's
`hive.zip`. No Python runtime is needed for the test. Consumers tracking
live probes should retain source, function, node ID and generation together.
A regenerated graph may renumber nodes. The fixture tests the typed call
only. Hot reload and migration belong to the graph host.

## OS and compatibility runtimes

[The Ny vessel](adr/0003-vessel-links.md) checks a single supervised
image and host-provisioned loopback. A2E separately verifies experimental
signed A2E1 packages and their runtime identities on Linux. A successful
compatibility launch does not confer Anomalous kernel grants. The host
must resolve the image, actor, allowed services and lifetime independently.
The kit has no API for trusting a suffix, claiming a signer or choosing
a loader through an application declaration.

## Fission and A2E

`make fission` checks the exported `org.anomalous.fission` declaration.
The public summary is separate from `fission.vm.status.read`. Start,
pause, resume and shutdown each require the corresponding `fission.vm.*`
right. The [host example](../code/examples/fission.ny) uses sample approvals
and a simulated paused state. Its control checks never start a provider.

For the compatibility comparison use trusted local source trees on x86-64
Linux with Python 3, cryptography, GNU build tools, liblz4 and the pinned
Linux NIL SDK. This target compiles Fission's Ny module and runs source
from the A2E checkout. Set the paths explicitly if the projects are not
siblings of this kit.

```sh
export FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission
export A2E_ROOT=/path/to/exec-anomalous-linux-a2eruntime
make fission a2e
```

`make a2e` checks the same binary NIL edition on the Linux interpreter and
the experimental A2E ANPG runtime. It signs a disposable test envelope in
memory, uses both roles of the existing Antimatter profile and requires
only `edition_read`. The direct `main` call initializes warrant constants.
The test verifies the program digest, signed envelope identity, return
value and output. No account, installed key, display or running guest is used.

The test checks the public package inspection result, role digests,
signing identity and read-only grant, then requires refusal of an unapproved
Linux probe. The guest checks Fission's state predictions, unattended
action policy and two desks sharing one title. After switching desks, the
display must carry the new generation, layer and drawer placement without
carrying forward the previous desk's guest action. Both roles distinguish
a saved usage wire from a connected one, keep the snapshots independent
and reject absent or mistyped endpoints. Both also check shortcut dispatch
for enabled, disabled and reserved combinations. A mixed-case search
must find a disabled card without enabling it. Remapping a shortcut
must keep the source rows unchanged and reject conflicting assignments.
Use an A2E runtime with Boolean array append and character comparison
support. Older development snapshots stopped in `bind_commands` or
`search_commands` before completing those checks.

This check exercises metadata and command selection only. It
does not run the full host approval service, deliver a live value or
admit Fission as a standalone A2E application. That path still requires
support for the emitted NIL version, file access, regular expressions and
class updates. An unsupported instruction is a runtime failure. Only a
completed policy evaluation can report a permission refusal.

## Live Fission guests

The optional live checks use the project's trusted Linux development
launcher, QEMU TCG, GNU `as` and `ld`, and the Linux NIL SDK. They copy the
launcher and sources to a private directory. No active desktop, existing VM
session or installed guest disk is used.

```sh
FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission make fission-live
# For a native OS boot, first run make image in the Anomalous OS checkout.
export ANOMALOUS_IMAGE=/path/to/exec-anomalous/build/anomalous.img
FISSION_ROOT=/path/to/exec-anomalous-reliquary-fission make fission-anomalous
```

The first command builds the disposable BIOS fixture. The second copies a
trusted 16 MiB raw Anomalous build artifact and waits for `boot.ready` on
the serial channel in each VM. The image path is a test operator input.
Neither the application nor a guest passes a media path to the host.

The [Ny controller](../code/tests/fission_live.ny) simulates separate
person and assistant sessions, independent approvals and a logical clock.
The [test driver](../code/tests/fission_live.py) gives the host a fresh
opaque generation before each launch and observes real state through
Fission. The [session API](../code/anomalous.admission/readme.md#bind-a-session-and-check-a-receipt)
keeps a single pending approval per binding. Each recorded decision is
checked without placing guest state in the receipt. The driver accepts
exactly ten actions across two guests, checking each
response before continuing. Seven refused attempts must emit no command.
They cover cancellation, the wrong principal, an incompatible operation,
replay, lost attendance, expiry and an unused shutdown approval for the
previous generation of the same guest slot. Both guests must exit and
leave the original image unchanged and their scratch directory empty.

This private pipe is test infrastructure. A production provider must own
the authenticated session, policy, media and guest lifetime, and serialize
the final check with dispatch. The example does not authenticate a person
or assistant or turn the Linux provider into a kernel service.
