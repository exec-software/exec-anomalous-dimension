#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-setjmp.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/nonlocal jumps.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/setjmp
strict=(-Wall -Wextra -Werror -pedantic-errors)
as --64 --fatal-warnings --defsym hosted=1 -o "$stage/host-regs.o" "$src/registers.S"
as --64 --fatal-warnings -o "$stage/regs.o" "$src/registers.S"
as --64 --fatal-warnings -o "$stage/jumps.o" code/kit/freestanding/setjmp.S

apps=()
args=()
for opt in O0 O2 Os; do
    flags=("-$opt" "${strict[@]}")
    ./dimension cc --host "${flags[@]}" -std=c23 -c "$src/main.c" -o "$stage/host-c.o"
    ./dimension c++ --host "${flags[@]}" -std=c++23 -c "$src/nested.cpp" -o "$stage/host-cxx.o"
    ./dimension c++ --host "$stage"/host-*.o -o "$stage/reference"
    "$stage/reference" > "$stage/expected"

    ./dimension cc "${flags[@]}" -std=c23 -c "$src/main.c" -o "$stage/main.o"
    env -u ANOMALOUS_GXX_INCLUDE -u ANOMALOUS_GXX_CONFIG ./dimension c++ "${flags[@]}" \
        -std=c++23 -c "$src/nested.cpp" -o "$stage/nested.o"
    if [[ -n ${ANOMALOUS_GXX_INCLUDE:-} || ${ANOMALOUS_TEST_GXX:-} == 1 ]]; then
        ./dimension c++ --libstdc++ "${flags[@]}" -std=c++23 -c "$src/nested.cpp" -o "$stage/gnu.o"
        cmp "$stage/nested.o" "$stage/gnu.o"
    fi
    # Run the freestanding code on Linux as well, even without a loader.
    # Keep the target longjmp private so it cannot interpose on libc.
    objects=("$stage"/{main,nested,regs}.o)
    ld -r "${objects[@]}" "$stage/jumps.o" -o "$stage/check.o"
    objcopy --localize-symbol=longjmp "$stage/check.o"
    ./dimension cc --host -no-pie "$stage/check.o" -o "$stage/check"
    "$stage/check" > "$stage/actual"
    cmp "$stage/expected" "$stage/actual"

    app=$stage/$opt.elf
    ./dimension vessel-link --main-void --large -o "$app" "${objects[@]}"
    apps+=("$app")
    args+=(--sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
    cat "$stage/expected" >> "$stage/session"
done
echo 'Nested jumps, signed results, stack and six saved registers matched Linux at -O0, -O2 and -Os.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
disk=$stage/jumps.img
pin=$(./dimension vessel-loader -o "$disk" "${args[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
./dimension vessel-launch --sha256 "$pin" "$disk" "${apps[@]}" "${apps[@]}" > "$stage/actual"
cat "$stage/session" "$stage/session" | cmp - "$stage/actual"
echo 'All six console launches matched Linux.'
