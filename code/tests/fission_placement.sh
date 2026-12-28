#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
lambda=${LAMBDA_ROOT:-../exec-lambda}
declaration=${FISSION_ROOT:-../exec-anomalous-reliquary-fission}/code/fission.nildata
[[ -f $declaration && $(wc -c <"$declaration") -le 65536 ]] || {
    echo "Set FISSION_ROOT to a checkout with a Fission declaration of at most 64 KiB" >&2
    exit 1
}
[[ -f $lambda/src/host/manifest.ny ]] || { echo "Set LAMBDA_ROOT to a Lambda checkout" >&2; exit 1; }
mkdir -p build
work=$(mktemp -d "$PWD/build/test-fission-placement.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
"$sdk/nilcompiler" -q --no-bundle -I "$sdk" -o "$work/test.nil" \
    code/tests/fission_placement.ny code/bridges/{placement,lambda}.ny \
    code/anomalous.{reactor,application,desk}/open.ny \
    "$lambda"/src/lattice/{document,operation}.ny "$lambda"/src/host/{manifest,catalogue}.ny
"$sdk/nilinterpreter" --strict-bounds --no-ai "$work/test.nil" -- "$declaration" > "$work/vm"
grep -Fx 'Reactor placed Fission cards atomically in Studio and rejected stale or partial placements' "$work/vm"
case ${DIMENSION_REACTOR_NATIVE:-0} in
    0) exit 0 ;;
    1) ;;
    *) echo "DIMENSION_REACTOR_NATIVE must be 0 or 1" >&2; exit 2 ;;
esac
"$sdk/nilassembler" -o "$work/test.o" "$work/test.nil"
"$sdk/nillinker" -o "$work/test.native" "$work/test.o"
"$work/test.native" "$declaration" > "$work/native"
diff -u "$work/vm" "$work/native"
echo 'Native Fission placement matched the interpreter'
