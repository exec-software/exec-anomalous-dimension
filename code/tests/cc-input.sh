#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a snapshot-enabled OS checkout}"
if (( $# > 1 )) || [[ $# == 1 && $1 != --compact-headers ]]; then
    echo 'Usage: cc-input.sh [--compact-headers]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc-input.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
export TMPDIR="$stage"

digest() {
    sha256sum < "$1" | cut -d' ' -f1
}

# Use the kit's <cstdio> even if the caller selected GNU headers globally.
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension c++ -c -Wall -Wextra -Werror -pedantic-errors code/examples/inspect.cpp -o "$stage/inspect.o"
reader="$stage/inspect.elf"
./dimension vessel-link "$@" -o "$reader" "$stage/inspect.o"
total="$stage/total.elf"
./dimension c++ -c -Wall -Wextra -Werror -pedantic-errors code/examples/total.cpp -o "$stage/total.o"
./dimension vessel-link "$@" -o "$total" "$stage/total.o"
approvals=(--sha256 "$(digest "$reader")" "$reader" --sha256 "$(digest "$total")" "$total")
if [[ -n ${HAG_ROOT:-} ]]; then
    # Keep the chosen snapshot and its hosted reference in a private kit.
    mkdir -p "$stage/code/tests"
    cp dimension "$stage/"
    cp -R code/{kit,anomalous.rite} "$stage/code/"
    cp -R code/tests/{hag,hag-snapshot.sh} "$stage/code/tests/"
    if [[ -n ${HAG_SNAPSHOT:-} ]]; then
        HAG_SNAPSHOT=$(realpath -e -- "$HAG_SNAPSHOT")
        export HAG_SNAPSHOT
    fi
    NIL_SDK=$(realpath "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}") \
        ANOMALOUS_ROOT=$(realpath "$ANOMALOUS_ROOT") HAG_ROOT=$(realpath "$HAG_ROOT") \
        "$stage/code/tests/hag-snapshot.sh" "$@"
    hag="$stage/build/hag-snapshot"
    approvals+=(--sha256 "$(digest "$hag.elf")" "$hag.elf")
fi
disk="$stage/programs.img"
pin=$(./dimension vessel-loader -o "$disk" "${approvals[@]}")
unset ANOMALOUS_ROOT NIL_SDK NILCC HAG_ROOT
launch=(./dimension vessel-launch --sha256 "$pin" "$disk")
python3 -B - "$stage" <<'PY'
from pathlib import Path
import sys
stage = Path(sys.argv[1])
with (stage / 'expected').open('w') as proof:
    for size in (0, 1, 4095, 4096, 4097, 65536, 65537):
        data = bytes(i % 256 for i in range(size))
        (stage / f'sample {size}').write_bytes(data)
        if size <= 65536:
            print(f'Read {size} bytes, sum = {sum(data)}', file=proof)
    print('No input', file=proof)
    print('Read 0 bytes, sum = 0', file=proof)
PY
batch=()
for size in 0 1 4095 4096 4097 65536; do
    batch+=(--input "$stage/sample $size" "$reader")
done
report="$stage/boot.jsonl"
./dimension vessel-launch --transcript "$report" --sha256 "$pin" "$disk" \
    "${batch[@]}" "$reader" --input "$stage/sample 0" "$reader" > "$stage/out"
cmp "$stage/expected" "$stage/out"
# An absent snapshot must produce no receipt. Check the size and hash for
# each occurrence independently of the verifier and of the reader's sum.
python3 -B - "$stage" <<'PY'
from hashlib import sha256
import json
from pathlib import Path
import sys
stage = Path(sys.argv[1])
rows = [json.loads(line) for line in (stage / 'boot.jsonl').read_bytes().splitlines()]
actual = [(row['index'], row['bytes'], row['sha256']) for row in rows
          if row['event'] == 'kernel.console_loader.input_ready']
expected = [(i, n, sha256((stage / f'sample {n}').read_bytes()).hexdigest())
            for i, n in enumerate((0, 1, 4095, 4096, 4097, 65536, None, 0), 1) if n is not None]
if actual != expected or len([r for r in rows if r['event'] == 'kernel.ny_vessel.released']) != 8:
    raise SystemExit('unexpected input receipt or incomplete retirement')
PY
echo 'Eight launches distinguished absent, empty, page boundaries and full 64 KiB binary input.'
# Parse ranges without a sentinel. Follow malformed input with a valid
# document and check that later launches still start cleanly.
printf '  -12\t23\r\n31' > "$stage/numbers"
printf '2147483647 2147483647' > "$stage/wide"
printf '2147483648' > "$stage/overflow"
printf '5\0009' > "$stage/nul"
printf '1-2' > "$stage/joined"
printf '%255s7' '' > "$stage/exact"
printf '%256s7' '' > "$stage/large"
status=0
./dimension vessel-launch --transcript "$report" --sha256 "$pin" "$disk" \
    --input "$stage/numbers" "$total" --input "$stage/wide" "$total" \
    --input "$stage/overflow" "$total" --input "$stage/nul" "$total" \
    --input "$stage/joined" "$total" --input "$stage/large" "$total" \
    "$total" --input "$stage/exact" "$total" > "$stage/out" || status=$?
[[ $status == 3 ]]
printf 'Total = 42\nTotal = 4294967294\nTotal = 7\n' | cmp - "$stage/out"
python3 -B - "$report" <<'PY'
import json
import sys
with open(sys.argv[1], 'rb') as source:
    exits = [e['code'] for e in map(json.loads, source) if e['event'] == 'kernel.console_vessel.exited']
if exits != [0, 0, 3, 3, 3, 2, 1, 0]:
    raise SystemExit(f'unexpected integer document results: {exits}')
PY
echo 'C++ parsed signed records, checked token and document bounds and printed a 64-bit total.'
mkfifo "$stage/pipe"
for path in "$stage/sample 65537" "$stage/missing" "$stage/pipe" "$stage"; do
    status=0
    "${launch[@]}" --input "$path" "$reader" > "$stage/out" 2> "$stage/error" || status=$?
    [[ $status == 125 && ! -s $stage/out && -s $stage/error ]] || exit 1
done
if [[ -n ${hag:-} ]]; then
    # Three malformed launches bracket two valid reports. No attachment
    # may flow into the next occurrence of the same program.
    head -c 5 "$hag.bin" > "$stage/short"
    cat "$hag.bin" "$hag.bin" > "$stage/long"
    status=0
    ./dimension vessel-launch --transcript "$report" --sha256 "$pin" "$disk" \
        --input "$stage/short" "$hag.elf" --input "$hag.bin" "$hag.elf" "$hag.elf" \
        --input "$stage/long" "$hag.elf" --input "$hag.bin" "$hag.elf" >"$stage/out" || status=$?
    [[ $status == 2 ]]
    cat "$hag.txt" "$hag.txt" | cmp - "$stage/out"
    python3 -B - "$report" "$hag.txt" <<'PY'
import json
from pathlib import Path
import sys
rows = (json.loads(line) for line in Path(sys.argv[1]).read_bytes().splitlines())
exits = [(r['code'], r['bytes']) for r in rows if r['event'] == 'kernel.console_vessel.exited']
success = (0, Path(sys.argv[2]).stat().st_size)
if exits != [(2, 0), success, (2, 0), (2, 0), success]:
    raise SystemExit(f'unexpected per-launch HAG results: {exits}')
PY
    echo 'The same HAG Info ELF matched the hosted report twice and declined missing or malformed input.'
fi
python3 -B code/tests/console/input_rejections.py "$disk" "$pin" "$reader"
[[ $(digest "$disk") == "$pin" ]]
