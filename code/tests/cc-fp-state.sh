#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-fp-state.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/CPU state.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
./dimension cc "${strict[@]}" -c code/tests/fp/state.c -o "$stage/state.o"
./dimension c++ --x87-sse2 "${strict[@]}" -c code/tests/fp/calculate.cpp -o "$stage/calculate.o"
args=()
for layout in large expanded; do
    app="$stage/$layout.elf"
    ./dimension vessel-link "--$layout" --main-void -o "$app" "$stage/state.o" "$stage/calculate.o"
    args+=(--sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
done
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to the x87/SSE2 console checkout}"
./dimension cc --make -o "$stage/plain.elf" - <<'C'
int main(void) { return 0; }
C
plain=(--sha256 "$(sha256sum < "$stage/plain.elf" | cut -c1-64)" "$stage/plain.elf")
disk=$stage/session.img
legacy=$(./dimension vessel-loader -o "$disk" "${plain[@]}")
if ./dimension vessel-loader -o "$disk" "${args[@]}" "${plain[@]}" > "$stage/mixed" 2>&1; then exit 1; fi
grep -q 'one CPU profile' "$stage/mixed"
[[ $(sha256sum < "$disk" | cut -c1-64) == "$legacy" ]]
if ./dimension vessel-launch --sha256 "$legacy" "$disk" "$stage/large.elf" > "$stage/mismatch" 2>&1; then exit 1; fi
grep -q 'expected an x87/SSE2 console loader' "$stage/mismatch"
pin=$(./dimension vessel-loader -o "$disk" "${args[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
./dimension vessel-launch --transcript "$stage/events" --sha256 "$pin" "$disk" \
    "$stage"/{large,expanded,large,expanded}.elf > "$stage/actual"
printf 'gate\ngate\n%.0s' {1..4} | cmp - "$stage/actual"
echo 'Four clean starts and eight returns preserved x87, MXCSR and all 16 XMM registers.'
