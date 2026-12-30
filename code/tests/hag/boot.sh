#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Exact, opt-in test profile. No production kernel or checkout is edited.
set -euo pipefail
export LC_ALL=C CARGO_INCREMENTAL=0 CARGO_PROFILE_DEV_DEBUG=0
cd "$(dirname "$0")/../../.."
root=$PWD
files=$root/code/tests/hag
host=$(cd "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an OS checkout}" && pwd -P)
runtime=$(cd "${ANOMALOUS_RUNTIME:-$host/runtime}" && pwd -P)
revision=21f7364c37c3aa5a5b96e923077e9cf14d75ec51
mkdir -p build
stage=$(mktemp -d "$root/build/hag-vessel.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
git -C "$host" archive "$revision" | tar -xf - -C "$stage"
ln -s "$runtime" "$stage/runtime"
ANOMALOUS_ROOT="$stage" ./code/tests/hag.sh
cd "$stage"
patch --batch --forward --fuzz=0 -p1 < "$files/vessel.patch"
mkdir -p build
cp "$root/build/hag-info.elf" build/original.elf

# Negative control. Change one printable byte without changing lengths,
# grants, exit status, or the independent expectations in the kernel.
python3 - <<'PY'
from pathlib import Path
image = Path("build/original.elf").read_bytes()
title = b"Hag Device Enumeration Tool v"
if image.count(title) != 1:
    raise SystemExit("Expected one HAG version string")
Path("build/hag-info.elf").write_bytes(image.replace(title, title[:-1] + b"X"))
PY

boot_hag() {
    local name=$1 expected=$2 status=0
    local -a trace=()
    if [[ $name == accepted ]]; then
        trace=(-d exec,nochain -dfilter 0x600000001000+0x2000 -D build/hag.trace)
    fi
    HAG_INFO_SHA256=$(sha256sum build/hag-info.elf | cut -d' ' -f1)
    export HAG_INFO_SHA256
    cargo xtask ny-vessel-image
    timeout 75 qemu-system-x86_64 -machine q35 -accel tcg -m 96M \
        -drive format=raw,file=build/ny-vessel-test.img,snapshot=on \
        -nic none -no-reboot -display none -monitor none -serial stdio \
        -device isa-debug-exit,iobase=0xf4,iosize=0x04 "${trace[@]}" > "build/$name.log" || status=$?
    if [[ $status != "$expected" ]]; then
        tail -n 12 "build/$name.log" >&2
        echo "HAG $name image exited QEMU with status $status, expected $expected" >&2
        exit 1
    fi
}

boot_hag rejected 35
cp build/ny-vessel/vessel_rx.bin build/rejected.bin
mv build/original.elf build/hag-info.elf
boot_hag accepted 33
python3 -B "$files/verify.py" build
cmp build/hag-info.elf "$root/build/hag-info.elf"
cp build/ny-vessel-test.img "$root/build/hag-info.img"
cp build/accepted.log "$root/build/qemu_hag_info.log"
cp build/rejected.log "$root/build/qemu_hag_info_rejected.log"
cp build/hag-info.json "$root/build/hag-info.json"
