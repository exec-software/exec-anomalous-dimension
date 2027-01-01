#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-writable.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/writable streams.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
src=code/tests/writable
./dimension cc --host -std=c23 "${strict[@]}" -c "$src/main.c" -o "$stage/main.o"
./dimension c++ --host -std=c++23 "${strict[@]}" "$src/scratch.cpp" "$stage/main.o" -o "$stage/host"
app=$stage/report.elf
./dimension cc --make --expanded --startup --writable --main report "${strict[@]}" \
    "$src/main.c" "$src/scratch.cpp" -o "$app"
cp "$app" "$stage/saved"
refuse() {
    local diagnostic=$1
    shift
    if "$@" > "$stage/error" 2>&1; then
        echo "Unexpected success: $*" >&2
        exit 1
    fi
    grep -Fq -- "$diagnostic" "$stage/error"
    cmp "$app" "$stage/saved"
}
./dimension cc -c code/examples/hello.c -o "$stage/hello.o"
link=(./dimension vessel-link --main-void -o "$app" "$stage/hello.o")
refuse '--writable requires' "${link[@]}" --writable --expanded
refuse '--writable requires' "${link[@]}" --writable --startup --large
refuse 'duplicate --writable' "${link[@]}" --startup --expanded --writable --writable
refuse 'compile one source without link options' ./dimension cc --make --writable -c \
    code/examples/hello.c -o "$stage/no.o"
for binding in local globl; do
    printf '.%s __dimension_writable_v1\n.set __dimension_writable_v1,1\n.section .note.GNU-stack,"",@progbits\n' "$binding" |
        as --64 -o "$stage/marker.o"
    refuse 'reserved writable marker' "${link[@]}" --startup --expanded "$stage/marker.o"
done
pin=
if [[ ${1:-} != --link-only ]]; then
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"
    pin=$(./dimension vessel-loader -o "$stage/disk.img" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
fi
unset ANOMALOUS_ROOT NILCC NIL_SDK

python3 -B - "$stage" "$pin" <<'PY'
import json
from pathlib import Path
import struct
import subprocess
import sys

stage, pin = Path(sys.argv[1]), sys.argv[2]
name = 'report.bin'
first = bytes(range(256)) + bytes(114) + b'\xa5!'
second = first[:256] + b'page 007\n' + first[265:] + b'tail'
second += bytes((i * 37 + 11) % 256 for i in range(4095 - len(second))) + b'!'
reference = {}
for mode, image in [('create', first), ('update', second), ('truncate', b'')]:
    host = subprocess.run([stage / 'host', mode], cwd=stage, stdout=subprocess.PIPE)
    if host.returncode or (stage / name).read_bytes() != image:
        raise SystemExit(f'Unexpected Linux {mode} result, exit {host.returncode}')
    reference[mode] = (host.stdout, image)
print('The C report and four concurrent C++ scratch streams passed on Linux.')
if not pin:
    sys.exit(0)

app = stage / 'report.elf'
command = ['./dimension', 'vessel-launch', '--sha256', pin, stage / 'disk.img']
prior = b'previous host output'
snapshot = stage / 'read only'
snapshot.write_bytes(b'Read only')


def launch(mode, output, *, seed=None, following=(), status=0, stdout=b''):
    output.write_bytes(prior)
    args = ['--arg', mode, '--output', name, output]
    if seed:
        args.extend(['--file', name, seed])
    guest = subprocess.run([*command, *args, app, *following], capture_output=True)
    if guest.returncode != status or guest.stdout != stdout:
        raise SystemExit(f'Unexpected guest {mode} result, exit {guest.returncode}, '
                         f'{guest.stdout!r} {guest.stderr!r}')
    if status == 125 and b'missing file output' not in guest.stderr:
        raise SystemExit(f'Expected missing output after _Exit, got {guest.stderr!r}')
    if output.read_bytes() != (prior if status else reference[mode][1]):
        raise SystemExit(f'Unexpected host destination after {mode} with status {status}')


# The first task has permission to write. The next task in that boot can
# only read, even though the program and the name are identical.
created, updated = stage / 'first file', stage / 'second file'
launch('create', created, following=['--arg', 'readonly', '--file', name, snapshot, app],
       stdout=reference['create'][0] + b'read-only\n')
launch('update', updated, seed=created, stdout=reference['update'][0])
dest = stage / 'destination'
launch('truncate', dest, seed=updated, stdout=reference['truncate'][0])
if (created.read_bytes(), updated.read_bytes(), snapshot.read_bytes()) != (first, second, b'Read only'):
    raise SystemExit('Launch changed a read-only source')
print('Guest output matched Linux at 372, 4096 and zero bytes, including writes from exit handlers.')

launch('fail', dest, status=42)
launch('missing', dest, status=74)
launch('early', dest, status=125)
launch('truncate', dest, following=['--arg', 'bad', app], status=2, stdout=reference['truncate'][0])
print('Failed tasks, absent output, _Exit and a later failed task preserved the host file.')

# Exercise the guest parser independently of the launcher's preflight.
# Use the same valid program, arguments and disk for every occurrence.
sys.path.insert(0, 'code/kit')
from vessel_loader import session, stage_disk


def frame(output, flags=1, seed=None):
    header = struct.pack('<4sHHHH', b'DMS1', 1, 0, int(seed is not None), flags)
    files = b'' if seed is None else b'report.bin\0' + struct.pack('<I', len(seed)) + seed
    return header + b'truncate\0' + files + output


path = b'report.bin\0'
payloads = [frame(path, flags=3), frame(b'input\0'), frame(b'x' * 256 + b'\0'),
            frame(path[:-1]), frame(b'\0'), frame(path + path), frame(path, seed=bytes(4097)),
            frame(path)]
stage_disk(stage, stage / 'disk.img', pin)
result, log = session(stage, [app.read_bytes()] * len(payloads), payloads)
codes = [r['code'] for r in map(json.loads, log.splitlines()) if r['event'] == 'kernel.console_vessel.exited']
if codes != [126] * 7 + [0] or result != (b'empty\nDMO1=0000', 126):
    raise SystemExit(f'Unexpected writable startup results {codes} and {result!r}')
print('Seven malformed output grants were rejected before main. The next task wrote an empty file.')
PY
