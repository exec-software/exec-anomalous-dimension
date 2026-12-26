#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Use two committed source snapshots. Never run the desktop or open a profile.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
os=$(cd "${ANOMALOUS_ROOT:?Set ANOMALOUS_ROOT to a trusted Anomalous checkout}" && pwd -P)
lambda=$(cd "${LAMBDA_ROOT:?Set LAMBDA_ROOT to a trusted Lambda checkout}" && pwd -P)
os_rev=$(git -C "$os" rev-parse --verify --end-of-options "${OCULUS_REVISION:-HEAD}^{commit}")
lambda_rev=$(git -C "$lambda" rev-parse --verify --end-of-options "${LAMBDA_REVISION:-HEAD}^{commit}")
echo "Testing Oculus at $os_rev with Lambda at $lambda_rev"
mkdir -p build
work=$(mktemp -d "$PWD/build/oculus-wire.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
git -C "$os" archive "$os_rev" oculus | tar -xf - -C "$work"
mkdir "$work/lambda"
git -C "$lambda" archive "$lambda_rev" src packages/{monitor,signal}/application.nildata | tar -xf - -C "$work/lambda"
export HOME="$work/home" TMPDIR="$work/tmp" XDG_CACHE_HOME="$work/home/cache"
unset DISPLAY WAYLAND_DISPLAY
mkdir -p "$XDG_CACHE_HOME" "$TMPDIR"
for name in admission application desk warrant wiring; do
    mkdir -p "$work/kit/code/anomalous.$name"
    cp "code/anomalous.$name/open.ny" "$work/kit/code/anomalous.$name/"
done
cp code/tests/oculus_wire.ny "$work/oculus/"
cd "$work/oculus"
cat > proof.mk <<'MAKE'
include Makefile
.PHONY: proof
proof:
	"$(NIL_SDK)/nilcompiler" --quiet --no-bundle -I "$(NIL_SDK)/nilstd" -I src \
	    -o proof.nil $(desk_sources) $(addprefix $(DIMENSION_DIR)/code/anomalous.,admission/open.ny application/open.ny warrant/open.ny wiring/open.ny) oculus_wire.ny
MAKE
make --no-print-directory -s -f proof.mk proof NIL_SDK="$sdk" LAMBDA_DIR=../lambda DIMENSION_DIR=../kit
"$sdk/nilinterpreter" --no-ai --strict-bounds proof.nil > vm.out
grep -Fxq 'Oculus and Dimension live wire checks passed' vm.out
cat vm.out
if [[ ${DIMENSION_WIRING_NATIVE:-0} == 1 ]]; then
    "$sdk/nilassembler" -o proof.o proof.nil
    "$sdk/nillinker" -o proof.native proof.o
    ./proof.native > native.out
    diff -u vm.out native.out
    echo 'Native Oculus wire checks matched the interpreter'
fi
