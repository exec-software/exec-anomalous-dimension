#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
export NIL_SDK
NIL_SDK=$(realpath -e "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}")
if [[ -n ${ANOMALOUS_ROOT:-} ]]; then
    ANOMALOUS_ROOT=$(realpath -e "$ANOMALOUS_ROOT")
    export ANOMALOUS_ROOT
fi
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
mkdir -p build
stage=$(mktemp -d "$PWD/build/debug proof.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cp -R code/examples/count "$stage/user project"

refuse_lookup() {
    if ./dimension vessel-addr2line "$@" > "$stage/out" 2> "$stage/error"; then
        echo "Unexpected address lookup success for $*" >&2
        exit 1
    fi
    [[ ! -s $stage/out && -s $stage/error ]]
}

for config in Debug RelWithDebInfo; do
    build="$stage/$config"
    cmake -G Ninja -S "$stage/user project" -B "$build" --toolchain "$PWD/code/kit/anomalous.cmake" \
        -DCMAKE_BUILD_TYPE="$config"
    cmake --build "$build" --parallel 2
    elf="$build/count.elf"
    readelf -SW "$elf.debug" > "$stage/sections"
    grep -q ' \.debug_info ' "$stage/sections"
    grep -q ' \.debug_line ' "$stage/sections"
    readelf -SW "$elf" > "$stage/sections"
    grep -q '^There are 8 section headers' "$stage/sections"
    readelf -lW "$elf" > "$stage/segments"
    [[ $(grep -c '^  LOAD ' "$stage/segments") == 2 ]]
    if grep -q ' \.debug_' "$stage/sections"; then exit 1; fi
    objcopy --remove-section='.debug_*' "$elf.debug" "$stage/from-debug.elf"
    cmp "$elf" "$stage/from-debug.elf"

    # Obtain the actual addresses from the guest, including the C function
    # pulled from an archive and the freestanding C++ main.
    nm -P "$elf" > "$stage/symbols"
    block=$(awk '$1 == "count_block" && $2 == "T" { print $3 }' "$stage/symbols")
    main=$(awk '$1 == "_Z4mainv" && $2 == "T" { print $3 }' "$stage/symbols")
    [[ -n $block && -n $main ]]
    ./dimension vessel-addr2line "$elf" "$block" "$main" > "$stage/locations"
    addr2line -f -C -e "$elf.debug" "$block" "$main" > "$stage/reference"
    cmp "$stage/reference" "$stage/locations"
    grep -Fxq count_block "$stage/locations"
    grep -Eq '^main(\(\))?$' "$stage/locations"
    grep -Eq '/counter\.c:[1-9][0-9]*' "$stage/locations"
    grep -Eq '/main\.cpp:[1-9][0-9]*' "$stage/locations"
    refuse_lookup "$elf" --help
    refuse_lookup "$elf" '@not-an-address'
    echo "$config resolved both the archived C function and the C++ entry."
done

# A real unresolved import must leave both previously published files intact.
cp "$elf.debug" "$stage/saved.debug"
if ./dimension vessel-link --main-void -o "$elf" "$build/CMakeFiles/count.dir/main.cpp.obj" \
        > "$stage/error" 2>&1; then exit 1; fi
grep -q count_block "$stage/error"
cmp "$elf" "$stage/from-debug.elf"
cmp "$elf.debug" "$stage/saved.debug"

# Debug metadata must never be allowed to hide allocated sections.
echo 'int main(void) { return 0; }' > "$stage/plain.c"
./dimension cc -c "$stage/plain.c" -o "$stage/plain.o"
printf 'x' > "$stage/payload"
objcopy --add-section ".debug_info=$stage/payload" --set-section-flags .debug_info=alloc,readonly \
    "$stage/plain.o" "$stage/allocated.o"
if ./dimension vessel-link --main-void -o "$elf" "$stage/allocated.o" > "$stage/error" 2>&1; then exit 1; fi
grep -q '[.]debug_info' "$stage/error"
cmp "$elf" "$stage/from-debug.elf"
cmp "$elf.debug" "$stage/saved.debug"

# Even a change outside the loadable segments invalidates the pairing.
printf '\1' >> "$elf"
refuse_lookup "$elf" "$block" "$main"
cp "$stage/from-debug.elf" "$elf"
mv "$elf.debug" "$stage/elsewhere.debug"
refuse_lookup "$elf" "$main"

./dimension vessel-link --main-void -o "$stage/plain.elf" "$stage/plain.o"
[[ -x $stage/plain.elf && ! -e $stage/plain.elf.debug ]]
echo 'Exact stripping, failed-link preservation, missing and mismatched symbols and a plain link passed.'
