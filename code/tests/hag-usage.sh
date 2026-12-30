#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
: "${HAG_ROOT:?set HAG_ROOT to an exec-hag checkout}"
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
mkdir -p build
stage=$(mktemp -d "$PWD/build/hag usage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
revision=93c464c6c6256b142bb0cef3bae3f3eb03b63326
git -C "$HAG_ROOT" archive "$revision" -- legacy/hag/memory/allocator.{c,h} | tar -xf - -C "$stage"
project=code/tests/hag/words
cmake -G Ninja -S "$project" -B "$stage/host" -DHAG_LEGACY="$stage/legacy" -DCMAKE_CXX_STANDARD=23
cmake --build "$stage/host" --parallel 2
cmake -G Ninja -S "$project" -B "$stage/target" --toolchain "$PWD/code/kit/anomalous.cmake" \
    -DHAG_LEGACY="$stage/legacy" -DHAG_OBSERVE_USAGE=ON
cmake --build "$stage/target" --parallel 2
approvals=()
for app in "$stage/target"/{hag-words,hag-usage-165,hag-usage-90}.elf; do
    approvals+=(--sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
done
pin=$(./dimension vessel-loader -o "$stage/disk.img" "${approvals[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK

python3 -B - "$stage" "$pin" <<'PY'
import json
from pathlib import Path
import re
import subprocess
import sys

stage, pin = Path(sys.argv[1]), sys.argv[2]
distinct = b' '.join(f'w{i:03d}'.encode() for i in range(256))
cases = [('64KiB', b'Ab! ' * 16384, 0, 1), ('distinct', distinct, 0, 256),
         ('excess', distinct + b' w256', 3, 256), ('fresh', b'', 0, 0)]
references, samples = {}, {}
for name, data, status, words in cases:
    (stage / name).write_bytes(data)
    host = subprocess.run([stage / 'host/hag-words'], input=data,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if host.returncode != status:
        raise SystemExit(f'Unexpected hosted status {host.returncode} for {name}')
    references[name], samples[name] = host.stdout, []

for pattern in (165, 90):
    tasks = []
    for name, *_ in cases:
        for binary in ('hag-words', f'hag-usage-{pattern}'):
            tasks.extend(['--input', stage / name, stage / 'target' / (binary + '.elf')])
    log = stage / 'session.jsonl'
    result = subprocess.run(['./dimension', 'vessel-launch', '--transcript', log,
                             '--sha256', pin, stage / 'disk.img', *tasks], stdout=subprocess.PIPE)
    actual, output = [], bytearray()
    for row in map(json.loads, log.read_bytes().splitlines()):
        if row['event'] == 'kernel.console_vessel.write':
            output.extend(bytes.fromhex(row['hex']))
        elif row['event'] == 'kernel.console_vessel.exited':
            actual.append((row['code'], bytes(output)))
            output.clear()
    if result.returncode != 3 or len(actual) != 2 * len(cases):
        raise SystemExit(f'Unexpected launch results {actual!r}')
    for i, (name, _, status, words) in enumerate(cases):
        plain, (code, report) = actual[2 * i:2 * i + 2]
        expected = references[name]
        if plain != (status, expected) or code != status or not report.startswith(expected):
            raise SystemExit(f'{name} differs from hosted execution {plain!r} {(code, report)!r}')
        match = re.fullmatch(rb'HAG usage (\d+) (\d+) (\d+) (\d+)\n', report[len(expected):])
        if not match:
            raise SystemExit(f'Missing usage observations for {name} in {report!r}')
        hag, reserved, depth, pressure = map(int, match.groups())
        if (hag, reserved, pressure) != (words * 48, 12288, 16384) or not 0 < depth < 4096:
            raise SystemExit(f'Unexpected observations for {name} in {report!r}')
        samples[name].append((hag, reserved, depth, pressure))

print('Bytes       HAG used    NIL reserved    stack writes (lower bound)    pressure')
for name, runs in samples.items():
    hag, reserved, depth, pressure = max(runs, key=lambda row: row[2])
    print(f'{name:10} {hag:9} {reserved:15} {depth:29} {pressure:11}')
PY
