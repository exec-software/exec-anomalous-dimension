#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C TZ=UTC0
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-time.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/UTC launch.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
./dimension cc --make --large --startup --main sample "${strict[@]}" code/tests/time/sample.c -o "$stage/check.elf"
# Test both C++ header profiles when GNU headers are requested.
if [[ ${ANOMALOUS_TEST_GXX:-} == 1 ]]; then
    ./dimension c++ --make --libstdc++ --large --startup "${strict[@]}" code/examples/utc.cpp -o "$stage/gnu.elf"
fi
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension c++ --make --large --startup "${strict[@]}" code/examples/utc.cpp -o "$stage/utc.elf"
if [[ -e $stage/gnu.elf ]]; then cmp "$stage"/{utc,gnu}.elf; fi
approvals=()
for file in "$stage"/{check,utc}.elf; do
    nm -u "$file" > "$stage/imports"
    test ! -s "$stage/imports"
    approvals+=(--sha256 "$(sha256sum < "$file" | cut -c1-64)" "$file")
done
echo 'C and C++ UTC applications linked without host imports.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi
disk=$(./dimension vessel-loader -o "$stage/time.img" "${approvals[@]}")
unset ANOMALOUS_ROOT NIL_SDK NILCC
# An unset guest sample must stay unavailable even on a configured host.
export ANOMALOUS_UTC=123
python3 -B - "$stage" "$disk" <<'PY'
import errno
import json
from pathlib import Path
import subprocess
import sys
import time

root, pin = Path(sys.argv[1]), sys.argv[2]


def run(app, cases):
    log = root / (app + '.jsonl')
    cmd = ['./dimension', 'vessel-launch', '--transcript', log, '--sha256', pin, root / 'time.img']
    expected = []
    for sample, args, code, output in cases:
        if sample is not None:
            cmd.extend(['--env', 'ANOMALOUS_UTC=' + sample])
        for arg in args:
            cmd.extend(['--arg', str(arg)])
        cmd.append(root / (app + '.elf'))
        expected.append((code, output.encode()))
    result = subprocess.run(cmd, stdout=subprocess.PIPE)
    actual, text = [], bytearray()
    for row in map(json.loads, log.read_bytes().splitlines()):
        if row['event'] == 'kernel.console_vessel.write':
            text.extend(bytes.fromhex(row['hex']))
        elif row['event'] == 'kernel.console_vessel.exited':
            actual.append((row['code'], bytes(text)))
            text.clear()
    status = next((code for code, _ in expected if code), 0)
    if (actual != expected or result.returncode != status
            or result.stdout != b''.join(line for _, line in expected)):
        raise SystemExit(f'Expected {expected!r}, received {actual!r}, status {result.returncode}')


low, high = -(1 << 63), (1 << 63) - 1
run('check', [(value, args, 0, '') for value, args in [
    (None, [errno.ENOSYS]), ('-0.000000001', [-1, 999999999]),
    ('+0.5', [0, 500000000]), (str(low), [low, 0]),
    (str(high) + '.9', [high, 900000000]), (str(low) + '.1', [errno.EOVERFLOW]),
    ('1.1234567890', [errno.EINVAL]), ('', [errno.EINVAL])
]])
now, fraction = divmod(time.time_ns(), 10**9)
cases = []
for seconds, nanos in [(now, fraction), (-1, 0), (-31557014167219200, 0), (951782400, 0),
                       (1609459200, 123), (2147483648, 0)]:
    utc = time.gmtime(seconds)
    line = time.strftime('%FT%T', utc) + f'.{nanos:09d}Z ' + time.strftime('%G-W%V-%u\n', utc)
    cases.append((f'{seconds}.{nanos:09d}', [], 0, line))
cases.insert(1, (None, [], 1, 'UTC unavailable\n'))
cases.insert(5, (str(high), [], 2, 'UTC outside calendar range\n'))
run('utc', cases)
print('16 launches passed, including UTC rounding, rejected samples, Linux date comparison and isolation.')
PY
