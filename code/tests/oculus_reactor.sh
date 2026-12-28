#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Exercise only the in-memory controllers from known commits.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
os=$(cd "${ANOMALOUS_ROOT:?Set ANOMALOUS_ROOT to a trusted Anomalous checkout}" && pwd -P)
lambda=$(cd "${LAMBDA_ROOT:?Set LAMBDA_ROOT to a trusted Lambda checkout}" && pwd -P)
os_rev=$(git -C "$os" rev-parse --verify --end-of-options "${OCULUS_REVISION:-519a09757180a081eaf3e5128e06514853d24b2f}^{commit}")
lambda_rev=$(git -C "$lambda" rev-parse --verify --end-of-options "${LAMBDA_REVISION:-0285106cc7a2b364993abe1dad6d42d69351a121}^{commit}")
echo "Testing Oculus at $os_rev with Lambda at $lambda_rev"
mkdir -p build
work=$(mktemp -d "$PWD/build/oculus-reactor.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
git -C "$os" archive "$os_rev" oculus | tar -xf - -C "$work"
mkdir "$work/lambda"
git -C "$lambda" archive "$lambda_rev" src packages/{monitor,signal}/application.nildata | tar -xf - -C "$work/lambda"
export HOME="$work/home" TMPDIR="$work/tmp" XDG_CACHE_HOME="$work/home/cache"
unset DISPLAY WAYLAND_DISPLAY
mkdir -p "$XDG_CACHE_HOME" "$TMPDIR"
for name in application desk reactor; do
    mkdir -p "$work/kit/code/anomalous.$name"
    cp "code/anomalous.$name/open.ny" "$work/kit/code/anomalous.$name/"
done
cp code/tests/oculus_reactor.ny "$work/oculus/"
cd "$work/oculus"
cat > proof.mk <<'MAKE'
include Makefile
.PHONY: proof
proof:
	"$(NIL_SDK)/nilcompiler" --quiet --no-bundle -I "$(NIL_SDK)/nilstd" -I src \
	    -o proof.nil $(desk_sources) $(addprefix $(DIMENSION_DIR)/code/anomalous.,application/open.ny reactor/open.ny) oculus_reactor.ny
MAKE
env -u MAKEFLAGS make --no-print-directory -s -f proof.mk proof NIL_SDK="$sdk" LAMBDA_DIR=../lambda DIMENSION_DIR=../kit
"$sdk/nilinterpreter" --no-ai --strict-bounds proof.nil > vm.out
grep -Fxq 'Oculus and Dimension Reactor checks passed' vm.out
cat vm.out
case ${DIMENSION_REACTOR_NATIVE:-0} in
    0) exit 0 ;;
    1) ;;
    *) echo 'DIMENSION_REACTOR_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
"$sdk/nilassembler" -o proof.o proof.nil
"$sdk/nillinker" -o proof.native proof.o
./proof.native > native.out
diff -u vm.out native.out
echo 'Native Oculus Reactor checks matched the interpreter'
