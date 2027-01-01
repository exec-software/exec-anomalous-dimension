#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# With no explicit selection, use a synthetic record on every machine.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
root=$PWD
kit=$root/dimension
files=$root/code/tests/hag
hag=$(cd "${HAG_ROOT:?set HAG_ROOT to an exec-hag checkout}" && pwd -P)
export ANOMALOUS_ROOT NIL_SDK
ANOMALOUS_ROOT=$(cd "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to the OS checkout}" && pwd -P)
NIL_SDK=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
if (( $# > 1 )) || [[ $# == 1 && $1 != --compact-headers ]]; then
    echo 'Usage: hag-snapshot.sh [--compact-headers]' >&2
    exit 2
fi
mode=()
if [[ -n ${HAG_RENDER_NODE:-} ]]; then mode+=(--node "$HAG_RENDER_NODE"); fi
if [[ -n ${HAG_SNAPSHOT:-} ]]; then
    record=$(realpath -e -- "$HAG_SNAPSHOT")
    mode+=(--snapshot "$record")
fi
mkdir -p build
stage=$(mktemp -d "$root/build/hag-snapshot.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cd "$stage"
revision=93c464c6c6256b142bb0cef3bae3f3eb03b63326
git -C "$hag" archive "$revision" -- legacy/tools/hag-info/main.c \
    legacy/hag/{api/api.h,utils/platform.h} | tar -xf - -C "$stage"
source=legacy/tools/hag-info/main.c
strict=(-std=c23 -Wall -Wextra -Werror -I legacy)

# Compare the exact formatting of the upstream utility with hosted libc.
"$kit" cc --host "${strict[@]}" -Dmain=hag_info_main -c "$source" -o hosted.o
"$kit" cc --host "${strict[@]}" "$files/snapshot.c" hosted.o -o reference
capture=(python3 -B "$files/capture.py")
"${capture[@]}" > fixture
cp fixture input
./reference > report
cat > expected <<'REPORT'
Hag Device Enumeration Tool v0.1.0
=====================================

Found 1 DRM device(s):

Device 0:
  Path:     /dev/dri/renderD137
  Vendor:   0x8086 (Intel)
  Device:   0x0123

Note: Full Hag device enumeration requires the Hag runtime.
This tool shows raw DRM devices only.
REPORT
cmp expected report

refuse() {
    local status=0
    ./reference > report || status=$?
    [[ $status == 2 && ! -s report ]] || { echo "Unexpected result for $1" >&2; exit 1; }
    if "${capture[@]}" --snapshot input > copy 2> error || [[ -s copy ]]; then
        echo "Capture accepted $1" >&2
        exit 1
    fi
}
rm input
refuse 'missing input'
head -c 5 fixture > input
refuse 'short record'
cat fixture fixture > input
refuse 'trailing record'
printf '\x7f\0\x86\x80\0\0' > input
refuse 'invalid minor'
printf '\x80\0\xff\xff\0\0' > input
refuse 'invalid vendor'

"${capture[@]}" "${mode[@]}" > input
./reference > hag-snapshot.txt
"$kit" cc "${strict[@]}" -c "$source" -o hag.o
"$kit" cc "${strict[@]}" -c "$files/snapshot.c" -o snapshot.o
"$kit" vessel-link "$@" -o hag-snapshot.elf hag.o snapshot.o
if (( $# )); then
    # Include inter-section padding in the compact RX budget.
    used=$(readelf -lW hag-snapshot.elf | awk '$1 == "LOAD" && $7 == "R" && $8 == "E" { print $6 }')
    [[ $used =~ ^0x[0-9a-fA-F]+$ ]]
    remaining=$((8192 - used))
    (( remaining > 0 ))
    echo "HAG Info has $remaining bytes free in the compact code extent."
fi
nm -u hag-snapshot.elf > imports
[[ ! -s imports ]]
nm -P hag-snapshot.elf > symbols
for symbol in main anomalous_main __ny_entry hagPlatformEnumerateDrmDevices fopen fread fgetc fclose; do
    grep -Eq "^$symbol T " symbols
done
cat hag-snapshot.txt
mv -fT hag-snapshot.elf "$root/build/hag-snapshot.elf"
mv -fT hag-snapshot.txt "$root/build/hag-snapshot.txt"
mv -fT input "$root/build/hag-snapshot.bin"
echo 'HAG snapshot linked. The six-byte input is delivered separately.'
