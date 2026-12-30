#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/vector guest.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-Wall -Wextra -Werror -pedantic-errors)
gnu=(./dimension c++ --libstdc++ "${strict[@]}")
for std in c++11 c++14; do
    "${gnu[@]}" -std="$std" -fsyntax-only code/examples/percentiles.cpp
done
for std in c++17 c++20 c++26; do
    "${gnu[@]}" -std="$std" -fsyntax-only code/tests/vector.cpp
done
args=()
for source in code/tests/vector.cpp code/tests/vector-failure.cpp code/examples/percentiles.cpp; do
    base="$stage/$(basename "$source" .cpp)"
    "${gnu[@]}" -std=c++23 -MD -MP -MF "$base.d" -c "$source" -o "$base.o"
    grep -Fq '/code/kit/libstdcxx/vector:' "$base.d"
    grep -Fq '/bits/stl_vector.h:' "$base.d"
    if grep -Fq dimension-cxx "$base.d"; then exit 1; fi
    ./dimension vessel-link --main-void --large -o "$base.elf" "$base.o"
    nm -u "$base.elf" > "$stage/imports"
    test ! -s "$stage/imports"
    args+=(--sha256 "$(sha256sum < "$base.elf" | cut -c1-64)" "$base.elf")
done
grep -Fq '/bits/unique_ptr.h:' "$stage/vector.d"
if printf '#include <memory>\nauto p = std::make_unique<int[3]>();\n' |
    "${gnu[@]}" -std=c++23 -fsyntax-only - > "$stage/error" 2>&1; then
    echo 'make_unique accepted a fixed-bound array' >&2
    exit 1
fi
grep -q 'deleted' "$stage/error"
echo 'GNU vector examples linked without host imports.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension c++ --host "${strict[@]}" -std=c++23 code/examples/percentiles.cpp -o "$stage/host"
app="$stage/percentiles.elf"
failure="$stage/vector-failure.elf"
disk="$stage/vectors.img"
pin=$(./dimension vessel-loader -o "$disk" "${args[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
python3 -B - "$stage" <<'PY'
from pathlib import Path
import struct
import sys
stage = Path(sys.argv[1])
cases = {'single': [65535], 'mixed': [255, 256, 0, 1, 256, 128, 65535],
         'ascending': list(range(4096)), 'descending': list(range(4095, -1, -1)),
         'same': [83] * 4096, 'shuffled': [(i * 1559) % 65536 for i in range(4096)]}
for name, values in cases.items():
    (stage / name).write_bytes(struct.pack(f'<{len(values)}H', *values))
    values.sort()
    n = len(values)
    median, p95 = values[(n - 1) // 2], values[(95*n - 1) // 100]
    (stage / (name + '.ref')).write_text(f'samples={n} p50={median} p95={p95} max={values[-1]}\n')
(stage / 'empty').write_bytes(b'')
(stage / 'odd').write_bytes(b'\x00\x01\x02')
(stage / 'extra').write_bytes(bytes(8194))
PY

printf '25 vector cycles passed\n' > "$stage/expected"
tasks=("$stage/vector.elf")
for name in single mixed ascending descending same shuffled; do
    "$stage/host" < "$stage/$name" | cmp - "$stage/$name.ref"
    cat "$stage/$name.ref" >> "$stage/expected"
    tasks+=(--input "$stage/$name" "$app")
done
./dimension vessel-launch --sha256 "$pin" "$disk" "${tasks[@]}" > "$stage/out"
cmp "$stage/expected" "$stage/out"

# Check separate failures and a successful task after all three terminations.
printf a > "$stage/allocation"
printf l > "$stage/length"
result=0
./dimension vessel-launch --transcript "$stage/failures.jsonl" --sha256 "$pin" "$disk" \
    --input "$stage/allocation" "$failure" --input "$stage/length" "$failure" "$failure" \
    --input "$stage/empty" "$app" --input "$stage/odd" "$app" --input "$stage/extra" "$app" \
    "$stage/vector.elf" > "$stage/out" || result=$?
test "$result" = 70
printf 'C++ vessel allocation failedC++ vessel terminatedC++ vessel terminated25 vector cycles passed\n' | cmp - "$stage/out"
python3 -B - "$stage/failures.jsonl" <<'PY'
from pathlib import Path
import json
import sys
rows = map(json.loads, Path(sys.argv[1]).read_bytes().splitlines())
codes = [r['code'] for r in rows if r['event'] == 'kernel.console_vessel.exited']
if codes != [70, 70, 70, 1, 2, 2, 0]:
    raise SystemExit(f'Unexpected guest exits {codes}')
PY
mv -fT "$app" build/percentiles.elf
echo 'The guest matched all percentiles and reused storage after successful and failed vector operations.'
