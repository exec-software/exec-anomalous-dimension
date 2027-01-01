#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-a2e-pattern.sh [--link-only]' >&2
    exit 2
fi
: "${A2E_ROOT:?set A2E_ROOT to the Linux A2E runtime checkout}"
: "${NIL_COMPILER_ROOT:?set NIL_COMPILER_ROOT to a nilcompiler checkout with uncached pattern support}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/A2E pattern.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
mkdir -p "$stage"/{a2e,native,tests,nilcompiler/src,requests}
cp "$A2E_ROOT"/native/{probe_pattern.cpp,nil_pattern.c,nil_pattern.h,nil_index.h} "$stage/native/"
cp "$A2E_ROOT"/a2e/{__init__,inspect_nil}.py "$stage/a2e/"
cp "$A2E_ROOT"/tests/check_patterns.py "$stage/tests/"
cp "$NIL_COMPILER_ROOT"/src/pattern_engine.{cpp,hpp} "$stage/nilcompiler/src/"
(
    cd "$stage"
    sha256sum --check --strict <<'PIN'
c61f3ca25fde7463643393ebb375314677ee78a80e0d1f55f9948f17037ae414  native/probe_pattern.cpp
ca8146569d4f98e7513e64c5e42cc33355e4759cfe7e1eda599c259d6d7cf38a  native/nil_pattern.c
9a487a705aa53d9927298fab1807132b7565d2b41177b43ace71eb56b0f1a6ae  native/nil_pattern.h
5d7b3e808afbe218d8a3cb6ed4924c96089c4ed4f6be0a1809e48e6558d9ab2f  native/nil_index.h
e1119cb9d231f87a0b155a8b0bd4f510c09a1e14032a02c91f76aeb2bafa7b08  a2e/__init__.py
48c89cfb4651ac0832267014e9d06168c61301cd4c359a1e9307fadc4bd1f19c  a2e/inspect_nil.py
dc64c8cfa4362d4acc92669842b01de4b03387efffb5a0d5ba2305691f819f19  tests/check_patterns.py
5f5606edabd0e167c8bdb6e386e1b3c42894468e44fdba66dca85004fe6769e7  nilcompiler/src/pattern_engine.cpp
c83985cb12078787e4e5c05fc7412ab5221e210ad9ed7e7008398b4d024c3f91  nilcompiler/src/pattern_engine.hpp
PIN
    # Upstream build() reads this one path to find the direct SDK API.
    printf 'CMAKE_HOME_DIRECTORY:INTERNAL=%s\n' "$stage" > CMakeCache.txt
    # Preserve each accepted Linux exchange for replay, including failures.
    cat > record <<'SH'
#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob
files=(requests/*.in)
printf -v stem 'requests/%02d' "${#files[@]}"
cat > "$stem.in"
code=0
./probe-pattern < "$stem.in" > "$stem.out" || code=$?
echo "$code" > "$stem.code"
cat "$stem.out"
exit "$code"
SH
    chmod +x record
    CXX=c++ python3 -IB - <<'PY'
from pathlib import Path
import runpy

stage = Path.cwd()
upstream = runpy.run_path('tests/check_patterns.py')
_, search, _ = upstream['build'](stage, stage)
upstream['check_search'](search, stage / 'record')
if len(list((stage / 'requests').glob('*.in'))) != 39:
    raise SystemExit('Expected all 39 A2E exchanges')
PY
)
flags=(--libstdc++ --exceptions --x87-sse2 -std=c++23 -Os -ffunction-sections -fdata-sections
       -I "$stage/nilcompiler/src")
./dimension c++ "${flags[@]}" -DNIL_PATTERN_NO_CACHE=1 \
    -c "$stage/nilcompiler/src/pattern_engine.cpp" -o "$stage/matcher.o"
./dimension c++ "${flags[@]}" -c "$stage/native/probe_pattern.cpp" -o "$stage/adapter.o"
approvals=()
for profile in plain 0xa5 0x5a; do
    options=()
    if [[ $profile != plain ]]; then options+=(--arena-usage --stack-usage "$profile"); fi
    elf=$stage/$profile.elf
    ./dimension vessel-link --expanded --startup --writable --main-void "${options[@]}" \
        "$stage/adapter.o" "$stage/matcher.o" -o "$elf"
    nm -u "$elf" > "$stage/imports"
    test ! -s "$stage/imports"
    approvals+=(--sha256 "$(sha256sum < "$elf" | cut -c1-64)" "$elf")
done
echo 'A2E linked with the uncached NIL matcher and no unresolved symbols.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded floating-point console checkout}"
pin=$(./dimension vessel-loader -o "$stage/disk.img" "${approvals[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
python3 -IB code/tests/pattern/replay.py "$stage" "$pin"
