#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
mkdir -p build
work=$(mktemp -d "$PWD/build/test-persistence.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
directory="$work/host state"
mkdir -m 700 "$directory"
snapshot="$directory/settings.bin"
lock="$directory/settings.lock"
./dimension build code/tests/persistence.ny "$work/test.nil" anomalous.settings >/dev/null
run_store() {
    "$sdk/nilinterpreter" --no-ai --strict-bounds "$work/test.nil" -- "$1" "$directory"
}

mkdir -m 700 "$work/portable"
"$sdk/nilinterpreter" --no-ai --strict-bounds "$work/test.nil" -- portable-write "$work/portable"
echo 'Portable settings refused embedded NUL without changing the version or snapshot'

# Each run starts a new process. Reading an absent store cannot initialize it.
run_store reject
[[ ! -e $snapshot && ! -e $lock ]]
run_store create
[[ $(stat -c %a "$snapshot") == 600 && $(stat -c %a "$lock") == 600 ]]
cp -p "$snapshot" "$work/saved"
run_store verify
cmp "$snapshot" "$work/saved"
if command -v flock >/dev/null; then
    (flock -xn 9 && run_store reject) 9<>"$lock"
fi
for operation in changed stale-read preflight; do
    run_store "$operation"
    run_store reject
    [[ $(cat "$snapshot") == unexpected ]]
    cp -p "$work/saved" "$snapshot"
done

# Never reset or normalize damaged data on startup, even under a valid lock.
printf 'X' | dd of="$snapshot" bs=1 seek=10 conv=notrunc status=none
cp "$snapshot" "$work/damaged"
run_store reject
cmp "$snapshot" "$work/damaged"
head -c 80 "$work/saved" >"$snapshot"
run_store reject
truncate -s 262145 "$snapshot"
run_store reject
# Wrong format version, even with a matching content checksum.
printf 'ADKS2\0' >"$work/body"
cat "$work/body" >"$snapshot"
sha256sum "$work/body" | cut -c1-64 | tr -d '\n' >>"$snapshot"
run_store reject

rm "$snapshot"
ln -s "$work/saved" "$snapshot"
run_store reject
[[ -L $snapshot ]]
rm "$snapshot"
run_store reject
cp -p "$work/saved" "$snapshot"
chmod 644 "$snapshot"
run_store reject
chmod 600 "$snapshot"
chmod 755 "$directory"
run_store reject
chmod 700 "$directory"
run_store verify
cmp "$snapshot" "$work/saved"
echo 'Durable settings passed restart, exclusion, conflict, recovery and corruption checks'
