#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an assembled OS with the console vessel profile}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc-console.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
export TMPDIR="$stage"

digest() {
    sha256sum < "$1" | cut -d' ' -f1
}

# Compare files so that trailing newlines, missing final newlines and the
# difference between no output and a blank line all remain observable.
check_run() {
    local label=$1 program=$2 pin=$3 expected=$4 output=$5 status=0
    ./dimension vessel-run --sha256 "$pin" "$program" > "$stage/stdout" 2> "$stage/stderr" || status=$?
    if [[ $status != "$expected" ]] || ! cmp "$output" "$stage/stdout"; then
        cat "$stage/stderr" >&2
        echo "$label failed. Expected status $expected, got $status." >&2
        exit 1
    fi
    if [[ $expected == 125 && ! -s $stage/stderr ]]; then
        echo "$label failed without a diagnostic." >&2
        exit 1
    fi
    if [[ -n ${6:-} ]] && ! grep -Fq -- "$6" "$stage/stderr"; then
        cat "$stage/stderr" >&2
        echo "$label did not report $6." >&2
        exit 1
    fi
    echo "$label passed."
}

strict=(-c -Wall -Wextra -Werror -pedantic-errors)
./dimension cc "${strict[@]}" code/examples/hello.c -o "$stage/hello.o"
./dimension vessel-link --main-void -o "$stage/hello.elf" "$stage/hello.o"
hello=$(digest "$stage/hello.elf")
printf 'Hello from Anomalous Dimension!\n' > "$stage/hello.txt"
: > "$stage/empty"
check_run 'Truncated digest' "$stage/hello.elf" "${hello:0:63}" 125 "$stage/empty"
check_run 'Non-hexadecimal digest' "$stage/hello.elf" "${hello:0:63}g" 125 "$stage/empty"
check_run 'C main(void)' "$stage/hello.elf" "$hello" 0 "$stage/hello.txt"

# Replay that same program from an approved disk, without the OS checkout.
disk="$ANOMALOUS_ROOT/build/console-vessel-test.img"
env -u ANOMALOUS_ROOT -u NIL_SDK ./dimension vessel-replay --sha256 "$(digest "$disk")" "$disk" > "$stage/replay"
cmp "$stage/hello.txt" "$stage/replay"
echo 'Offline console replay passed.'

./dimension cc "${strict[@]}" code/examples/storage.c -o "$stage/storage.o"
./dimension vessel-link -o "$stage/storage.elf" "$stage/storage.o"
storage=$(digest "$stage/storage.elf")
check_run 'Mismatched digest' "$stage/hello.elf" "$storage" 125 "$stage/empty" 'SHA-256 mismatch'
check_run 'Storage reuse without output' "$stage/storage.elf" "$storage" 0 "$stage/empty"

./dimension c++ "${strict[@]}" code/examples/vessel.cpp -o "$stage/vessel.o"
./dimension vessel-link -o "$stage/vessel.elf" "$stage/vessel.o"
printf 'Hello from C++' > "$stage/vessel.txt"
check_run 'C++ console' "$stage/vessel.elf" "$(digest "$stage/vessel.elf")" 0 "$stage/vessel.txt"

./dimension cc "${strict[@]}" code/tests/console/limits.c -o "$stage/limits.o"
for name in limits overflow; do
    ./dimension vessel-link --main "$name" -o "$stage/$name.elf" "$stage/limits.o"
done
{
    printf '%02d\t"\\\xce\xbb\n' {0..13}
    printf '%0510d\n' 7
} > "$stage/limits.txt"
check_run '15 writes with UTF-8, 511-byte record and exit -37' \
    "$stage/limits.elf" "$(digest "$stage/limits.elf")" 219 "$stage/limits.txt"
check_run '16th write refused without partial output' \
    "$stage/overflow.elf" "$(digest "$stage/overflow.elf")" 125 "$stage/empty" 'console_vessel_write_limit'

if [[ ${ANOMALOUS_TEST_GXX:-0} == 1 ]]; then
    ./dimension c++ --libstdc++ "${strict[@]}" code/examples/samples.cpp -o "$stage/samples.o"
    ./dimension vessel-link -o "$stage/samples.elf" "$stage/samples.o"
    check_run 'GNU C++ algorithms' "$stage/samples.elf" "$(digest "$stage/samples.elf")" 0 "$stage/empty"
fi

if [[ -n ${HAG_ROOT:-} ]]; then
    ./code/tests/hag.sh
    check_run 'HAG Info' build/hag-info.elf "$(digest build/hag-info.elf)" 0 build/hag-info.txt
fi
