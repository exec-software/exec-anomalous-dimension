#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
tests=code/anomalous.network/tests
case ${DIMENSION_NETWORK_NATIVE:-0} in
    0|1) ;;
    *) echo 'DIMENSION_NETWORK_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
mkdir -p build
work=$(mktemp -d "$PWD/build/test-network.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
records=$tests
if [[ -n ${DIMENSION_NETWORK_IMAGE:-} ]]; then
    python3 -IB "$tests/capture.py" "$DIMENSION_NETWORK_IMAGE" "$work"
    records=$work
fi
mapfile -t lines < "$records/network.jsonl"
mapfile -t absent < "$records/no-device.jsonl"
[[ ${#lines[@]} == 8 && ${#absent[@]} == 1 ]]

./dimension stage "$work/include" anomalous.network >/dev/null
for unit in network admission application warrant; do
    cmp "code/anomalous.$unit/open.ny" "$work/include/anomalous/$unit.ny"
    cmp "code/anomalous.$unit/dimension.nildata" "$work/include/manifests/anomalous.$unit.nildata"
done
for language in ny matrix; do
    binary="$work/check-$language.nil"
    "$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" -o "$binary" "$tests/network.$language"
    args=(code/examples/network.nildata)
    if [[ $language == ny ]]; then
        args+=("${lines[@]}" "${absent[0]}")
        expected='Network checked three independent reads, caller, generation, expiry and replay'
    else
        args+=("${lines[@]:5:3}")
        expected='Matrix authorized one firewall reading and refused replay'
    fi
    "$sdk/nilinterpreter" --strict-bounds --no-ai --memory-mode=safe "$binary" -- "${args[@]}" > "$work/vm"
    grep -Fx "$expected" "$work/vm"
    if [[ ${DIMENSION_NETWORK_NATIVE:-0} == 1 ]]; then
        "$sdk/nilassembler" -o "$work/check.o" "$binary"
        "$sdk/nillinker" -o "$work/check" "$work/check.o"
        "$work/check" "${args[@]}" > "$work/native"
        diff -u "$work/vm" "$work/native"
        echo "Native $language network checks matched the interpreter"
    fi
done
