#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
mkdir -p build
work=$(mktemp -d "$PWD/build/test-admission.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

for language in ny matrix; do
    binary="$work/check-$language.nil"
    ./dimension build "code/tests/admission.$language" "$binary" anomalous.admission >/dev/null
    "$sdk/nilinterpreter" --no-ai --strict-bounds "$binary" > "$work/vm"
    if [[ $language == ny ]]; then
        grep -Fx 'Hosted approval, identity, target, expiry, revocation and replay checks passed' "$work/vm"
    else
        grep -Fx 'Matrix approved Studio export once and refused replay' "$work/vm"
    fi
    if [[ ${DIMENSION_ADMISSION_NATIVE:-0} == 1 ]]; then
        "$sdk/nilassembler" -o "$work/check.o" "$binary"
        "$sdk/nillinker" -o "$work/check" "$work/check.o"
        "$work/check" > "$work/native"
        diff -u "$work/vm" "$work/native"
        echo "Native $language admission matched the interpreter"
    fi
done
