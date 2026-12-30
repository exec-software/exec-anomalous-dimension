#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-statistics.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/sample statistics.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
source=code/examples/statistics.cpp
strict=(-std=c++23 -Os -Wall -Wextra -Werror -pedantic-errors)
./dimension c++ --host "${strict[@]}" "$source" -o "$stage/reference"
app=$stage/statistics.elf
if [[ ${ANOMALOUS_TEST_GXX:-} == 1 ]]; then
    ./dimension c++ --make --libstdc++ --x87-sse2 --large "${strict[@]}" "$source" -o "$stage/gnu.elf"
fi
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension c++ --make --x87-sse2 --large "${strict[@]}" "$source" -o "$app"
if [[ -e $stage/gnu.elf ]]; then cmp "$stage/gnu.elf" "$app"; fi
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"

# Exercise decimal, hexadecimal and scientific input, late failures, and
# a population whose variance exceeds the range of a double.
printf '  2.0\t4 4 4\r\n.5e1 5 7 0x1.2p3' > "$stage/ordinary"
printf '1000000000001 1000000000002 1000000000003' > "$stage/offset"
printf '1 2\0.5 3' > "$stage/binary"
printf '4 5 6e-' > "$stage/partial"
printf '1e309' > "$stage/overflow"
printf '%s\n' '-1e308 1e308' > "$stage/extremes"
printf ' \r\n' > "$stage/empty"
printf 'nan' > "$stage/nan"
printf '%096d' 7 > "$stage/long"
printf '%095d' 7 > "$stage/limit"
printf '1.25 2.75' > "$stage/fractions"
printf '1e-999' > "$stage/tiny"
printf 'count=8 min=2 max=9 mean=5 sd=2\n' | cmp - <("$stage/reference" < "$stage/ordinary")
printf 'count=2 min=1.25 max=2.75 mean=2 sd=0.75\n' | cmp - <("$stage/reference" < "$stage/fractions")
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an x87/SSE2 console loader checkout}"
disk=$stage/statistics.img
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NILCC NIL_SDK
compare() {
    local name status first=0 result=0
    local -a args=()
    : > "$stage/expected"
    : > "$stage/codes"
    for name in "$@"; do
        status=0
        "$stage/reference" < "$stage/$name" >> "$stage/expected" || status=$?
        case $name in
            empty) [[ $status == 1 ]] ;;
            partial|binary|long) [[ $status == 2 ]] ;;
            nan|overflow|tiny) [[ $status == 3 ]] ;;
            *) [[ $status == 0 ]] ;;
        esac
        if (( first == 0 )); then first=$status; fi
        echo "$status" >> "$stage/codes"
        args+=(--input "$stage/$name" "$app")
    done
    ./dimension vessel-launch --transcript "$stage/log" --sha256 "$pin" "$disk" \
        "${args[@]}" > "$stage/actual" || result=$?
    [[ $result == "$first" ]]
    cmp "$stage/expected" "$stage/actual"
    python3 -B - "$stage/log" <<'PY' | cmp "$stage/codes" -
import json
import sys
with open(sys.argv[1]) as stream:
    for row in map(json.loads, stream):
        if row["event"] == "kernel.console_vessel.exited":
            print(row["code"])
PY
}
compare ordinary offset binary partial overflow extremes
compare empty nan long limit tiny fractions
echo 'All 12 statistics reports and exit codes matched Linux across two boots.'
