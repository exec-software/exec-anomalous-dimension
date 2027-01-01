#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
case ${DIMENSION_PERMISSIONS_NATIVE:-0} in
    0|1) ;;
    *) echo 'DIMENSION_PERMISSIONS_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
mkdir -p build
work=$(mktemp -d "$PWD/build/test-permissions.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

# Test the same staged source in both languages, then the public CLI build.
./dimension stage "$work/include" anomalous.permissions >/dev/null
cmp code/anomalous.permissions/open.ny "$work/include/anomalous/permissions.ny"
cmp code/anomalous.permissions/dimension.nildata "$work/include/manifests/anomalous.permissions.nildata"
cp code/anomalous.permissions/tests/permissions.{ny,matrix} "$work/"
for language in ny matrix; do
    "$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" \
        -o "$work/$language.nil" "$work/permissions.$language"
done
./dimension build code/examples/permissions.ny "$work/example.nil" anomalous.permissions >/dev/null

cd "$work"
for unit in ny matrix example; do
    case $unit in
        ny) expected='Permission hub checks passed' ;;
        matrix) expected='Matrix permission hub checks passed' ;;
        example) expected='Permission review ready.' ;;
    esac
    "$sdk/nilinterpreter" --no-ai --strict-bounds --memory-mode=safe "$work/$unit.nil" > "$work/$unit.vm"
    diff -u <(printf '%s\n' "$expected") "$work/$unit.vm"
    cat "$work/$unit.vm"
    if [[ $unit == ny ]]; then
        # Some hosted native text ABIs reject NUL before the hub sees it.
        # Exercise those explicit field checks in the strict interpreter.
        "$sdk/nilinterpreter" --no-ai --strict-bounds --memory-mode=safe "$work/ny.nil" -- nul > "$work/nul.vm"
        diff -u <(printf '%s\n' 'Permission NUL checks passed' "$expected") "$work/nul.vm"
    fi
    if [[ ${DIMENSION_PERMISSIONS_NATIVE:-0} == 1 ]]; then
        "$sdk/nilassembler" -o "$work/$unit.o" "$work/$unit.nil"
        "$sdk/nillinker" -o "$work/$unit" "$work/$unit.o"
        "$work/$unit" > "$work/$unit.native"
        diff -u "$work/$unit.vm" "$work/$unit.native"
        echo "Native $unit permission checks matched the interpreter"
    fi
done
