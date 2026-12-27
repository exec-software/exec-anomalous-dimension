#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
mkdir -p build
work=$(mktemp -d "$PWD/build/test-cleanup.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
declaration=code/tests/cleanup.nildata
if [[ -n ${CLEANUP_ROOT:-} ]]; then declaration="$CLEANUP_ROOT/code/cleanup.nildata"; fi
[[ -f $declaration ]] || { echo "Missing declaration: $declaration" >&2; exit 1; }

# Require a standalone host to receive every transitive dependency.
./dimension stage "$work/include" anomalous.cleanup >/dev/null
for unit in cleanup admission application warrant; do
    cmp "code/anomalous.$unit/open.ny" "$work/include/anomalous/$unit.ny"
    cmp "code/anomalous.$unit/dimension.nildata" "$work/include/manifests/anomalous.$unit.nildata"
done
"$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" -o "$work/test.nil" code/tests/cleanup.ny
"$sdk/nilinterpreter" --no-ai --strict-bounds --memory-mode=safe "$work/test.nil" -- "$declaration" > "$work/vm"
grep -Fx 'Cleanup admission passed for preview, scope, actor, generation, attendance and replay' "$work/vm"
