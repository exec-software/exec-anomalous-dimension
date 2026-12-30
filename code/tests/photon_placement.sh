#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
lambda=${LAMBDA_ROOT:-../exec-lambda}
declaration=${PHOTON_ROOT:-../exec-anomalous-reliquary-photon}/code/photon.nildata
[[ -f $declaration && $(wc -c <"$declaration") -le 65536 ]] || {
    echo "Set PHOTON_ROOT to a checkout with a Photon declaration of at most 64 KiB" >&2
    exit 1
}
[[ -f $lambda/src/host/manifest.ny ]] || { echo "Set LAMBDA_ROOT to a Lambda checkout" >&2; exit 1; }
mkdir -p build
work=$(mktemp -d "$PWD/build/test-photon-placement.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cp "$declaration" "$work/photon.nildata"
./dimension palette "$work/photon.nildata" > "$work/palette"
grep -q '^place\.org\.anomalous\.photon\.page  ' "$work/palette"
"$sdk/nilcompiler" -q --no-bundle -I "$sdk" -o "$work/test.nil" \
    code/tests/photon_placement.ny code/bridges/{placement,lambda}.ny \
    code/anomalous.{reactor,application,desk}/open.ny \
    "$lambda"/src/lattice/{document,operation}.ny "$lambda"/src/host/{manifest,catalogue}.ny
"$sdk/nilinterpreter" --strict-bounds --no-ai "$work/test.nil" -- "$work/photon.nildata" > "$work/vm"
grep -Fx 'Photon kept its shipped stack and placed a page on a personal Lambda field' "$work/vm"
case ${DIMENSION_REACTOR_NATIVE:-0} in
    0) exit 0 ;;
    1) ;;
    *) echo "DIMENSION_REACTOR_NATIVE must be 0 or 1" >&2; exit 2 ;;
esac
"$sdk/nilassembler" -o "$work/test.o" "$work/test.nil"
"$sdk/nillinker" -o "$work/test.native" "$work/test.o"
"$work/test.native" "$work/photon.nildata" > "$work/native"
diff -u "$work/vm" "$work/native"
echo 'Native Photon placement matched the interpreter'
