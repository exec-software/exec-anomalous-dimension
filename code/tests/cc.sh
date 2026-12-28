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

"$kit" cc -c -Wall -Wextra -Werror -pedantic-errors "$root/code/examples/compare.c" -o compare.o
"$kit" c++ -c -Wall -Wextra -Werror -pedantic-errors "$root/code/examples/compare.cpp" -o 'compare C++.o'
"$kit" c++ -c -Wall -Wextra -Werror -pedantic-errors "$root/code/examples/vessel.cpp" -o vessel.o
"$kit" cc -c -Wall -Wextra -Werror -pedantic-errors "$root/code/kit/freestanding/string.c" -o string.o
"$kit" cc -E -dM /dev/null > macros
grep -Fxq '#define __ANOMALOUS__ 1' macros
grep -Fxq '#define __STDC_HOSTED__ 0' macros

# Execute the actual cross-compiled functions without replacing the Linux
# C library. A static Linux test entry exits with the function's result.
cat > test.c <<'C'
#include <stdint.h>
#include <string.h>
extern int64_t anomalous_vessel_text_equal(const char *, const char *);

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
    return run_checks();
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
ld -static -nostdlib --no-undefined start.o test.o compare.o 'compare C++.o' string.o "$archive" -o run
./run
echo 'C23/C++23 object execution, C callbacks and freestanding memory checks passed.'

if [[ -n ${ANOMALOUS_GXX_INCLUDE:-} ]]; then
    cat > bit.cpp <<'CPP'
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
extern "C" int test_main() {
    volatile uint32_t word = 0x11223344;
    const std::optional<uint32_t> number{uint32_t{word}};
    const auto swapped = number.transform([](auto n) { return std::byteswap(n); });
    const auto pair = std::tuple{*number, *swapped};
    return (std::get<0>(pair) <=> std::get<1>(pair)) < 0 && swapped == 0x44332211 ? 0 : 1;
}
CPP
    "$kit" c++ -c bit.cpp -o bit.o
    ld -static -nostdlib --no-undefined start.o bit.o -o bit
    ./bit
    echo 'Freestanding std::byteswap, optional::transform, tuple and comparison checks passed.'
fi

if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
    "$kit" vessel-link -o demo.elf vessel.o
    nm -u demo.elf > imports
    [[ ! -s imports ]]
    nm -P demo.elf > symbols
    for symbol in __ny_entry anomalous_main nyrt_abi_version anomalous_rite_console_write strlen; do
        grep -E "^$symbol T " symbols >/dev/null
    done
    readelf -lW demo.elf > segments
    grep -Fq 'Entry point 0x600000001000' segments
    [[ $(grep -c '^  LOAD ' segments) == 2 ]]
    grep -Eq '^  LOAD .*0x0000600000001000 .* R E ' segments
    grep -Eq '^  LOAD .*0x0000600000003000 .* RW ' segments
    cp demo.elf saved.elf
    for bad in missing data; do
        if [[ $bad == missing ]]; then
            echo 'extern int missing(void); int anomalous_main(void) {return missing();}' > bad.c
        else
            echo 'volatile int x = 42; int anomalous_main(void) {return x;}' > bad.c
        fi
        "$kit" cc -c bad.c -o bad.o
        if "$kit" vessel-link -o demo.elf bad.o >log 2>&1; then
            echo "Unexpectedly linked $bad" >&2
            exit 1
        fi
        grep -Eq 'undefined reference|unsupported sections' log
        cmp saved.elf demo.elf
    done
    echo 'Anomalous entry, static ELF layout, rejected imports and failed-link preservation passed.'
fi
