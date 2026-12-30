#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
root=$PWD
NIL_SDK=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK
if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
    ANOMALOUS_ROOT=$(cd "$ANOMALOUS_ROOT" && pwd -P)
    export ANOMALOUS_ROOT
fi
archive=$NIL_SDK/nillib/native/libnilruntime_freestanding.a
if [[ ! -f $archive ]]; then archive=$NIL_SDK/libnilruntime_freestanding.a; fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc proof.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cd "$stage"
kit=$root/dimension
"$kit" cc --host "$root/code/examples/hello.c" -o hello
[[ $(./hello) == 'Hello from Anomalous Dimension!' ]]
cat > hosted.cpp <<'CPP'
#include <algorithm>
#include <array>
#include <ranges>
#include <string_view>
#include <vector>

int main() {
    using namespace std::literals;
    const std::vector names{"anomalous.rite"sv, "other"sv, "anomalous.warrant"sv};
    auto dimensions = names | std::views::filter([](auto name) { return name.contains("anomalous."); });
    return std::ranges::equal(dimensions, std::array{"anomalous.rite"sv, "anomalous.warrant"sv}) ? 0 : 1;
}
CPP
"$kit" c++ --host -Wall -Wextra -Werror -pedantic-errors hosted.cpp -o hosted
./hosted
echo 'Hosted C and C++23 ranges and string checks passed.'

"$kit" cc -c -DANOMALOUS_TEST_REUSE -Wall -Wextra -Werror -pedantic-errors "$root/code/examples/compare.c" -o compare.o
"$kit" c++ -c -Wall -Wextra -Werror -pedantic-errors "$root/code/examples/compare.cpp" -o 'compare C++.o'
"$kit" c++ -c -Wall -Wextra -Werror -pedantic-errors "$root/code/examples/vessel.cpp" -o vessel.o
strict=(-c -Wall -Wextra -Werror -pedantic-errors)
"$kit" cc "${strict[@]}" "$root/code/examples/storage.c" -o storage.o
for name in strings stdbit alloc stdio console integer ctype write; do
    "$kit" cc "${strict[@]}" "$root/code/tests/$name.c" -o "test-$name.o"
done
# Exercise the default headers even with a global GNU selection.
for name in integer ctype; do
    env -u ANOMALOUS_GXX_INCLUDE -u ANOMALOUS_GXX_CONFIG "$kit" c++ "${strict[@]}" \
        "$root/code/tests/$name.cpp" -o "test-$name-cxx.o"
done
for name in strings alloc exhaust; do
    "$kit" c++ "${strict[@]}" "$root/code/tests/$name.cpp" -o "test-$name-cxx.o"
done
"$kit" cc -E -dM /dev/null > macros
grep -Fxq '#define __ANOMALOUS__ 1' macros
grep -Fxq '#define __STDC_HOSTED__ 0' macros

# Execute the actual cross-compiled functions without replacing the Linux
# C library. A static Linux test entry exits with the function's result.
cat > test.c <<'C'
#include <stdint.h>
#include <string.h>
#pragma weak strstr
extern int64_t anomalous_vessel_text_equal(const char *, const char *);
extern int test_strings(void), test_cpp_strings(void), test_stdbit(void);
extern int test_stdio(void);
extern int test_ctype(void), test_cpp_ctype(void);
extern int test_integer(void), test_cpp_integer(void);
extern int test_alloc(void), test_cpp_alloc(void);
extern int32_t anomalous_main(void);
extern void nyrt_heap_init(void *, uint64_t);
extern uint64_t nyrt_heap_used(void);
extern void nyrt_context_begin(int, const char *const *);
extern void nyrt_context_end(void);

static int run_checks(void) {
    char data[36];
    if (memset(data, 0x1ff, sizeof data) != data || (unsigned char)data[0] != 255)
        return 1;
    if (memcpy(data, "abcdef", 7) != data || strlen(data) != 6 || strcmp(data, "abcdef"))
        return 2;
    if (memmove(data + 1, data, 6) != data + 1 || memcmp(data, "aabcdef", 7))
        return 3;
    if (memmove(data, data + 1, 6) != data || memcmp(data, "abcdef", 6))
        return 4;
    if (memcmp("\xff", "\x7f", 1) <= 0 || memcmp("\x7f", "\xff", 1) >= 0 || memcmp(data, data + 1, 0))
        return 5;
    if (!anomalous_vessel_text_equal("hello", "hello") ||
        anomalous_vessel_text_equal("hell", "hello") || anomalous_vessel_text_equal("hello", "hell"))
        return 6;
    memset(data, 'x', sizeof data);
    data[32] = 0;
    if (!anomalous_vessel_text_equal(data, data))
        return 7;
    data[32] = 'x';
    data[33] = 0;
    return anomalous_vessel_text_equal(data, data) ? 8 : 0;
}

int test_main(void) {
    // The weak probe must not mask the strong import from strings.c.
    if (!strstr) return 10;
    if (test_stdbit()) return 11;
    if (test_strings()) return 12;
    if (test_cpp_strings()) return 13;
    int result = test_stdio();
    if (result) return 140 + result;
    result = test_integer();
    if (result) return 160 + result;
    result = test_cpp_integer();
    if (result) return 180 + result;
    result = test_ctype();
    if (result) return 200 + result;
    result = test_cpp_ctype();
    if (result) return 210 + result;
    result = test_alloc();
    if (result) return 40 + result;
    result = test_cpp_alloc();
    if (result) return 80 + result;
    alignas(16) static unsigned char region[4096];
    nyrt_heap_init(region, sizeof region);
    nyrt_context_begin(0, NULL);
    const char *reading = "123456789012345";
    if (!anomalous_vessel_text_equal(reading, reading) || nyrt_heap_used() != 16)
        return 17;
    result = anomalous_main();
    if (result) return 120 + result;
    result = run_checks();
    nyrt_context_end();
    nyrt_heap_init(NULL, 0);
    if (anomalous_vessel_text_equal("hello", "hello"))
        return 16; // Allocation failure must not look like a match.
    return result;
}
C
cat > start.S <<'ASM'
.globl _start
_start:
    call test_main
    mov %eax, %edi
    mov $60, %eax
    syscall
.section .note.GNU-stack,"",@progbits
ASM
as --64 --fatal-warnings -o start.o start.S
"$kit" cc -c test.c -o test.o
objects=(test.o storage.o compare.o 'compare C++.o' test-strings{,-cxx}.o test-alloc{,-cxx}.o test-stdbit.o)
objects+=(test-stdio.o test-integer{,-cxx}.o test-ctype{,-cxx}.o)
mkdir library
"$root/code/kit/vessel-library.sh" library "${objects[@]}" test-exhaust-cxx.o
ld -static -nostdlib --no-undefined @library/heap.ldflags start.o "${objects[@]}" library/libvessel.a "$archive" -o run
./run
# Only these probes provide a console. Buffer formatting above must
# work without it, including when the rest of stdio is unreferenced.
for name in console write; do
    mkdir "$name"
    "$root/code/kit/vessel-library.sh" "$name" "test-$name.o"
    ld -static -nostdlib --no-undefined --defsym "test_main=test_$name" start.o "test-$name.o" \
        "$name/libvessel.a" "$archive" -o "$name-check"
    "./$name-check"
done
echo 'Descriptor, byte count, UTF-8 and reply checks passed for stdout write.'
echo 'C locale classification and case conversion passed for all bytes and EOF.'
echo 'C23 integer conversions, range errors, end pointers and C++ wrappers passed.'
echo 'Bounded formatting, UTF-8 console output, refused and partial writes passed.'
echo 'C23 bit operations, owned strings, 2048 mixed allocation steps and 320 C++ reuse rounds passed.'
echo '320 successive 16-byte snapshots used one 16-byte slot.'

# Keep the two C prototypes distinct. Use the same startup source as the
# real link, and verify both writable argv storage and status propagation.
cat > arguments.c <<'C'
int main(int argc, char **argv) {
    if (argc != 1 || !argv || !argv[0] || argv[1])
        return 1;
    const char name[] = "sample-1.0";
    for (unsigned i = 0; i < sizeof name; ++i)
        if (argv[0][i] != name[i])
            return 2;
    argv[0][0] = 'S';
    return argv[0][0] == 'S' ? 24 : 3;
}
C
echo 'int main(void) { return 25; }' > noargs.c
for app in arguments noargs; do
    if [[ $app == arguments ]]; then
        define='-DANOMALOUS_PROGRAM_NAME="sample-1.0"'
        expected=24
    else
        define=-DANOMALOUS_MAIN_VOID=1
        expected=25
    fi
    "$kit" cc "${strict[@]}" "$app.c" -o "$app.o"
    "$kit" cc "${strict[@]}" "$define" "$root/code/kit/main.c" -o adapter.o
    ld -static -nostdlib --no-undefined --defsym test_main=anomalous_main start.o adapter.o "$app.o" -o entry
    status=0
    ./entry || status=$?
    [[ $status == "$expected" ]] || exit 1
done
echo 'Both C main signatures, argument layout and exit codes passed.'

# Test the actual runtime failure path separately from the returning checks.
cat > hook.S <<'ASM'
.section .rodata
expected: .asciz "C++ vessel allocation failed"
.set expected_bytes, . - expected
.text
.globl __ny_host_fail
__ny_host_fail:
    leaq expected(%rip), %rsi
    movl $expected_bytes, %ecx
    cld
    repe cmpsb
    movl $73, %edi
    jne 1f
    movl $70, %edi
1:  movl $60, %eax
    syscall
.section .note.GNU-stack,"",@progbits
ASM
as --64 --fatal-warnings -o hook.o hook.S
ld -static -nostdlib --no-undefined @library/heap.ldflags start.o hook.o test-exhaust-cxx.o library/libvessel.a "$archive" -o exhaust
status=0
timeout 5 ./exhaust || status=$?
[[ $status == 70 ]] || { echo "Ordinary new failed with unexpected status $status" >&2; exit 1; }
echo 'C++ ordinary new exhaustion called the NIL failure hook.'

# The application's own allocator supplies a buffer outside the NIL region.
# Check deletion both before installation and with live Ny storage.
cat > provider.c <<'C'
#include <stdint.h>
#include <stdlib.h>
extern int64_t anomalous_vessel_text_equal(const char *, const char *);
extern void nyrt_heap_init(void *, uint64_t);
extern void nyrt_context_begin(int, const char *const *);
extern void nyrt_context_end(void);
extern void *nyrt_alloc(uint64_t);
extern uint64_t nyrt_heap_used(void);
void *malloc(size_t count) {
    alignas(16) static unsigned char buffer[16];
    return count <= sizeof buffer ? buffer : NULL;
}
int test_main(void) {
    if (!anomalous_vessel_text_equal("hello", "hello"))
        return 1;
    alignas(16) static unsigned char region[4096];
    nyrt_heap_init(region, sizeof region);
    nyrt_context_begin(0, NULL);
    unsigned char *ny = nyrt_alloc(16);
    if (!ny)
        return 2;
    ny[0] = 42;
    if (!anomalous_vessel_text_equal("hello", "hello") || ny[0] != 42 || nyrt_heap_used() != 16)
        return 3;
    nyrt_context_end();
    return 0;
}
C
"$kit" cc "${strict[@]}" provider.c -o provider.o
mkdir provider
"$root/code/kit/vessel-library.sh" provider provider.o compare.o 'compare C++.o'
ld -static -nostdlib --no-undefined @provider/heap.ldflags start.o provider.o compare.o 'compare C++.o' provider/libvessel.a "$archive" -o override
./override
echo 'C++ allocation honored the application-provided malloc.'

if [[ -n ${ANOMALOUS_GXX_INCLUDE:-}${ANOMALOUS_TEST_GXX:-} ]]; then
    cat > bit.cpp <<'CPP'
#include <atomic>
#include <bit>
#include <compare>
#include <concepts>
#include <cstdint>
#include <optional>
#include <tuple>
#include <type_traits>
#include <utility>
static_assert(std::integral<uint32_t> && std::is_unsigned_v<uint32_t>);
static_assert(std::byteswap(uint32_t{0x12345678}) == 0x78563412);
static_assert(std::atomic<uint32_t>::is_always_lock_free);
constinit std::atomic<uint32_t> word{0x11223344};
extern "C" int test_main() {
    const std::optional<uint32_t> number{word.exchange(0, std::memory_order_relaxed)};
    const auto swapped = number.transform([](auto n) { return std::byteswap(n); });
    const auto pair = std::tuple{*number, *swapped};
    return (std::get<0>(pair) <=> std::get<1>(pair)) < 0 && swapped == 0x44332211
        && word.load() == 0 ? 0 : 1;
}
CPP
    TMPDIR="$stage" "$kit" c++ --libstdc++ "${strict[@]}" -std=c++23 -MD -MP -MF bit.d bit.cpp -o bit.o
    # Both the prerequisite and its -MP rule must name the installed header.
    grep -Eq '/atomic( |$)' bit.d
    grep -Fq '/atomic:' bit.d
    if grep -Fq 'dimension-cxx.' bit.d; then exit 1; fi
    ld -static -nostdlib --no-undefined start.o bit.o -o bit
    ./bit
    if printf '#include <atomic>\nstd::atomic<long double> bad;\n' |
            "$kit" c++ --libstdc++ -std=c++23 -fsyntax-only - >log 2>&1; then
        echo 'GNU atomic unexpectedly accepted long double' >&2
        exit 1
    fi
    grep -Fq "incomplete type 'std::atomic<long double>'" log
    "$kit" c++ --libstdc++ "${strict[@]}" "$root/code/examples/samples.cpp" -o samples.o
    ld -static -nostdlib --no-undefined @library/heap.ldflags --defsym test_main=anomalous_main start.o samples.o library/libvessel.a "$archive" -o samples
    ./samples
    if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
        "$kit" vessel-link -o samples.elf samples.o
    fi
    if printf 'long double f(long double x) { return x + 1; }' |
            "$kit" c++ --libstdc++ -c - -o bad-long-double.o >log 2>&1; then
        echo 'GNU header selection unexpectedly enabled long double' >&2
        exit 1
    fi
    grep -Fq 'long double' log
    echo 'Freestanding GNU arrays, spans, integer algorithms, atomics, byteswap and optional checks passed.'
fi

if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
    "$kit" cc "${strict[@]}" "$root/code/examples/hello.c" -o hello.o
    "$kit" vessel-link --main-void -o hello.elf hello.o
    "$kit" vessel-link --main sample-1.0 -o arguments.elf arguments.o
    "$kit" cc "${strict[@]}" "$root/code/examples/readings.c" -o readings.o
    "$kit" vessel-link --main-void -o readings.elf readings.o
    for app in hello arguments readings; do
        nm -u "$app.elf" > imports
        [[ ! -s imports ]]
        nm -P "$app.elf" > symbols
        for symbol in main anomalous_main __ny_entry; do
            grep -E "^$symbol T " symbols >/dev/null
        done
    done
    cp arguments.elf original.elf
    if "$kit" vessel-link --main 'bad"name' -o arguments.elf arguments.o >log 2>&1; then exit 1; fi
    grep -Fq -- '--main NAME' log
    cmp original.elf arguments.elf
    "$kit" vessel-link -o storage.elf storage.o
    nm -u storage.elf > imports
    [[ ! -s imports ]]
    nm -P storage.elf > symbols
    for symbol in strndup realloc free __wrap_nyrt_heap_init __wrap_nyrt_context_end; do
        grep -E "^$symbol T " symbols >/dev/null
    done
    "$kit" vessel-link -o demo.elf vessel.o
    nm -u demo.elf > imports
    [[ ! -s imports ]]
    nm -P demo.elf > symbols
    for symbol in __ny_entry anomalous_main nyrt_abi_version anomalous_rite_console_write strlen; do
        grep -E "^$symbol T " symbols >/dev/null
    done
    # The example needs strlen. Unused library operations stay out of the image.
    if grep -Eq '^(strtol|anomalous_errno_location|strstr|malloc|calloc|memccpy|_Znam|__wrap_nyrt_heap_init|__wrap_nyrt_context_end) T ' symbols; then exit 1; fi
    readelf -lW demo.elf > segments
    grep -Fq 'Entry point 0x600000001000' segments
    [[ $(grep -c '^  LOAD ' segments) == 2 ]]
    grep -Eq '^  LOAD .*0x0000600000001000 .* R E ' segments
    grep -Eq '^  LOAD .*0x0000600000003000 .* RW ' segments
    cp demo.elf saved.elf
    for bad in missing tls unused; do
        if [[ $bad == missing ]]; then
            echo 'extern int missing(void); int anomalous_main(void) {return missing();}' > bad.c
        elif [[ $bad == unused ]]; then
            echo 'extern int missing(void); int unused(void) {return missing();} int anomalous_main(void) {return 0;}' > bad.c
        else
            echo '_Thread_local int x = 42; int anomalous_main(void) {return 0;}' > bad.c
        fi
        "$kit" cc -ffunction-sections -c bad.c -o bad.o
        if "$kit" vessel-link -o demo.elf bad.o >log 2>&1; then
            echo "Unexpectedly linked $bad" >&2
            exit 1
        fi
        grep -Eq 'undefined reference|unsupported sections' log
        cmp saved.elf demo.elf
    done
    echo 'Anomalous entry, static ELF layout, rejected imports and failed-link preservation passed.'
fi
