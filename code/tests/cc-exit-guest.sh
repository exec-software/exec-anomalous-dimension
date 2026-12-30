#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/exit guest.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
strict=(-O2 -Wall -Wextra -Werror -pedantic-errors)
c=code/tests/exit/handlers.c
cpp=code/tests/exit/destructors.cpp
./dimension cc --host "${strict[@]}" "$c" -o "$stage/c"
./dimension c++ --host "${strict[@]}" "$cpp" -o "$stage/cpp"
./dimension cc --make "${strict[@]}" "$c" -o "$stage/c.elf"
./dimension c++ --make --large "${strict[@]}" "$cpp" -o "$stage/cpp.elf"
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
disk="$stage/exit.img"
digest() { sha256sum < "$1" | cut -c1-64; }
pin=$(./dimension vessel-loader -o "$disk" \
    --sha256 "$(digest "$stage/c.elf")" "$stage/c.elf" \
    --sha256 "$(digest "$stage/cpp.elf")" "$stage/cpp.elf")
unset ANOMALOUS_ROOT NILCC NIL_SDK

# A normal return after _Exit must start with fresh registration lists,
# even though no cleanup ran in the previous launch of the same executable.
tasks=()
for trial in c-e cpp-e c-q cpp-q c-x cpp-x c-r cpp-r; do
    program=${trial%-*}
    printf '%s' "${trial#*-}" > "$stage/$trial.in"
    status=0
    "$stage/$program" < "$stage/$trial.in" >> "$stage/expected" || status=$?
    echo "$status" >> "$stage/codes"
    tasks+=(--input "$stage/$trial.in" "$stage/$program.elf")
done
result=0
./dimension vessel-launch --transcript "$stage/session.jsonl" --sha256 "$pin" "$disk" \
    "${tasks[@]}" > "$stage/out" || result=$?
test "$result" = 219
cmp "$stage/expected" "$stage/out"

# The vessel's failure hook replaces hosted signal delivery. Verify that
# neither callbacks nor automatic destructors run. Then use _Exit(0) from
# a callback to override a failed return and skip the remaining callbacks.
printf a > "$stage/abort.in"
printf z > "$stage/zero.in"
result=0
./dimension vessel-launch --transcript "$stage/abort.jsonl" --sha256 "$pin" "$disk" \
    --input "$stage/abort.in" "$stage/c.elf" --input "$stage/abort.in" "$stage/cpp.elf" \
    --input "$stage/zero.in" "$stage/c.elf" --input "$stage/c-r.in" "$stage/c.elf" \
    > "$stage/out" || result=$?
test "$result" = 70
printf 'C vessel abortedC vessel abortedC normal\n' | cmp - "$stage/out"
python3 -B - "$stage" <<'PY'
import json
from pathlib import Path
import sys

stage = Path(sys.argv[1])


def statuses(name):
    rows = map(json.loads, (stage / name).read_bytes().splitlines())
    return [row['code'] for row in rows if row['event'] == 'kernel.console_vessel.exited']


host = [int(code) for code in (stage / 'codes').read_text().splitlines()]
guest = statuses('session.jsonl')
# Linux exposes eight bits. The OS transcript preserves the signed int.
expected = [-37, 1, 42, 23, 65537, 24, 0, 0]
if guest != expected or host != [code & 255 for code in expected]:
    raise SystemExit(f'Unexpected termination codes, guest {guest}, host {host}')
aborted = statuses('abort.jsonl')
if aborted != [70, 70, 0, 0]:
    raise SystemExit(f'Unexpected abort codes {aborted}')
PY
echo 'C and C++ termination matched the host. Aborts skipped cleanup and allowed a fresh launch.'
