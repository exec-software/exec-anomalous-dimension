#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-string.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/string guest.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
gnu=(./dimension c++ --libstdc++ "${strict[@]}")
# The early modes support the container and the six integer overloads.
for std in c++11 c++14; do
    printf '#include <string>\nstd::string label(int n) { return "item " + std::to_string(n); }\n' |
        "${gnu[@]}" -std="$std" -fsyntax-only -
done
if printf '#include <string>\nstd::string s;\n' |
    "${gnu[@]}" -std=c++23 -D_GLIBCXX_USE_CXX11_ABI=0 -fsyntax-only - > "$stage/error" 2>&1; then
    echo 'Unexpectedly enabled the GNU copy-on-write string ABI.' >&2
    exit 1
fi
approvals=()
for source in code/tests/string.cpp code/tests/string-failure.cpp; do
    base="$stage/$(basename "$source" .cpp)"
    for std in c++17 c++20 c++26; do
        "${gnu[@]}" -std="$std" -fsyntax-only "$source"
    done
    "${gnu[@]}" -std=c++23 -MD -MP -MF "$base.d" -c "$source" -o "$base.o"
    for header in code/kit/libstdcxx/string bits/dimension_allocator.h bits/basic_string.h bits/basic_string.tcc bits/stl_vector.h; do
        grep -Fq "/$header:" "$base.d"
    done
    if grep -Fq dimension-cxx "$base.d"; then exit 1; fi
    ./dimension vessel-link --main-void --large -o "$base.elf" "$base.o"
    nm -u "$base.elf" > "$stage/imports"
    test ! -s "$stage/imports"
    approvals+=(--sha256 "$(sha256sum < "$base.elf" | cut -c1-64)" "$base.elf")
done
echo 'GNU string and vector<string> linked without host imports.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension c++ --host -std=c++23 "${strict[@]}" code/tests/string.cpp -o "$stage/host"
"$stage/host" > "$stage/reference"
printf '25 string cycles passed\n' | cmp - "$stage/reference"

# Check the first successful result again immediately after each failure.
app="$stage/string.elf"
failure="$stage/string-failure.elf"
disk="$stage/strings.img"
pin=$(./dimension vessel-loader -o "$disk" "${approvals[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
printf a > "$stage/allocation"
printf l > "$stage/length"
status=0
./dimension vessel-launch --transcript "$stage/guest.jsonl" --sha256 "$pin" "$disk" \
    "$app" --input "$stage/allocation" "$failure" "$app" --input "$stage/length" "$failure" \
    "$app" "$failure" "$app" > "$stage/out" || status=$?
test "$status" = 70
python3 -B - "$stage" <<'PY'
import json
from pathlib import Path
import sys

stage = Path(sys.argv[1])
success = (0, (stage / 'reference').read_bytes())
allocation = (70, b'C++ vessel allocation failed')
terminated = (70, b'C++ vessel terminated')
expected = [success, allocation, success, terminated, success, terminated, success]
guest, output = [], bytearray()
for row in map(json.loads, (stage / 'guest.jsonl').read_bytes().splitlines()):
    if row['event'] == 'kernel.console_vessel.write':
        output.extend(bytes.fromhex(row['hex']))
    elif row['event'] == 'kernel.console_vessel.exited':
        guest.append((row['code'], bytes(output)))
        output.clear()
if guest != expected or (stage / 'out').read_bytes() != b''.join(text for _, text in expected):
    raise SystemExit(f'Unexpected guest string results {guest!r}')
PY
echo 'GNU strings matched Linux before and after allocation, length and bounds failures.'
