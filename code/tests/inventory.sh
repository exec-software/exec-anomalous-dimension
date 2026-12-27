#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
mkdir -p build
work=$(mktemp -d "$PWD/build/test-inventory.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

./dimension stage "$work/include" anomalous.inventory >/dev/null
for unit in inventory reactor application desk admission warrant; do
    cmp "code/anomalous.$unit/open.ny" "$work/include/anomalous/$unit.ny"
    cmp "code/anomalous.$unit/dimension.nildata" "$work/include/manifests/anomalous.$unit.nildata"
done
cp code/tests/inventory.ny "$work/client.ny"
"$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" -o "$work/test.nil" "$work/client.ny"

# Run every action in its own process, including the read after withdrawal.
exercise() {
    local root=$1
    shift
    local directory="$root/host state"
    local snapshot="$directory/inventory.bin" lock="$directory/inventory.lock"
    mkdir -p "$directory"
    "$@" reject "$directory"
    [[ ! -e $snapshot && ! -e $lock ]]
    "$@" create "$directory"
    [[ $(stat -c %a "$snapshot") == 600 && $(stat -c %a "$lock") == 600 ]]
    if grep -aFq 'Draft a note' "$snapshot"; then echo 'Stored raw declaration' >&2; exit 1; fi
    cp -p "$snapshot" "$root/saved"
    if [[ $root == "$work/vm" ]]; then
        ./dimension inventory "$directory" test.desk > "$root/listing"
        python3 - "$root/listing" "$snapshot" <<'CHECK'
from hashlib import sha256
from pathlib import Path
import sys
lines = Path(sys.argv[1]).read_bytes().splitlines()
body, saved = Path(sys.argv[2]).read_bytes().rsplit(b"\n", 1)
assert sha256(body).hexdigest().encode() == saved
assert lines[0].split(b"\t") == [b"inventory", b"test.desk", b"1", saved]
assert lines[1:] == [b"package\t" + entry for entry in body.splitlines()[1:]]
assert len(lines) == 3
CHECK
        if ./dimension inventory "$directory" unknown > "$root/wrong" 2> "$root/error"; then exit 1; fi
        [[ ! -s $root/wrong ]]
        grep -Fq 'wrong_scope' "$root/error"
    fi
    "$@" restore "$directory"
    cmp "$snapshot" "$root/saved"
    if command -v flock >/dev/null; then
        (flock -xn 9 && "$@" reject "$directory") 9<>"$lock"
    fi
    chmod 644 "$lock"
    "$@" reject "$directory"
    chmod 600 "$lock"
    chmod 755 "$directory"
    "$@" reject "$directory"
    chmod 700 "$directory"
    chmod 644 "$snapshot"
    "$@" reject "$directory"
    chmod 600 "$snapshot"
    "$@" changed "$directory"
    [[ $(cat "$snapshot") == unexpected ]]
    "$@" reject "$directory"
    cp -p "$root/saved" "$snapshot"
    # Change a valid identifier without changing its length or the saved digest.
    sed -i 's/example[.]studio/example.writer/g' "$snapshot"
    if cmp -s "$snapshot" "$root/saved"; then echo 'Missing Studio metadata' >&2; exit 1; fi
    cp "$snapshot" "$root/damaged"
    "$@" reject "$directory"
    cmp "$snapshot" "$root/damaged"
    # A checksum alone cannot turn duplicate records or a non-canonical
    # version into a valid snapshot. Reject even a well-formed new digest.
    python3 - "$root" <<'CHECK'
from hashlib import sha256
from pathlib import Path
import sys
root = Path(sys.argv[1])
header, studio, tools, _ = (root / "saved").read_bytes().splitlines()
for name, entries in [("duplicate", [studio, studio]), ("wrong-version", [studio.replace(b"\t1\t", b"\t01\t"), tools])]:
    body = b"\n".join([header, *entries])
    (root / name).write_bytes(body + b"\n" + sha256(body).hexdigest().encode())
CHECK
    for fixture in duplicate wrong-version; do
        cp "$root/$fixture" "$snapshot"
        "$@" reject "$directory"
    done
    printf '\0' > "$snapshot"
    "$@" reject "$directory"
    truncate -s 32769 "$snapshot"
    "$@" reject "$directory"
    rm "$snapshot"
    "$@" reject "$directory"
    [[ ! -e $snapshot ]]
    ln -s "$root/saved" "$snapshot"
    "$@" reject "$directory"
    [[ -L $snapshot ]]
    rm "$snapshot"
    cp -p "$root/saved" "$snapshot"
    "$@" replace "$directory"
    "$@" withdraw "$directory"
    "$@" empty "$directory"
}

exercise "$work/vm" "$sdk/nilinterpreter" --no-ai --strict-bounds "$work/test.nil" -- > "$work/vm.out"
grep -Fxq 'empty passed' "$work/vm.out"
echo 'Hosted inventory checks passed'
case ${DIMENSION_INVENTORY_NATIVE:-0} in
    0) exit 0 ;;
    1) ;;
    *) echo 'DIMENSION_INVENTORY_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
"$sdk/nilassembler" -o "$work/test.o" "$work/test.nil"
"$sdk/nillinker" -o "$work/test.native" "$work/test.o"
exercise "$work/native" "$work/test.native" > "$work/native.out"
diff -u "$work/vm.out" "$work/native.out"
cmp "$work/vm/saved" "$work/native/saved"
echo 'Native inventory checks matched the interpreter'
