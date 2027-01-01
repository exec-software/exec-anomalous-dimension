#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
mkdir -p build
work=$(mktemp -d "$PWD/build/test-properties.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

# An external consumer can request the composite alone. Its binding also
# needs the transitive application and warrant contracts.
./dimension stage "$work/includes" anomalous.properties >/dev/null
for unit in properties admission application settings warrant; do
    cmp "code/anomalous.$unit/open.ny" "$work/includes/anomalous/$unit.ny"
    cmp "code/anomalous.$unit/dimension.nildata" "$work/includes/manifests/anomalous.$unit.nildata"
done
for client in properties card_settings; do
    cp "code/tests/$client.ny" "$work/client.ny"
    "$sdk/nilcompiler" -q --no-bundle -I "$work/includes" -I "$sdk" -o "$work/client.nil" "$work/client.ny"
    "$sdk/nilinterpreter" --no-ai --strict-bounds "$work/client.nil" > "$work/vm"
    case $client in
        properties) grep -Fx 'Hosted property checks passed' "$work/vm" ;;
        card_settings) grep -Fx 'Card settings checks passed' "$work/vm" ;;
    esac

    if [[ ${DIMENSION_PROPERTIES_NATIVE:-0} == 1 ]]; then
        "$sdk/nilassembler" -o "$work/client.o" "$work/client.nil"
        "$sdk/nillinker" -o "$work/client" "$work/client.o"
        "$work/client" > "$work/native"
        diff -u "$work/vm" "$work/native"
        echo 'Native property checks matched the interpreter'
    fi
done

# Request overlapping dependencies explicitly, as in a larger host.
./dimension build code/examples/property_host.ny "$work/host.nil" \
    anomalous.settings anomalous.properties anomalous.admission >/dev/null
python3 -B code/tests/property_host.py "$sdk/nilinterpreter" "$work/host.nil"

if [[ ${DIMENSION_PROPERTIES_NATIVE:-0} == 1 ]]; then
    "$sdk/nilassembler" -o "$work/host.o" "$work/host.nil"
    "$sdk/nillinker" -o "$work/host" "$work/host.o"
    python3 -B code/tests/property_host.py --native "$work/host"
    echo 'Native property host passed the two-process restart and access checks'
fi
