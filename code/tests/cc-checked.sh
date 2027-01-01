#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only && $1 != --stack-usage ]]; then
    echo 'Usage: cc-checked.sh [--link-only|--stack-usage]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/C++ checked input.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/checked
strict=(-std=c++23 -Os -Wall -Wextra -Werror -pedantic-errors -ffunction-sections -fdata-sections)
target=(--exceptions --x87-sse2 "${strict[@]}")

# Each invalid request is followed by a valid one on the same inventory.
printf 'q9q1a9a2p9p0c9c1z9z2v-v4s-s6d0d3?0q2' > "$stage/input"
./dimension c++ --host "${strict[@]}" -c "$src/library.cpp" -o "$stage/host.o"
ar rcs "$stage/host.a" "$stage/host.o"
./dimension c++ --host "${strict[@]}" "$src/main.cpp" "$stage/host.a" -o "$stage/reference"
"$stage/reference" < "$stage/input" > "$stage/expected"
cmp "$stage/expected" - <<'EXPECTED'
accepted 9 total 205 rejected 9 (bounds 5 length 2 invalid 2)
retained duplicate item and 129 stock reports
EXPECTED
cat "$stage/expected"

# Only the application sees GNU container headers. The archive catches
# logic_error from the caller and throws runtime_error subclasses back.
./dimension c++ --libstdc++ "${target[@]}" -MD -MP -MF "$stage/app.d" -c "$src/main.cpp" -o "$stage/app.o"
for header in stdexcept bits/functexcept.h vector string; do
    grep -Fq "/code/kit/libstdcxx/$header:" "$stage/app.d"
done
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
./dimension c++ "${target[@]}" -MD -MP -MF "$stage/lib.d" -c "$src/library.cpp" -o "$stage/library.o"
grep -Fq '/code/kit/cxx/stdexcept:' "$stage/lib.d"
nm -u "$stage/library.o" > "$stage/imports"
grep -q ' U __cxa_rethrow$' "$stage/imports"
ar rcs "$stage/librequests.a" "$stage/library.o"
catalog=()
launch=()
patterns=(plain)
if [[ ${1:-} == --stack-usage ]]; then patterns=(0xa5 0x5a); fi
for pattern in "${patterns[@]}"; do
    flags=()
    if [[ $pattern != plain ]]; then flags=(--stack-usage "$pattern"); fi
    app=$stage/inventory-$pattern.elf
    ./dimension vessel-link --expanded --main-void "${flags[@]}" -o "$app" "$stage/app.o" "$stage/librequests.a"
    nm -u "$app" > "$stage/imports"
    test ! -s "$stage/imports"
    catalog+=(--sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
    launch+=(--input "$stage/input" "$app")
done
echo 'GNU containers linked with the bundled exception headers across a static archive.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"
disk=$stage/inventory.img
pin=$(./dimension vessel-loader -o "$disk" "${catalog[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
./dimension vessel-launch --sha256 "$pin" "$disk" "${launch[@]}" > "$stage/actual"
if [[ ${1:-} == --stack-usage ]]; then
    python3 -B - "$stage" <<'PY'
from pathlib import Path
import re
import sys

stage = Path(sys.argv[1])
expected = re.escape((stage / 'expected').read_bytes())
result = re.fullmatch((expected + rb'stack write depth >= ([0-9]{5}) bytes\n') * 2,
                      (stage / 'actual').read_bytes())
if not result or any(not 16 <= int(n) <= 65536 for n in result.groups()):
    raise SystemExit('invalid checked-access stack report or program output')
depths = list(map(int, result.groups()))
print(f'Inventory stack write depth in bytes for 0xa5 and 0x5a: {depths}. Lower bound {max(depths)}.')
PY
else
    cmp "$stage/expected" "$stage/actual"
fi
echo 'Checked access, oversized reservations and copied exception messages matched Linux.'
