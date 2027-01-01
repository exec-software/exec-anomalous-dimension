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
os_pin=519a09757180a081eaf3e5128e06514853d24b2f
lambda_pin=0285106cc7a2b364993abe1dad6d42d69351a121
if [[ -n ${OCULUS_ROOT:-} ]]; then
    os_pin=HEAD
    lambda_pin=HEAD
fi
os_rev=$(git -C "$os" rev-parse --verify --end-of-options "${OCULUS_REVISION:-$os_pin}^{commit}")
lambda_rev=$(git -C "$lambda" rev-parse --verify --end-of-options "${LAMBDA_REVISION:-$lambda_pin}^{commit}")
echo "Testing Oculus at $os_rev with Lambda at $lambda_rev"
mkdir -p build
work=$(mktemp -d "$PWD/build/oculus-reactor.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
if [[ -n ${OCULUS_ROOT:-} ]]; then
    # The split project keeps the desk source selection in Djinn. Export
    # exactly the Oculus and Cleanup revisions recorded by the OS checkout.
    oculus_rev=$(git -C "$os" rev-parse --verify "$os_rev:oculus")
    cleanup_rev=$(git -C "$os" rev-parse --verify "$os_rev:vessels/cleanup")
    echo "Using Oculus $oculus_rev and Cleanup $cleanup_rev"
    mkdir -p "$work/oculus" "$work/vessels/cleanup"
    git -C "$OCULUS_ROOT" archive "$oculus_rev" src scripts | tar -xf - -C "$work/oculus"
    git -C "$os/vessels/cleanup" archive "$cleanup_rev" code/vessels | tar -xf - -C "$work/vessels/cleanup"
    git -C "$os" show "$os_rev:.execute/djinn/code/scripts/anomalous_components.py" > "$work/anomalous_components.py"
else
    git -C "$os" archive "$os_rev" oculus | tar -xf - -C "$work"
fi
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
if [[ -n ${OCULUS_ROOT:-} ]]; then
    LAMBDA_DIR=../lambda DIMENSION_DIR=../kit CLEANUP_DIR=../vessels/cleanup python3 -IB - "$sdk" <<'PYTHON'
from pathlib import Path
import subprocess
import sys
sys.path.insert(0, "..")
from anomalous_components import _host_sources
sdk = Path(sys.argv[1])
sources = _host_sources(Path.cwd(), "desks-smoke")
if sources.pop().name != "desks_smoke.ny":
    raise SystemExit("Unexpected Djinn desk test entry point")
subprocess.run([sdk / "nilcompiler", "--quiet", "--no-bundle", "-I", sdk / "nilstd", "-I", "src",
                "-o", "proof.nil", *sources, "../kit/code/anomalous.application/open.ny",
                "../kit/code/anomalous.reactor/open.ny", "oculus_reactor.ny"], check=True)
PYTHON
else
cat > proof.mk <<'MAKE'
include Makefile
.PHONY: proof
proof:
	"$(NIL_SDK)/nilcompiler" --quiet --no-bundle -I "$(NIL_SDK)/nilstd" -I src \
	    -o proof.nil $(desk_sources) $(addprefix $(DIMENSION_DIR)/code/anomalous.,application/open.ny reactor/open.ny) oculus_reactor.ny
MAKE
env -u MAKEFLAGS make --no-print-directory -s -f proof.mk proof NIL_SDK="$sdk" LAMBDA_DIR=../lambda DIMENSION_DIR=../kit
fi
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
