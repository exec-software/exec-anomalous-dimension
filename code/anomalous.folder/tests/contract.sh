#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
mkdir -p build
work=$(mktemp -d "$PWD/build/test-folder.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
case ${DIMENSION_FOLDER_NATIVE:-0} in
    0|1) ;;
    *) echo "DIMENSION_FOLDER_NATIVE must be 0 or 1" >&2; exit 2 ;;
esac
./dimension stage "$work/include" anomalous.folder >/dev/null
cmp code/anomalous.folder/open.ny "$work/include/anomalous/folder.ny"
cmp code/anomalous.folder/dimension.nildata "$work/include/manifests/anomalous.folder.nildata"
for name in request_folder finish_folder cancel_folder; do
    [[ $(./dimension reach anomalous.folder "$name") == proven ]]
done
for unit in ny matrix; do
    cp "code/anomalous.folder/tests/folder.$unit" "$work/client.$unit"
    "$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" -o "$work/client.nil" "$work/client.$unit"
    "$sdk/nilinterpreter" --no-ai --strict-bounds --memory-mode=safe "$work/client.nil" -- nul > "$work/vm"
    if [[ $unit == ny ]]; then
        grep -Fx 'Folder result checks passed' "$work/vm"
    else
        grep -Fx 'Matrix folder result checks passed' "$work/vm"
    fi
    if [[ ${DIMENSION_FOLDER_NATIVE:-0} == 1 ]]; then
        "$sdk/nilassembler" -o "$work/client.o" "$work/client.nil"
        "$sdk/nillinker" -o "$work/client" "$work/client.o"
        "$work/client" > "$work/native"
        diff -u "$work/vm" "$work/native"
        echo "Native $unit folder checks matched the interpreter"
    fi
done
