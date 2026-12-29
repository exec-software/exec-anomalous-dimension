#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Build a link-time artifact. Admission remains a separate OS operation.
set -euo pipefail
fail() { printf 'dimension vessel-link: %s\n' "$*" >&2; exit 1; }
root=$(cd "$(dirname "$0")/../.." && pwd -P)
sdk=$1; shift
entry=()
cxx_entry=
case ${1:-} in
    --main)
        [[ ${2:-} =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,62}$ ]] ||
            fail 'expected --main NAME with a simple program name of up to 63 bytes'
        entry=("-DANOMALOUS_PROGRAM_NAME=\"$2\"")
        cxx_entry=_Z4mainiPPc
        shift 2 ;;
    --main-void) entry=(-DANOMALOUS_MAIN_VOID=1); cxx_entry=_Z4mainv; shift ;;
esac
[[ $# -ge 3 && $1 == -o && $2 == *.elf ]] || fail 'expected -o OUTPUT.elf INPUT.o [INPUT.o|LIBRARY.a ...]'
output=$2; shift 2
[[ ! -e $output || -f $output ]] || fail "expected a file: $output"
objects=()
archives=false
for input in "$@"; do
    [[ -f $input ]] || fail "missing input: $input"
    case $input in
        *.o|*.obj) ;;
        *.a) archives=true ;;
        *) fail "expected an object or static library: $input" ;;
    esac
    [[ $input == /* ]] || input=$PWD/$input
    objects+=("$input")
done
source "$root/code/kit/vessel-profile.sh"
if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
    vessel=$(dimension_vessel_source)
else
    vessel=$root/.execute/toolchain/ny-vessel
    dimension_verify_profile "$vessel"
fi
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
if $archives; then
    # Extract referenced archive members before computing the C library
    # imports. Keep all sections from the selected objects for validation.
    ld -r --fatal-warnings -nostdlib -o "$work/application.o" --start-group "${objects[@]}" --end-group
    objects=("$work/application.o")
fi
if (( ${#entry[@]} )); then
    # Freestanding Clang gives ordinary C++ main the target's Itanium
    # linkage. Compile the same adapter as C++ for the requested signature.
    language=cc
    nm -P -g --defined-only -- "${objects[@]}" > "$work/defined.nm"
    if grep -Eq "^$cxx_entry [TW] " "$work/defined.nm"; then
        if grep -Eq '^main [TW] ' "$work/defined.nm"; then fail 'ambiguous C and C++ entry points'; fi
        language=c++
    fi
    NIL_SDK="$sdk" "$root/dimension" "$language" "${entry[@]}" -c "$root/code/kit/main.c" -o "$work/main.o"
    objects+=("$work/main.o")
fi
NIL_SDK="$sdk" "$root/code/kit/vessel-library.sh" "$work" "$work/entry.o" "$work/ny.o" "${objects[@]}"
# Match the OS linker and script, including the two-page RX budget and
# rejection of initialized writable data, TLS, constructors and dynamic imports.
ld --build-id=none --fatal-warnings --no-undefined --orphan-handling=error "@$work/heap.ldflags" \
    -nostdlib -static -z max-page-size=0x1000 -T "$vessel/vessel.ld" -o "$work/vessel.elf" \
    "$work/entry.o" "$work/ny.o" "${objects[@]}" "$work/libvessel.a" "$runtime"
mv -fT -- "$work/vessel.elf" "$output"
