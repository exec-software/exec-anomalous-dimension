#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
mkdir -p build
work=$(mktemp -d "$PWD/build/test-reactor.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

./dimension stage "$work/include" anomalous.reactor >/dev/null
for unit in reactor application desk; do
    cmp "code/anomalous.$unit/open.ny" "$work/include/anomalous/$unit.ny"
    cmp "code/anomalous.$unit/dimension.nildata" "$work/include/manifests/anomalous.$unit.nildata"
done
cp code/tests/reactor.ny "$work/client.ny"
"$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" -o "$work/test.nil" "$work/client.ny"
"$sdk/nilinterpreter" --no-ai --strict-bounds "$work/test.nil" > "$work/vm"
grep -Fx 'Hosted Reactor catalogue checks passed' "$work/vm"

cat > "$work/expected" <<'ROWS'
create.example.studio  New Studio profile
preset.example.studio  Place Studio layout
view.example.studio:focus  Place Focus
place.example.studio.editor  Place Editor
place.example.studio.preview  Place Preview
ROWS
./dimension palette code/examples/studio.nildata > "$work/rows"
diff -u "$work/expected" "$work/rows"
./dimension palette code/examples/studio.nildata PROOFREAD > "$work/hits"
tail -1 "$work/expected" | diff -u - "$work/hits"
./dimension palette code/examples/studio.nildata unlisted > "$work/hits"
[[ ! -s $work/hits ]]
if ./dimension palette code/examples/tools.nildata > "$work/rows" 2> "$work/reason"; then exit 1; fi
[[ ! -s $work/rows ]]
grep -Fq 'The package offers no cards' "$work/reason"
if ./dimension palette VERSION > "$work/rows" 2> "$work/reason"; then exit 1; fi
[[ ! -s $work/rows && -s $work/reason ]]
echo 'Placement preview and search checks passed'

case ${DIMENSION_REACTOR_NATIVE:-0} in
    0) exit 0 ;;
    1) ;;
    *) echo 'DIMENSION_REACTOR_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
"$sdk/nilassembler" -o "$work/test.o" "$work/test.nil"
"$sdk/nillinker" -o "$work/test.native" "$work/test.o"
"$work/test.native" > "$work/native"
diff -u "$work/vm" "$work/native"
echo 'Native Reactor catalogue checks matched the interpreter'
