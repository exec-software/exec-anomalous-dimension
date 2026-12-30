#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/string view.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-std=c++23 -Wall -Wextra -Werror -pedantic-errors)
args=()
for source in code/examples/log-summary.cpp code/tests/view-bounds.cpp; do
    base="$stage/$(basename "$source" .cpp)"
    ./dimension c++ --libstdc++ "${strict[@]}" -MD -MP -MF "$base.d" -c "$source" -o "$base.o"
    grep -q '/string_view:' "$base.d"
    grep -Fq '/code/kit/libstdcxx/bits/c++config.h:' "$base.d"
    if grep -Fq dimension-cxx "$base.d"; then exit 1; fi
    ./dimension vessel-link --main-void --large -o "$base.elf" "$base.o"
    nm -u "$base.elf" > "$stage/imports"
    test ! -s "$stage/imports"
    args+=(--sha256 "$(sha256sum < "$base.elf" | cut -c1-64)" "$base.elf")
done
echo 'GNU string_view and checked-access failure linked without host imports.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension c++ --host "${strict[@]}" code/examples/log-summary.cpp -o "$stage/host"
app="$stage/log-summary.elf"
disk="$stage/views.img"
pin=$(./dimension vessel-loader -o "$disk" "${args[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
printf '[INFO] Booted\n[WARN] Late\r\n# comment\n\n[ERROR] Offline\n[INFO] Stopped' > "$stage/normal"
printf '[WARN] %06137d' 1 > "$stage/limit"
{ cat "$stage/limit"; printf '\n'; } > "$stage/excess"
printf '[INFO] text\0more' > "$stage/zero"
printf '[DEBUG] Event' > "$stage/unknown"
printf '[ERROR] \n' > "$stage/malformed"
: > "$stage/empty"
printf 'info=2 warnings=1 errors=1\n' | cmp - <("$stage/host" < "$stage/normal")
# A failed check must retire this task and allow the next one to run.
tasks=("$stage/view-bounds.elf")
printf 'C++ vessel terminated' > "$stage/expected"
for name in normal limit excess zero unknown malformed empty; do
    code=0
    "$stage/host" < "$stage/$name" >> "$stage/expected" || code=$?
    echo "$code" >> "$stage/codes"
    tasks+=(--input "$stage/$name" "$app")
done
result=0
./dimension vessel-launch --transcript "$stage/session.jsonl" --sha256 "$pin" "$disk" "${tasks[@]}" > "$stage/out" || result=$?
test "$result" = 70
cmp "$stage/expected" "$stage/out"
python3 -B - "$stage" <<'PY'
import json
from pathlib import Path
import sys
stage = Path(sys.argv[1])
host = [int(n) for n in (stage / 'codes').read_text().splitlines()]
records = map(json.loads, (stage / 'session.jsonl').read_bytes().splitlines())
guest = [row['code'] for row in records if row['event'] == 'kernel.console_vessel.exited']
if host != [0, 0, 1, 2, 2, 2, 0] or guest != [70, *host]:
    raise SystemExit(f'Unexpected exit codes, host {host}, guest {guest}')
PY
mv -fT "$app" build/log-summary.elf
echo 'The guest terminated on failed at() and matched the hosted reader for seven input cases.'
