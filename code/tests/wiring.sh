#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
mkdir -p build
work=$(mktemp -d "$PWD/build/test-wiring.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

inputs=()
if [[ ${DIMENSION_CONSUMERS:-0} == 1 ]]; then
    lambda=${LAMBDA_ROOT:-../exec-lambda}
    inputs=("$lambda/packages/monitor/application.nildata" "$lambda/packages/signal/application.nildata")
    for file in "${inputs[@]}"; do
        [[ -f $file && $(wc -c <"$file") -le 8192 ]] || { echo "Missing or oversized declaration: $file" >&2; exit 1; }
    done
    ./dimension build code/examples/monitor_wire.ny "$work/test.nil" anomalous.desk anomalous.wiring anomalous.admission
    echo 'Monitor and Signal wire checks passed' > "$work/expected"
else
    ./dimension stage "$work/include" anomalous.wiring >/dev/null
    for unit in wiring desk admission application warrant; do
        cmp "code/anomalous.$unit/open.ny" "$work/include/anomalous/$unit.ny"
        cmp "code/anomalous.$unit/dimension.nildata" "$work/include/manifests/anomalous.$unit.nildata"
    done
    cp code/tests/wiring.ny "$work/client.ny"
    "$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" -o "$work/test.nil" "$work/client.ny"
    echo 'Hosted wire checks passed' > "$work/expected"
fi
"$sdk/nilinterpreter" --no-ai --strict-bounds "$work/test.nil" -- "${inputs[@]}" > "$work/vm"
diff -u "$work/expected" "$work/vm"
cat "$work/vm"
case ${DIMENSION_WIRING_NATIVE:-0} in
    0) exit 0 ;;
    1) ;;
    *) echo 'DIMENSION_WIRING_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
"$sdk/nilassembler" -o "$work/test.o" "$work/test.nil"
"$sdk/nillinker" -o "$work/test.native" "$work/test.o"
"$work/test.native" "${inputs[@]}" > "$work/native"
diff -u "$work/vm" "$work/native"
echo 'Native wire checks matched the interpreter'
