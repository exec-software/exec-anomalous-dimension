#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
mkdir -p build
work=$(mktemp -d "$PWD/build/test-portable-settings.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
./dimension build code/tests/portable_settings.ny "$work/test.nil" anomalous.settings >/dev/null
interpreter=("$sdk/nilinterpreter" --no-ai --strict-bounds)
vm() { "${interpreter[@]}" "$work/test.nil" -- "$@"; }
native() { "$work/test.native" "$@"; }

# Each call is a new process. Both routes must read the other writer's bytes.
exercise() {
    local directory=$work/$1 origin=$2 updater=$3
    mkdir "$directory"
    "$origin" create "$directory"
    cp "$directory/settings.bin" "$directory/initial"
    "$updater" initial "$directory"
    cmp "$directory/initial" "$directory/settings.bin"
    "$updater" update "$directory"
    cp "$directory/settings.bin" "$directory/updated"
    "$origin" updated "$directory"
    cmp "$directory/updated" "$directory/settings.bin"
}
exercise reference vm vm

# Use the existing VM writer to create a valid ADKS1 record with embedded NUL.
# Both portable readers must refuse it without destroying legacy data.
mkdir "$work/legacy"
./dimension build code/tests/persistence.ny "$work/legacy.nil" anomalous.settings >/dev/null
legacy() { "${interpreter[@]}" "$work/legacy.nil" -- "$1" "$work/legacy"; }
legacy create
cp "$work/legacy/settings.bin" "$work/untouched"
vm reject "$work/legacy"
cmp "$work/untouched" "$work/legacy/settings.bin"
legacy verify
echo 'Portable settings passed VM restart, typed values, stale write, close and legacy refusal'
case ${DIMENSION_SETTINGS_NATIVE:-0} in
    0) exit 0 ;;
    1) ;;
    *) echo 'DIMENSION_SETTINGS_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
"$sdk/nilassembler" -o "$work/test.o" "$work/test.nil"
"$sdk/nillinker" -o "$work/test.native" "$work/test.o"
exercise vm-native vm native
exercise native-vm native vm
for phase in initial updated; do
    cmp "$work/reference/$phase" "$work/vm-native/$phase"
    cmp "$work/reference/$phase" "$work/native-vm/$phase"
done
native reject "$work/legacy"
cmp "$work/untouched" "$work/legacy/settings.bin"
legacy verify
echo 'VM and native settings exchanged identical snapshots in both directions and preserved the legacy store'
