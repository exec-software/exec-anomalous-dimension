#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
umask 077
cd "$(dirname "$0")/../../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
tests=code/anomalous.hardware/tests
case ${DIMENSION_HARDWARE_NATIVE:-0} in
    0|1) ;;
    *) echo 'DIMENSION_HARDWARE_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
mkdir -p build
work=$(mktemp -d "$PWD/build/test-hardware.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
mapfile -t records < "$tests/hardware.jsonl"
[[ ${#records[@]} == 16 ]]
source=code/examples/hardware.nildata
./dimension reactor "$source" Radeon > "$work/verbs"
grep -Fq 'headless  org.anomalous.hardware.observation' "$work/verbs"
for verb in display aperture pcie ports dma clock; do grep -Fq "verb  $verb  " "$work/verbs"; done
./dimension stage "$work/include" anomalous.hardware >/dev/null
for unit in hardware admission application warrant; do
    cmp "code/anomalous.$unit/open.ny" "$work/include/anomalous/$unit.ny"
    cmp "code/anomalous.$unit/dimension.nildata" "$work/include/manifests/anomalous.$unit.nildata"
done
for language in ny matrix; do
    binary="$work/check-$language.nil"
    "$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" -o "$binary" "$tests/hardware.$language"
    if [[ $language == ny ]]; then
        args=("$source" "${records[@]}")
        expected='Ny checked boot geometry, Radeon aperture, PCIe, clock, AHCI links, DMA outcomes and one-use disclosure'
    else
        args=("$source" "${records[6]}")
        expected='Matrix read one observed Radeon aperture and refused replay'
    fi
    "$sdk/nilinterpreter" --strict-bounds --no-ai --memory-mode=safe "$binary" -- "${args[@]}" > "$work/vm"
    grep -Fx "$expected" "$work/vm"
    if [[ ${DIMENSION_HARDWARE_NATIVE:-0} == 1 ]]; then
        "$sdk/nilassembler" -o "$work/check.o" "$binary"
        "$sdk/nillinker" -o "$work/check" "$work/check.o"
        "$work/check" "${args[@]}" > "$work/native"
        diff -u "$work/vm" "$work/native"
        echo "Native $language hardware checks matched the interpreter"
    fi
done

# The installed-host example adds inventory explicitly. Standalone readers
# above have no inventory or disk dependency.
./dimension build "$tests/installed.ny" "$work/installed.nil" anomalous.hardware anomalous.inventory >/dev/null
mkdir "$work/state"
"$sdk/nilinterpreter" --strict-bounds --no-ai --memory-mode=safe "$work/installed.nil" -- \
    "$work/state" "$source" "${records[0]}" > "$work/installed.out"
grep -Fx "Inventory replacement required fresh hardware approval" "$work/installed.out"
if [[ ${DIMENSION_HARDWARE_NATIVE:-0} == 1 ]]; then
    "$sdk/nilassembler" -o "$work/installed.o" "$work/installed.nil"
    "$sdk/nillinker" -o "$work/installed" "$work/installed.o"
    mkdir "$work/second"
    "$work/installed" "$work/second" "$source" "${records[0]}" > "$work/second.out"
    diff -u "$work/installed.out" "$work/second.out"
    cmp "$work/state/inventory.bin" "$work/second/inventory.bin"
    echo "Native hardware inventory matched the interpreter"
fi
