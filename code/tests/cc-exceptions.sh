#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-exceptions.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/C++ exceptions.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/exceptions
strict=(-Os -Wall -Wextra -Werror -pedantic-errors -ffunction-sections -fdata-sections)
for target in host guest; do
    cc=(--unwind-tables --x87-sse2)
    cxx=(--exceptions --x87-sse2)
    if [[ $target == host ]]; then
        cc=(--host -funwind-tables)
        cxx=(--host)
    fi
    ./dimension cc "${cc[@]}" -std=c11 "${strict[@]}" -c "$src/bridge.c" -o "$stage/$target-c.o"
    for unit in main library; do
        ./dimension c++ "${cxx[@]}" -std=c++23 "${strict[@]}" -c "$src/$unit.cpp" -o "$stage/$target-$unit.o"
    done
    ar rcs "$stage/$target.a" "$stage/$target-library.o" "$stage/$target-c.o"
done
./dimension c++ --host "$stage/host-main.o" "$stage/host.a" -o "$stage/reference"
readelf --debug-dump=frames "$stage/guest-c.o" > "$stage/frames"
grep -q 'of the .eh_frame section' "$stage/frames"
grep -q ' FDE ' "$stage/frames"
nm -u "$stage/guest-main.o" "$stage/guest-library.o" > "$stage/imports"
for symbol in __cxa_throw __cxa_rethrow __cxa_bad_cast __cxa_bad_typeid __cxa_guard_abort \
              __gxx_personality_v0 _Unwind_Resume; do
    grep -q " U $symbol$" "$stage/imports"
done
app=$stage/exceptions.elf
./dimension vessel-link --expanded --main-void -o "$app" "$stage/guest-main.o" "$stage/guest.a"
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"
if grep -aFq "$PWD/code/kit/llvm" "$app"; then echo 'SDK path embedded in guest' >&2; exit 1; fi
pin=
if [[ ${1:-} != --link-only ]]; then
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"
    pin=$(./dimension vessel-loader -o "$stage/disk.img" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
fi
unset ANOMALOUS_ROOT NILCC NIL_SDK
python3 -B - "$stage" "$pin" <<'PY'
import json
from pathlib import Path
import resource
import signal
import subprocess
import sys

stage, pin = Path(sys.argv[1]), sys.argv[2]
app = stage / 'exceptions.elf'
resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
normal = subprocess.run([stage / 'reference'], input=b'', stdout=subprocess.PIPE, check=True)
print(normal.stdout.decode(), end='')
for name, mode in [('main', b'm'), ('noexcept', b'n')]:
    (stage / name).write_bytes(mode)
    failed = subprocess.run([stage / 'reference'], input=mode, capture_output=True)
    if failed.returncode != -signal.SIGABRT or failed.stdout:
        raise SystemExit(f'Expected Linux termination from {name}, got {failed!r}')
if not pin:
    print('Linux exception checks and freestanding archive link passed.')
    sys.exit(0)

# Keep each failure and its recovery on one boot. Limiting each COM1 batch
# to three copies of the expanded ELF leaves time for a busy QEMU host.
ok, terminated = (0, normal.stdout), (70, b'C++ vessel terminated')
for name, prefix, expected in [('main', [app], [ok, terminated, ok]), ('noexcept', [], [terminated, ok])]:
    log = stage / f'{name}.jsonl'
    result = subprocess.run(['./dimension', 'vessel-launch', '--transcript', log, '--sha256', pin,
                             stage / 'disk.img', *prefix, '--input', stage / name, app, app],
                            stdout=subprocess.PIPE)
    if not log.is_file():
        raise SystemExit(f'Exception session {name} ended without a transcript (status {result.returncode})')
    actual, output = [], bytearray()
    for row in map(json.loads, log.read_bytes().splitlines()):
        if row['event'] == 'kernel.console_vessel.write':
            output.extend(bytes.fromhex(row['hex']))
        elif row['event'] == 'kernel.console_vessel.exited':
            actual.append((row['code'], bytes(output)))
            output.clear()
    if result.returncode != 70 or actual != expected or result.stdout != b''.join(data for _, data in expected):
        raise SystemExit(f'Unexpected {name} results {actual!r}, expected {expected!r}')
print('C and C++ unwinding matched Linux. Each termination allowed a fresh successful run.')
PY
