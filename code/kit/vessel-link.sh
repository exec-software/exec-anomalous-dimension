#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Build a link-time artifact. Admission remains a separate OS operation.
set -euo pipefail
fail() { printf 'dimension vessel-link: %s\n' "$*" >&2; exit 1; }
root=$(cd "$(dirname "$0")/../.." && pwd -P)
sdk=$1; shift
[[ $# -ge 3 && $1 == -o && $2 == *.elf ]] || fail 'expected -o OUTPUT.elf INPUT.o [INPUT.o ...]'
output=$2; shift 2
[[ ! -e $output || -f $output ]] || fail "expected a file: $output"
objects=()
for input in "$@"; do
    [[ $input == *.o && -f $input ]] || fail "expected an object file: $input"
    [[ $input == /* ]] || input=$PWD/$input
    objects+=("$input")
done
[[ -n ${ANOMALOUS_ROOT:-} ]] || fail 'set ANOMALOUS_ROOT to a trusted Anomalous checkout'
vessel=$ANOMALOUS_ROOT/vessels/ny-vessel
if [[ ! -d $vessel ]]; then vessel=$ANOMALOUS_ROOT/vessels/anomalous-ny-vessel; fi
[[ -f $vessel/entry.S && -f $vessel/vessel.ld ]] || fail 'initialize the Ny vessel sources in ANOMALOUS_ROOT'
runtime=$sdk/nillib/native/libnilruntime_freestanding.a
if [[ ! -f $runtime ]]; then runtime=$sdk/libnilruntime_freestanding.a; fi
[[ -x $sdk/nilcompiler && -x $sdk/nilassembler && -f $runtime ]] || fail 'an LLVM NIL SDK with the freestanding archive is required'
# A failed compiler, missing import or rejected layout leaves the old ELF intact.
work=$(mktemp -d -- "$(dirname -- "$output")/.vessel-link.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
"$sdk/nilcompiler" -q --no-bundle --no-stdlib -o "$work/entry.nil" "$root/code/kit/entry.ny"
"$sdk/nilassembler" --unmanaged --freestanding --no-red-zone --code-model large \
    -o "$work/ny.o" "$work/entry.nil" >/dev/null
as --64 --fatal-warnings -o "$work/entry.o" "$vessel/entry.S"
NIL_SDK="$sdk" "$root/dimension" cc -c "$root/code/kit/freestanding/string.c" -o "$work/string.o"
ar rcs "$work/string.a" "$work/string.o"
# Match the OS linker and script, including the two-page RX budget and
# rejection of initialized writable data, TLS, constructors and dynamic imports.
ld --build-id=none --fatal-warnings --no-undefined --orphan-handling=error \
    -nostdlib -static -z max-page-size=0x1000 -T "$vessel/vessel.ld" -o "$work/vessel.elf" \
    "$work/entry.o" "$work/ny.o" "${objects[@]}" "$work/string.a" "$runtime"
mv -fT -- "$work/vessel.elf" "$output"
