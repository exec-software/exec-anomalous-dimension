#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an assembled OS with the console loader}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc-loader.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
export TMPDIR="$stage"

digest() {
    sha256sum < "$1" | cut -d' ' -f1
}

refuse() {
    local label=$1 status=0
    shift
    "$@" > "$stage/stdout" 2> "$stage/stderr" || status=$?
    if [[ $status != 125 || -s $stage/stdout || ! -s $stage/stderr ]]; then
        cat "$stage/stderr" >&2
        echo "$label did not fail cleanly. Got status $status." >&2
        exit 1
    fi
    echo "$label refused."
}

strict=(-c -Wall -Wextra -Werror -pedantic-errors)
./dimension cc "${strict[@]}" code/examples/hello.c -o "$stage/hello.o"
./dimension vessel-link --main-void -o "$stage/hello.elf" "$stage/hello.o"
printf 'Hello from Anomalous Dimension!\n' > "$stage/hello.txt"
# The same RX bytes can belong to distinct approved files. Exercise the
# maximum delivery length without changing any loadable segment.
[[ $(wc -c < "$stage/hello.elf") -lt 65536 ]]
cp "$stage/hello.elf" "$stage/padded.elf"
truncate -s 65536 "$stage/padded.elf"
cp "$stage/hello.txt" "$stage/padded.txt"
./dimension cc "${strict[@]}" code/examples/storage.c -o "$stage/storage.o"
./dimension vessel-link -o "$stage/storage.elf" "$stage/storage.o"
: > "$stage/storage.txt"
./dimension c++ "${strict[@]}" code/examples/vessel.cpp -o "$stage/vessel.o"
./dimension vessel-link -o "$stage/vessel.elf" "$stage/vessel.o"
printf 'Hello from C++' > "$stage/vessel.txt"
./dimension cc "${strict[@]}" code/tests/console/limits.c -o "$stage/limits.o"
./dimension vessel-link --main limits -o "$stage/limits.elf" "$stage/limits.o"
{
    printf '%02d\t"\\\xce\xbb\n' {0..13}
    printf '%0510d\n' 7
} > "$stage/limits.txt"

./dimension cc "${strict[@]}" code/examples/readings.c -o "$stage/readings.o"
./dimension vessel-link --main-void -o "$stage/readings.elf" "$stage/readings.o"
printf 'Total = 42\n' > "$stage/readings.txt"

ordinary=(hello storage vessel readings)
if [[ -n ${HAG_ROOT:-} ]]; then
    # The HAG test publishes a pair of files under its own kit root. Give
    # it a private root so a parallel standalone build cannot replace them.
    mkdir -p "$stage/code/tests"
    cp dimension "$stage/"
    cp -R code/{kit,anomalous.rite} "$stage/code/"
    cp -R code/tests/{hag,hag.sh} "$stage/code/tests/"
    NIL_SDK=$(realpath "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}") \
        ANOMALOUS_ROOT=$(realpath "$ANOMALOUS_ROOT") HAG_ROOT=$(realpath "$HAG_ROOT") \
        "$stage/code/tests/hag.sh"
    mv "$stage/build/"hag-info.{elf,txt} "$stage/"
    ordinary+=(hag-info)
fi

programs=()
approvals=()
for name in "${ordinary[@]}" limits padded; do
    program="$stage/$name.elf"
    programs+=("$program")
    approvals+=(--sha256 "$(digest "$program")" "$program")
done
disk="$stage/console.img"
./dimension vessel-loader -o "$disk" "${approvals[@]}" > "$stage/receipt"
pin=$(digest "$disk")
printf '%s\n' "$pin" | cmp - "$stage/receipt"

# The disk must contain each approval and none of the executable segments.
# Flip only a byte of ELF padding before the first RX segment. The guest
# code remains identical, but the complete file is no longer approved.
python3 -B - "$disk" "${programs[@]}" <<'PY'
from hashlib import sha256
from pathlib import Path
import struct
import sys

disk = Path(sys.argv[1]).read_bytes()
for name in sys.argv[2:]:
    path = Path(name)
    data = path.read_bytes()
    table, = struct.unpack_from('<Q', data, 32)
    stride, count = struct.unpack_from('<HH', data, 54)
    kind, flags, offset, _, _, size = struct.unpack_from('<IIQQQQ', data, table)
    if (kind, flags, offset) != (1, 5, 4096) or not 1 <= size <= 8192:
        raise SystemExit(f'Unexpected RX layout in {path.name}')
    approval = sha256(data).digest() + struct.pack('<Q', len(data))
    if approval not in disk or data[offset:offset + size] in disk:
        raise SystemExit(f'Expected only an approval for {path.name}')
    if path.name == 'hello.elf':
        if table + count * stride >= offset or data[offset - 1] != 0:
            raise SystemExit('Expected padding before the first executable byte')
        path.with_name('changed.elf').write_bytes(data[:offset - 1] + b'\x01' + data[offset:])
PY

refuse 'Wrong ELF digest' ./dimension vessel-loader -o "$disk" \
    --sha256 "$(digest "$stage/storage.elf")" "$stage/hello.elf"
[[ $(digest "$disk") == "$pin" ]] || { echo 'Failed build changed the disk.' >&2; exit 1; }

unset ANOMALOUS_ROOT NIL_SDK NILCC HAG_ROOT
report="$stage/session.jsonl"
launcher=(./dimension vessel-launch --transcript "$report" --sha256)
launch=("${launcher[@]}" "$pin" "$disk")
batch() {
    local expected=$1 name status=0
    local -a files=()
    shift
    : > "$stage/expected"
    for name in "$@"; do
        files+=("$stage/$name.elf")
        cat "$stage/$name.txt" >> "$stage/expected"
    done
    "${launch[@]}" "${files[@]}" > "$stage/stdout" 2> "$stage/stderr" || status=$?
    if [[ $status != "$expected" ]] || ! cmp "$stage/expected" "$stage/stdout"; then
        cat "$stage/stderr" >&2
        echo "Batch $* expected status $expected, got $status." >&2
        exit 1
    fi
    # Check the published evidence independently of the shell's 8-bit
    # status and of stdout, which cannot distinguish the two hello files.
    python3 -B - "$report" "${files[@]}" <<'PY'
from hashlib import sha256
import json
from pathlib import Path
import sys

fields = {
    'kernel.console_loader.request': ('index',),
    'kernel.console_loader.accepted': ('index', 'input_bytes', 'sha256'),
    'kernel.console_vessel.exited': ('code',),
    'kernel.ny_vessel.released': (),
    'kernel.console_loader.passed': ('terminal',),
}
actual = []
for line in Path(sys.argv[1]).read_bytes().splitlines():
    row = json.loads(line)
    kind = row['event']
    if kind in fields:
        actual.append((kind, *(row[key] for key in fields[kind])))
expected = []
for index, name in enumerate(sys.argv[2:], 1):
    path = Path(name)
    data = path.read_bytes()
    expected.extend([
        ('kernel.console_loader.request', index),
        ('kernel.console_loader.accepted', index, len(data), sha256(data).hexdigest()),
        ('kernel.console_vessel.exited', -37 if path.name == 'limits.elf' else 0),
        ('kernel.ny_vessel.released',),
    ])
expected.append(('kernel.console_loader.passed', True))
if actual != expected:
    raise SystemExit('Saved transcript changed the launch order, source identity or signed exit')
PY
    echo "Offline batch passed for $*."
}

batch 0 "${ordinary[@]}"
batch 219 vessel readings storage limits padded readings vessel hello
cp "$report" "$stage/approved.jsonl"
refuse_launch() {
    refuse "$@"
    cmp "$stage/approved.jsonl" "$report"
}
refuse_launch 'Wrong disk digest' "${launcher[@]}" \
    "$(digest "$stage/hello.elf")" "$disk" "$stage/hello.elf"
nine=()
for _ in {1..9}; do nine+=("$stage/hello.elf"); done
refuse_launch 'Ninth launch' "${launch[@]}" "${nine[@]}"
refuse_launch 'Changed second file' "${launch[@]}" "$stage/vessel.elf" "$stage/changed.elf"
grep -Fq 'console_loader_unapproved' "$stage/stderr" || { cat "$stage/stderr" >&2; exit 1; }
[[ $(digest "$disk") == "$pin" ]] || { echo 'Launch changed the approved disk.' >&2; exit 1; }
