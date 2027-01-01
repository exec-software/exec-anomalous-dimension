#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-ostream.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/C++ streams.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/ostream
strict=(-Os -Wall -Wextra -Werror -pedantic-errors -ffunction-sections -fdata-sections)
./dimension c++ --host -std=c++23 "${strict[@]}" "$src/main.cpp" "$src/helper.cpp" -o "$stage/reference"
printf n > "$stage/numeric"
"$stage/reference" </dev/null > "$stage/expected" 2>&1
"$stage/reference" < "$stage/numeric" > "$stage/numbers" 2>&1
./dimension c++ --libstdc++ -std=c++23 "${strict[@]}" -c "$src/main.cpp" -o "$stage/main.o"
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension c++ -std=c++17 "${strict[@]}" -c "$src/helper.cpp" -o "$stage/helper.o"
ar rcs "$stage/helper.a" "$stage/helper.o"
elf=$stage/streams.elf
./dimension vessel-link --expanded --main-void "$stage/main.o" "$stage/helper.a" -o "$elf"
for value in '1.25' 'static_cast<int *>(nullptr)' "L'x'"; do
    printf '#include <iostream>\nvoid test() { std::cout << %s; }\n' "$value" > "$stage/refuse.cpp"
    if ./dimension c++ "${strict[@]}" -c "$stage/refuse.cpp" -o "$stage/no.o" > "$stage/error" 2>&1; then
        echo "Unexpected stream insertion for $value" >&2
        exit 1
    fi
    grep -q 'deleted' "$stage/error"
done
echo 'Mixed GNU and bundled headers linked a shared console stream. Unsupported conversions were rejected.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console checkout}"
pin=$(./dimension vessel-loader -o "$stage/disk.img" --sha256 "$(sha256sum < "$elf" | cut -c1-64)" "$elf")
unset ANOMALOUS_ROOT NIL_SDK NILCC
./dimension vessel-launch --sha256 "$pin" "$stage/disk.img" "$elf" \
    --input "$stage/numeric" "$elf" "$elf" > "$stage/output"
cat "$stage/expected" "$stage/numbers" "$stage/expected" | cmp - "$stage/output"
echo 'Three console runs matched Linux through failure, clear, recovery and close.'
