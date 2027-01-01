#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
lambda=${LAMBDA_ROOT:-../exec-lambda}
if [[ ! -f $lambda/src/host/manifest.ny ]]; then
    echo "Set LAMBDA_ROOT to the exec-lambda checkout" >&2
    exit 1
fi
mkdir -p build
work=$(mktemp -d "$PWD/build/test-lambda.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

"$sdk/nilcompiler" -q --no-bundle -I "$sdk" -o "$work/test.nil" \
    code/tests/lambda.ny code/bridges/{lambda,placement}.ny code/anomalous.{application,desk,reactor}/open.ny \
    "$lambda/src/lattice/document.ny" "$lambda/src/lattice/operation.ny" \
    "$lambda/src/host/manifest.ny" "$lambda/src/host/catalogue.ny"
inputs=()
: > "$work/expected"
if [[ ${DIMENSION_CONSUMERS:-0} == 1 ]]; then
    inputs=("$lambda/packages/monitor/application.nildata"
            "${ANTIMATTER_ROOT:-../exec-antimatter-next}/lambda/dimension/antimatter.nildata")
    for file in "${inputs[@]}"; do
        [[ -f $file && $(wc -c <"$file") -le 65536 ]] || { echo "Missing or oversized declaration: $file" >&2; exit 1; }
    done
    echo "Lambda verified Monitor and Antimatter Next packages, permissions and layouts" > "$work/expected"
fi
"$sdk/nilinterpreter" --strict-bounds --no-ai "$work/test.nil" -- "${inputs[@]}" > "$work/vm"
printf '%s\n' "Lambda verified Studio's manifest, Reactor search and both shipped layouts" >> "$work/expected"
diff -u "$work/expected" "$work/vm"
cat "$work/vm"

# The pinned kit SDK supports the interpreter. Native lowering of the
# application's array<Value> helper needs a newer SDK with record arrays.
case ${DIMENSION_LAMBDA_NATIVE:-0} in
    0) exit 0 ;;
    1) ;;
    *) echo "DIMENSION_LAMBDA_NATIVE must be 0 or 1" >&2; exit 2 ;;
esac
"$sdk/nilassembler" -o "$work/test.o" "$work/test.nil"
"$sdk/nillinker" -o "$work/test.native" "$work/test.o"
"$work/test.native" "${inputs[@]}" > "$work/native"
diff -u "$work/vm" "$work/native"
echo 'Native Lambda matched the interpreter'
