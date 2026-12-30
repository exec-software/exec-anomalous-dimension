#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
declaration=code/tests/covenant.nildata
if [[ -n ${COVENANT_ROOT:-} ]]; then declaration="$COVENANT_ROOT/code/covenant.nildata"; fi
[[ -f $declaration && ! -L $declaration && $(wc -c <"$declaration") -le 65536 ]] || {
    echo "Expected a regular Covenant declaration of at most 64 KiB" >&2
    exit 1
}
case ${DIMENSION_COVENANT_NATIVE:-0} in
    0|1) ;;
    *) echo 'DIMENSION_COVENANT_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
mkdir -p build
work=$(mktemp -d "$PWD/build/test-covenant.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cp -- "$declaration" "$work/provider.nildata"

# The consumers see the staged API and a fixed declaration, never provider code.
./dimension stage "$work/include" anomalous.covenant >/dev/null
for unit in covenant admission application warrant; do
    cmp "code/anomalous.$unit/open.ny" "$work/include/anomalous/$unit.ny"
    cmp "code/anomalous.$unit/dimension.nildata" "$work/include/manifests/anomalous.$unit.nildata"
done
for language in ny matrix; do
    binary="$work/check-$language.nil"
    "$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" -o "$binary" "code/tests/covenant.$language"
    "$sdk/nilinterpreter" --strict-bounds --no-ai --memory-mode=safe "$binary" -- "$work/provider.nildata" > "$work/vm"
    if [[ $language == ny ]]; then
        grep -Fx 'Covenant checked read, update, rollback, plan, caller, generation, attendance and replay' "$work/vm"
    else
        grep -Fx 'Matrix authorized a Covenant rollback once and refused replay' "$work/vm"
    fi
    if [[ ${DIMENSION_COVENANT_NATIVE:-0} == 1 ]]; then
        "$sdk/nilassembler" -o "$work/check.o" "$binary"
        "$sdk/nillinker" -o "$work/check" "$work/check.o"
        "$work/check" "$work/provider.nildata" > "$work/native"
        diff -u "$work/vm" "$work/native"
        echo "Native $language Covenant checks matched the interpreter"
    fi
done
