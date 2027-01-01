#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
case ${DIMENSION_TUTOR_NATIVE:-0} in
    0|1) ;;
    *) echo 'DIMENSION_TUTOR_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
mkdir -p build
work=$(mktemp -d "$PWD/build/test-tutor.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

./dimension stage "$work/include" anomalous.tutor >/dev/null
cmp code/anomalous.tutor/open.ny "$work/include/anomalous/tutor.ny"
cmp code/anomalous.tutor/dimension.nildata "$work/include/manifests/anomalous.tutor.nildata"
cp code/anomalous.tutor/tests/tutor.ny code/examples/tutor.matrix "$work/"
for language in ny matrix; do
    "$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" \
        -o "$work/$language.nil" "$work/tutor.$language"
done
./dimension build code/examples/tutor.ny "$work/menu.nil" anomalous.tutor >/dev/null

check_tutor() {
    local unit=$1
    shift
    case $unit in
        ny|matrix) "$@" ;;
        menu)
            printf 'close\nopen\nclose\n' | timeout 20 "$@"
            printf 'open\ncancel\n' | timeout 20 "$@"
            timeout 20 "$@" </dev/null
            ;;
    esac
}

printf '%s\n' 'Tutor checked guide order, current controls, person, cancellation and replay' > "$work/ny.expected"
printf '%s\n' 'Choose Open in the library.' 'The person completed the guide once.' > "$work/matrix.expected"
cat > "$work/menu.expected" <<'TEXT'
Use the menu (type cancel to stop)
Type open to show the menu.
That command is unavailable.
Type open to show the menu.
Type close to hide the menu.
Guide complete.
Use the menu (type cancel to stop)
Type open to show the menu.
Type close to hide the menu.
Guide cancelled.
Use the menu (type cancel to stop)
Type open to show the menu.
Guide cancelled.
TEXT

cd "$work"
for unit in ny matrix menu; do
    check_tutor "$unit" "$sdk/nilinterpreter" --no-ai --strict-bounds --memory-mode=safe "$work/$unit.nil" > "$work/$unit.vm"
    diff -u "$work/$unit.expected" "$work/$unit.vm"
    echo "Tutor $unit checks passed"
    if [[ ${DIMENSION_TUTOR_NATIVE:-0} == 1 ]]; then
        "$sdk/nilassembler" -o "$work/$unit.o" "$work/$unit.nil"
        "$sdk/nillinker" -o "$work/$unit" "$work/$unit.o"
        check_tutor "$unit" "$work/$unit" > "$work/$unit.native"
        diff -u "$work/$unit.vm" "$work/$unit.native"
        echo "Native $unit Tutor checks matched the interpreter"
    fi
done
