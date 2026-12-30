#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-startup.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/launch inputs.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
src=code/tests/startup
./dimension cc --host -std=c23 "${strict[@]}" -DANOMALOUS_STARTUP=1 -Dgetenv=task_getenv \
    code/kit/freestanding/startup.c "$src/parser.c" -o "$stage/parser"
"$stage/parser"
./dimension cc --host -std=c23 "${strict[@]}" -c "$src/delta.c" -o "$stage/delta.o"
./dimension c++ --host -std=c++23 "${strict[@]}" "$src/main.cpp" "$stage/delta.o" -o "$stage/host"
./dimension c++ --make --startup --large --main delta "${strict[@]}" \
    "$src/main.cpp" "$src/delta.c" -o "$stage/delta.elf"
./dimension cc --make code/examples/count/{main.cpp,counter.c} -o "$stage/raw.elf"
# Check the marker before publication, including a local symbol of the
# same name. A raw program must never opt itself into argument decoding.
cp "$stage/delta.elf" "$stage/saved"
refuse() {
    if "$@" > "$stage/error" 2>&1; then echo "Unexpected success: $*" >&2; exit 1; fi
    test -s "$stage/error"
    cmp "$stage/delta.elf" "$stage/saved"
}
./dimension cc -c code/examples/hello.c -o "$stage/main.o"
link=(./dimension vessel-link -o "$stage/delta.elf" "$stage/main.o")
refuse "${link[@]}" --startup
refuse "${link[@]}" --main-void --startup --startup
refuse ./dimension cc --make --startup -c code/examples/hello.c -o "$stage/no.o"
for binding in local globl; do
    printf '.%s __dimension_startup_v1\n.set __dimension_startup_v1,1\n.section .note.GNU-stack,"",@progbits\n' "$binding" |
        as --64 -o "$stage/marker.o"
    refuse "${link[@]}" --main-void "$stage/marker.o"
    grep -q 'reserved startup marker' "$stage/error"
    refuse "${link[@]}" --startup --main-void "$stage/marker.o"
    grep -q 'reserved startup marker' "$stage/error"
done

pin=
if [[ ${1:-} != --link-only ]]; then
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a post-boot loader checkout}"
    approvals=()
    for elf in "$stage"/{delta,raw}.elf; do
        approvals+=(--sha256 "$(sha256sum < "$elf" | cut -c1-64)" "$elf")
    done
    pin=$(./dimension vessel-loader -o "$stage/disk.img" "${approvals[@]}")
fi
unset ANOMALOUS_ROOT NILCC NIL_SDK

python3 -B - "$stage" "$pin" <<'PY'
import json
import os
from pathlib import Path
import subprocess
import sys

stage, pin = Path(sys.argv[1]), sys.argv[2]
app, raw = stage / 'delta.elf', stage / 'raw.elf'
tasks, expected = [], []


def compare(args, env, files, code):
    # Linux sees only this launch's files and environment.
    cwd = stage / str(len(expected))
    cwd.mkdir()
    for arg in args:
        tasks.extend(['--arg', arg])
    for name, value in env.items():
        tasks.extend(['--env', f'{name}={value}'])
    for name, data in files.items():
        path = cwd / name
        path.write_bytes(data)
        tasks.extend(['--input', path] if name == 'input' else ['--file', name, path])
    tasks.append(app)
    host = subprocess.run(['delta', *args], executable=stage / 'host', cwd=cwd, env=env,
                          input=files.get('input', b''), stdout=subprocess.PIPE)
    if host.returncode != code:
        raise SystemExit(f'Unexpected host exit {host.returncode} for {args!r}')
    expected.append((code, host.stdout))


images = {'old image': bytes([0, 255, 9, 50, 0]), 'new': bytes([1, 252, 9, 52])}
names = ['old image', 'new']
compare(['--label', 'image change', *names], {'RUN': 'job=1', 'TOLERANCE': '2'}, images, 1)
compare(['--label', '', 'new', 'new'], {'RUN': ''}, {'new': images['new']}, 0)
compare(names, {}, {}, 2)  # No files survive the previous launches.
compare([], {}, {}, 2)     # No startup data at all.
# Supply a valid DMS1 header as ordinary file bytes to both kinds of program.
header = b'DMS1' + bytes(8)
legacy = stage / 'raw'
legacy.write_bytes(header)
tasks.extend(['--input', legacy, raw])
expected.append((0, b'0 lines, 1 words, 12 bytes\n'))
compare(['-', 'empty'], {'RUN': 'short'}, {'input': b'', 'empty': b''}, 0)
# The envelope uses 12 header bytes, 8 argument bytes and 10 file metadata bytes.
full = header.ljust(65536 - 30, b'X')
compare(['-', 'input'], {}, {'input': full}, 0)
compare(names, {}, images, 1)
if not pin:
    print('Startup and raw programs linked. The hosted binary comparisons passed.')
    sys.exit(0)

# Neither value should leak into a launch which omitted it.
os.environ.update(TOLERANCE='255', RUN='host-only')
report = stage / 'boot.jsonl'
command = ['./dimension', 'vessel-launch', '--transcript', report, '--sha256', pin, stage / 'disk.img']
report.write_bytes(b'previous')
too_big = stage / 'too big'
too_big.write_bytes(full + b'X')
for rejected in (['--arg', 'unused', raw], ['--arg', '-', '--arg', 'input', '--input', too_big, app]):
    result = subprocess.run(command + rejected, capture_output=True)
    if result.returncode != 125 or result.stdout or not result.stderr or report.read_bytes() != b'previous':
        raise SystemExit('Invalid launch did not preserve the previous transcript')

guest = subprocess.run(command + tasks, stdout=subprocess.PIPE)
if guest.returncode != 1 or guest.stdout != b''.join(data for _, data in expected):
    raise SystemExit(f'Guest exit {guest.returncode} or output differs from Linux: {guest.stdout!r}')
actual, sizes = [], []
output = bytearray()
for row in map(json.loads, report.read_bytes().splitlines()):
    if row['event'] == 'kernel.console_vessel.write':
        output.extend(bytes.fromhex(row['hex']))
    elif row['event'] == 'kernel.console_vessel.exited':
        actual.append((row['code'], bytes(output)))
        output.clear()
    elif row['event'] == 'kernel.console_loader.input_ready':
        sizes.append(row['bytes'])
if actual != expected or 65536 not in sizes or len(header) not in sizes:
    raise SystemExit(f'Unexpected task results {actual!r} or snapshot sizes {sizes!r}')
print('Eight launches matched Linux and the legacy raw-input contract, including a full startup snapshot.')

# Send malformed frames through the real recipient-bound transport. The
# entry adapter must refuse them without running main or its exit handler.
sys.path.insert(0, 'code/kit')
from vessel_loader import session, stage_disk

stage_disk(stage, stage / 'disk.img', pin)
payloads = [header[:-1], header + b'x', b'DMS1\1' + bytes(7) + b'no terminator', None]
result, log = session(stage, [app.read_bytes()] * len(payloads), payloads)
codes = [row['code'] for row in map(json.loads, log.splitlines())
         if row['event'] == 'kernel.console_vessel.exited']
if codes != [126, 126, 126, 2] or result != (expected[3][1], 126):
    raise SystemExit('Malformed startup data reached main or interfered with the next launch')
print('Three malformed snapshots were refused before main. The next launch started clean.')
PY
