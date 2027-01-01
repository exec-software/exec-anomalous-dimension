#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-compact-headers.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/compact headers.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG

# Use the same application object for every link. ELF padding and symbols
# can hide the savings, so measure the executable section directly.
src=code/examples/inspect.cpp
obj=$stage/inspect.o
./dimension c++ -g -c -Wall -Wextra -Werror -pedantic-errors "$src" -o "$obj"
text_bytes() {
    size -A "$1" | awk '$1 == ".text" {print $2}'
}
layouts=(compact large expanded)
for layout in "${layouts[@]}"; do
    flags=()
    if [[ $layout != compact ]]; then flags+=("--$layout"); fi
    inline=$stage/$layout-inline.elf
    shared=$stage/$layout-shared.elf
    ./dimension vessel-link "${flags[@]}" -o "$inline" "$obj"
    ./dimension vessel-link "${flags[@]}" --compact-headers -o "$shared" "$obj"
    before=$(text_bytes "$inline")
    after=$(text_bytes "$shared")
    printf '%s .text with inline and shared Ny headers: %s and %s bytes\n' "$layout" "$before" "$after"
    (( after > 0 && after < before ))
done

# Both Make drivers must forward the selector through the native link.
for driver in cc c++; do
    ./dimension "$driver" --make --native --compact-headers --large "$obj" -o "$stage/make.elf"
    cmp "$stage/large-shared.elf" "$stage/make.elf"
done

app=$stage/large-shared.elf
cp "$app" "$stage/saved"
cp "$app.debug" "$stage/saved.debug"
refuse() {
    local reason=$1
    shift
    if "$@" -o "$app" > "$stage/error" 2>&1; then
        echo "Unexpected success: $*" >&2
        exit 1
    fi
    grep -Fq -- "$reason" "$stage/error" || { cat "$stage/error" >&2; exit 1; }
    cmp "$stage/saved" "$app"
    cmp "$stage/saved.debug" "$app.debug"
}
duplicate=(--compact-headers --compact-headers "$obj")
refuse 'duplicate --compact-headers' ./dimension vessel-link "${duplicate[@]}"
refuse 'duplicate --compact-headers' ./dimension cc --make --native "${duplicate[@]}"
refuse 'compile one source without link options' ./dimension c++ --make --compact-headers -c "$src"
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a console loader checkout with compact header support}"

# Cross a read block, an input page and the entire snapshot in one boot.
python3 -B - "$stage" <<'PY'
from pathlib import Path
import sys

stage = Path(sys.argv[1])
with (stage / 'expected').open('w') as out:
    for layout, length in [('compact', 129), ('large', 4097), ('expanded', 65536)]:
        data = bytes((i * 131) % 256 for i in range(length))
        (stage / layout).write_bytes(data)
        for _ in range(2):
            print(f'Read {len(data)} bytes, sum = {sum(data)}', file=out)
PY
approvals=()
tasks=()
for layout in "${layouts[@]}"; do
    for file in "$stage/$layout-"{inline,shared}.elf; do
        approvals+=(--sha256 "$(sha256sum < "$file" | cut -c1-64)" "$file")
        tasks+=(--input "$stage/$layout" "$file")
    done
done
disk=$stage/headers.img
pin=$(./dimension vessel-loader -o "$disk" "${approvals[@]}")
unset ANOMALOUS_ROOT NIL_SDK NILCC
./dimension vessel-launch --transcript "$stage/boot.jsonl" --sha256 "$pin" "$disk" \
    "${tasks[@]}" > "$stage/actual"
cmp "$stage/expected" "$stage/actual"
python3 -B - "$stage/boot.jsonl" <<'PY'
import json
import sys

with open(sys.argv[1], 'rb') as stream:
    rows = list(map(json.loads, stream))
layouts = [r.get('layout', 'compact') for r in rows if r['event'] == 'kernel.console_vessel.ready']
codes = [r['code'] for r in rows if r['event'] == 'kernel.console_vessel.exited']
if layouts != ['compact', 'compact', 'large', 'large', 'expanded', 'expanded'] or codes != [0] * 6:
    raise SystemExit(f'Unexpected guest layouts or exits: {layouts}, {codes}')
PY
echo 'Shared and inline Ny headers produced identical binary input reports across all three layouts.'
