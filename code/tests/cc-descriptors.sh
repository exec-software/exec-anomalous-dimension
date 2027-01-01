#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-descriptors.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/file descriptors.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
src=code/tests/descriptors
./dimension cc --host -std=c23 "${strict[@]}" -c "$src/main.c" -o "$stage/main.o"
./dimension c++ --host -std=c++23 "${strict[@]}" "$src/append.cpp" "$stage/main.o" -o "$stage/host"
./dimension cc --host -std=c23 "${strict[@]}" "$src/input.c" -o "$stage/reader"
./dimension cc --make --expanded --startup --writable --main descriptors "${strict[@]}" \
    "$src/main.c" "$src/append.cpp" -o "$stage/app.elf"
./dimension cc --make --large "${strict[@]}" "$src/input.c" -o "$stage/input.elf"
approvals=()
for app in "$stage"/{app,input}.elf; do
    nm -u "$app" > "$stage/imports"
    test ! -s "$stage/imports"
    approvals+=(--sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
done
pin=
if [[ ${1:-} != --link-only ]]; then
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"
    pin=$(./dimension vessel-loader -o "$stage/disk.img" "${approvals[@]}")
fi
unset ANOMALOUS_ROOT NIL_SDK NILCC
python3 -B - "$stage" "$pin" <<'PY'
from pathlib import Path
import subprocess
import sys

stage, pin = Path(sys.argv[1]), sys.argv[2]
data = bytes(range(256))
(stage / 'input').write_bytes(data * 256)
(stage / 'source').write_bytes(data)
subprocess.run([stage / 'reader'], cwd=stage, check=True)
subprocess.run([stage / 'host', 'create'], cwd=stage, check=True)
with (stage / 'stdout').open('wb') as out:
    subprocess.run([stage / 'host', 'redirect'], cwd=stage, stdout=out, check=True)
report = (stage / 'report.bin').read_bytes()
redirected = (stage / 'stdout').read_bytes()
if report != data + bytes(3967 - 256) + b'!' + data[:128] or redirected != b'A\0C':
    raise SystemExit('Unexpected Linux descriptor output')
print('Linux descriptor checks passed. Both Anomalous profiles linked without imports.')
if not pin:
    sys.exit(0)
app = stage / 'app.elf'
command = ['./dimension', 'vessel-launch', '--sha256', pin, stage / 'disk.img']
destination = stage / 'result'
readonly = stage / 'seed'
readonly.write_bytes(b'Read only')
for args, expected in [
    (['--input', stage / 'input', stage / 'input.elf',
      '--arg', 'create', '--file', 'source', stage / 'source', '--output', 'report.bin', destination, app,
      '--arg', 'readonly', '--file', 'report.bin', readonly, app], report),
    (['--arg', 'redirect', '--stdout-file', destination, app], redirected),
]:
    run = subprocess.run([*command, *args], stdout=subprocess.PIPE)
    if run.returncode or run.stdout or destination.read_bytes() != expected:
        raise SystemExit(f'Unexpected guest file or status {run.returncode}, stdout {run.stdout!r}')
if readonly.read_bytes() != b'Read only' or (stage / 'source').read_bytes() != data:
    raise SystemExit('Descriptor changed an input snapshot')
print('Guest descriptors matched Linux for raw input, shared cursors, sparse append and binary stdout.')
PY
