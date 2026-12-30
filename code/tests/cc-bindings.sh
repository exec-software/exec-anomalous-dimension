#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-bindings.sh [--link-only]' >&2
    exit 2
fi
: "${NIL_COMPILER_ROOT:?set NIL_COMPILER_ROOT to a nilcompiler checkout}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/nil bindings.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
# Copy just the original header, pinned to nilcompiler c0ad613ec58f245fb6f0c9ba8501db958963803c.
cp -- "$NIL_COMPILER_ROOT/src/binding_reference.hpp" "$stage/"
(cd "$stage" && sha256sum --check <<'PIN'
8c43bc7cde5f5ac5192edab41ee2306adc6c912dd60f5c20a7138d1f7a8b3126  binding_reference.hpp
PIN
)
source=code/tests/bindings.cpp
strict=(-std=c++23 -Os -Wall -Wextra -Werror -pedantic-errors -I "$stage")
./dimension c++ --host "${strict[@]}" "$source" -o "$stage/host"
app=$stage/bindings.elf
tasks=()
index=0
run() {
    local expected=$1 status=0 arg
    shift
    local part=$stage/host-$index
    "$stage/host" "$@" > "$part" || status=$?
    cat "$part" >> "$stage/expected"
    index=$((index + 1))
    test "$status" = "$expected"
    echo "$status" >> "$stage/codes"
    for arg in "$@"; do tasks+=(--arg "$arg"); done
    tasks+=("$app")
}
cell='$nil.binding.cell.'
long="ref<$(printf '%1536s' '')${cell}anything>"
run 0 i32 bool ' u 8 '
run 0 "${cell}text" "ref<${cell}i64>"
run 1 "ref<${cell}unknown>" '' i64
run 0 "$long" "$long" "$long" "$long" "$long" "$long" "$long" "$long"
run 1 "other<${cell}u8>" "ref<${cell}text"
run 2
run 0 "${cell}f64" "ref < ${cell}bool >"
run 0 "$long" u8
test "$(grep -cx 'reference anything' "$stage/expected")" = 9
echo 'Hosted NIL binding references passed, including nine long owning-string copies.'

./dimension c++ --libstdc++ "${strict[@]}" -c "$source" -o "$stage/bindings.o"
./dimension vessel-link --startup --large --main bindings -o "$app" "$stage/bindings.o"
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"
echo 'The original NIL header linked without host imports.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a post-boot loader checkout}"
disk=$stage/loader.img
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NILCC NIL_SDK
status=0
./dimension vessel-launch --transcript "$stage/session.jsonl" --sha256 "$pin" "$disk" \
    "${tasks[@]}" > "$stage/actual" || status=$?
test "$status" = 1
cmp "$stage/expected" "$stage/actual"
python3 -B - "$stage" <<'PY'
import json
from pathlib import Path
import sys

stage = Path(sys.argv[1])
codes = (stage / 'codes').read_text().splitlines()
host = [(int(code), (stage / f'host-{i}').read_bytes()) for i, code in enumerate(codes)]
rows = map(json.loads, (stage / 'session.jsonl').read_bytes().splitlines())
guest, output = [], bytearray()
for row in rows:
    if row['event'] == 'kernel.console_vessel.write':
        output.extend(bytes.fromhex(row['hex']))
    elif row['event'] == 'kernel.console_vessel.exited':
        guest.append((row['code'], bytes(output)))
        output.clear()
if guest != host:
    raise SystemExit(f'NIL binding results differ, Linux {host}, guest {guest}')
PY
echo 'Eight NIL binding launches matched Linux across valid, invalid and empty argument lists.'
