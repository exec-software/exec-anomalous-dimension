#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --x87-sse2 ]]; then
    echo 'Usage: hag-standalone.sh [--x87-sse2]' >&2
    exit 2
fi
: "${HAG_ROOT:?set HAG_ROOT to an exec-hag checkout}"
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
mkdir -p build
stage=$(mktemp -d "$PWD/build/hag standalone.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
revision=93c464c6c6256b142bb0cef3bae3f3eb03b63326
test_source=legacy/tests/test_allocator_standalone.c
allocator=legacy/hag/memory/allocator.c
git -C "$HAG_ROOT" archive "$revision" -- "$test_source" "$allocator" legacy/hag/memory/allocator.h |
    tar -xf - -C "$stage"
(
    cd "$stage"
    sha256sum --check --strict <<'SHA'
c020f947283e01513256fa017a54db45940a028743f8719123efba408038f4f9  legacy/tests/test_allocator_standalone.c
f2a65d94c4bee6161cd4b7bda77fe02998f8ea50aeed26e7cb487eac523ac72a  legacy/hag/memory/allocator.c
e752658ba8fbeb922d9dfd0d68f717056683852713a4f31de52a729fa38e83fc  legacy/hag/memory/allocator.h
SHA
)
# Redirect malloc in the failure variant so the first slab cannot grow.
# The regression's own CHECK prints the source location and calls exit.
cat > "$stage/refuse.c" <<'C'
#include <stddef.h>
void *refuse_storage(size_t bytes) {
    (void)bytes;
    return NULL;
}
C
# Keep __FILE__ stable across builds and independent of checkout path length.
common=(-std=c11 -Os -Wall -Wextra -Wpedantic -Werror "-ffile-prefix-map=$stage=/hag"
        -I "$stage/legacy" "$stage/$test_source" "$stage/$allocator")
refuse=(-Dmalloc=refuse_storage "$stage/refuse.c")
./dimension cc --host "${common[@]}" -o "$stage/reference"
./dimension cc --host "${common[@]}" "${refuse[@]}" -o "$stage/fault"
"$stage/reference" > "$stage/success"
printf 'standalone legacy allocator regression passed\n' | cmp - "$stage/success"
status=0
"$stage/fault" > "$stage/out" 2> "$stage/failure" || status=$?
[[ $status == 1 && ! -s $stage/out ]]
printf '/hag/%s:54: objects[i] != NULL\n' "$test_source" | cmp - "$stage/failure"

profile=()
output=build/hag-standalone.elf
if [[ ${1:-} == --x87-sse2 ]]; then
    # Compile the exact upstream source, including typed long-double accesses.
    profile=(--x87-sse2)
    output=build/hag-standalone-x87-sse2.elf
else
    # The general-register profile uses a matching integer alignment probe.
    patch -d "$stage" -p1 --batch --fuzz=0 < code/tests/hag/standalone/alignment.patch
fi
app="$stage/pass.elf"
fault="$stage/fail.elf"
./dimension cc --make --large "${profile[@]}" "${common[@]}" -o "$app"
./dimension cc --make --large "${profile[@]}" "${common[@]}" "${refuse[@]}" -o "$fault"
if (( ${#profile[@]} )); then
    objdump -d "$app" > "$stage/instructions"
    for op in fldt fstpt; do
        grep -Eq "[[:space:]]$op[[:space:]]" "$stage/instructions" ||
            { echo "Missing x87 $op in unmodified HAG regression" >&2; exit 1; }
    done
    echo 'Unmodified HAG regression linked with x87 long-double loads and stores.'
fi
disk="$stage/hag.img"
digest() { sha256sum < "$1" | cut -c1-64; }
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(digest "$app")" "$app" \
    --sha256 "$(digest "$fault")" "$fault")
unset ANOMALOUS_ROOT NIL_SDK NILCC

# Follow a deep exit with another complete launch in the same boot.
status=0
./dimension vessel-launch --transcript "$stage/log" --sha256 "$pin" "$disk" \
    "$app" "$fault" "$app" > "$stage/actual" || status=$?
[[ $status == 1 ]]
cat "$stage/success" "$stage/failure" "$stage/success" | cmp - "$stage/actual"
python3 -B - "$stage/log" <<'PY'
import json
import sys

with open(sys.argv[1]) as stream:
    codes = [row["code"] for row in map(json.loads, stream)
             if row["event"] == "kernel.console_vessel.exited"]
if codes != [0, 1, 0]:
    raise SystemExit(f"Unexpected HAG regression statuses: {codes}")
PY
mv -fT "$app" "$output"
echo 'HAG standalone allocator checks, early exit and repeat launch matched the hosted regression.'
