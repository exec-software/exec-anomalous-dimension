#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
: "${HAG_ROOT:?set HAG_ROOT to an exec-hag checkout}"
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a snapshot-enabled checkout}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/hag registry.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
revision=93c464c6c6256b142bb0cef3bae3f3eb03b63326
git -C "$HAG_ROOT" archive "$revision" -- legacy/hag/{api/api.h,utils/platform.h,driver/driver_interface.h,driver/registry.c} |
    tar -xf - -C "$stage"
project=code/tests/hag/registry
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension cc --host -I "$stage/legacy" -I "$project/include" -c "$stage/legacy/hag/driver/registry.c" -o "$stage/registry.o"
./dimension c++ --host -I "$stage/legacy" "$project/main.cpp" "$stage/registry.o" -o "$stage/host"
cmake -G Ninja -S "$project" -B "$stage/target" --toolchain "$PWD/code/kit/anomalous.cmake" \
    -DHAG_LEGACY="$stage/legacy" -DCMAKE_BUILD_TYPE=Debug
cmake --build "$stage/target" --parallel 2
app="$stage/target/hag-registry.elf"
nm -P "$app" > "$stage/symbols"
for symbol in _Z4mainv hagDriverRegister hagDriverGetAll hagDriverFind anomalous_standard_input; do
    grep -q "^$symbol T " "$stage/symbols"
done
grep -q '^hagProbes B ' "$stage/symbols"
address=$(awk '$1 == "hagDriverFind" {print $3}' "$stage/symbols")
./dimension vessel-addr2line "$app" "$address" > "$stage/site"
grep -Eq '/registry[.]c:[1-9][0-9]*' "$stage/site"
disk="$stage/registry.img"
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NIL_SDK NILCC
printf '\x80\0\x02\x10\x86\x15' > "$stage/AMD"
python3 -B code/tests/hag/capture.py > "$stage/Intel"
printf '\xbf\0\x34\x12\0\0' > "$stage/fallback"
selections=()
for device in AMD Intel fallback AMD; do
    "$stage/host" < "$stage/$device" > "$stage/out"
    printf 'HAG registry selected %s\n' "$device" | cmp - "$stage/out"
    cat "$stage/out" >> "$stage/expected"
    selections+=(--input "$stage/$device" "$app")
done
./dimension vessel-launch --sha256 "$pin" "$disk" "${selections[@]}" > "$stage/actual"
cmp "$stage/expected" "$stage/actual"
cat "$stage/actual"
head -c 5 "$stage/AMD" > "$stage/short"
cat "$stage/AMD" "$stage/Intel" > "$stage/long"
printf '\x7f\0\x02\x10\x86\x15' > "$stage/minor"
printf '\x80\0\xff\xff\0\0' > "$stage/vendor"
: > "$stage/empty"
# Verify each refusal independently so one failure cannot mask another.
for sample in short long minor vendor empty absent; do
    inputs=(--input "$stage/$sample")
    if [[ $sample == absent ]]; then inputs=(); fi
    result=0
    ./dimension vessel-launch --sha256 "$pin" "$disk" "${inputs[@]}" "$app" > "$stage/out" || result=$?
    [[ $result == 2 && ! -s $stage/out ]]
done
echo 'The original HAG registry matched hosted selection and declined six invalid or absent inputs.'
mv -fT "$app.debug" build/hag-registry.elf.debug
mv -fT "$app" build/hag-registry.elf
