#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-nil-contracts.sh [--link-only]' >&2
    exit 2
fi
: "${NIL_FRAMEWORK_ROOT:?set NIL_FRAMEWORK_ROOT to the NIL checkout with its nilcompiler sources}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/NIL contracts.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
# NIL a44efb21a6e9c4ed119b4926e8534075062733cc with its nilcompiler
# gitlink 9f2fba732e5bf364f7e0d55122b07fcc47b58174. Also accept source
# exports with the same five files. Nothing else from the checkout is used.
mkdir -p "$stage/tests" "$stage/nilcompiler/src"
cp "$NIL_FRAMEWORK_ROOT"/tests/{inline_asm_contract,windows_target}_tests.cpp "$stage/tests/"
cp "$NIL_FRAMEWORK_ROOT"/nilcompiler/src/{inline_asm,windows_target,source_target}.hpp "$stage/nilcompiler/src/"
(
    cd "$stage"
    sha256sum --check --strict <<'PIN'
94f4b66ee946eb2158504a018b50b3656958d0fb35892819180cecccbf758881  tests/inline_asm_contract_tests.cpp
4ada283cee2ad4c91980c38801ec691b669a62bc6067a1b264795510e2ac6545  tests/windows_target_tests.cpp
7c53bacaf38b81dd5aa49db4ba9d27604e29cb61c164ebe77cbdf80cb85aa631  nilcompiler/src/inline_asm.hpp
a2085072b2c4b055ba26952f3aaaf5a1cba95ecc6da03337c8279611be124feb  nilcompiler/src/source_target.hpp
4b89fb95720e01d26ea270fb0761a1942adeebc61a1f4c5bce5d9473f45afaf4  nilcompiler/src/windows_target.hpp
PIN
)
flags=(-std=c++23 -Os -Wall -Wextra -Werror -pedantic-errors -ffunction-sections -fdata-sections
       -I "$stage/nilcompiler/src")
suites=(inline_asm_contract windows_target)
for suite in "${suites[@]}"; do
    ./dimension c++ --host "${flags[@]}" "$stage/tests/${suite}_tests.cpp" -o "$stage/$suite"
    "$stage/$suite" > "$stage/$suite.txt" 2>&1
done
printf 'inline assembly contract checks passed: 351\n' | cmp - "$stage/inline_asm_contract.txt"
printf 'Windows target mapping and COFF headers passed\n' | cmp - "$stage/windows_target.txt"
cat "$stage"/{inline_asm_contract,windows_target}.txt

# Only the freestanding Windows-target main needs an explicit success return.
patch --batch --fuzz=0 --no-backup-if-mismatch -d "$stage" -p0 < code/tests/ostream/windows-return.patch
approvals=()
tasks=()
for suite in "${suites[@]}"; do
    ./dimension c++ --libstdc++ --exceptions --x87-sse2 "${flags[@]}" \
        -c "$stage/tests/${suite}_tests.cpp" -o "$stage/$suite.o"
    for pattern in plain 0xa5 0x5a; do
        options=()
        if [[ $pattern != plain ]]; then options+=(--stack-usage "$pattern"); fi
        elf=$stage/$suite-$pattern.elf
        ./dimension vessel-link --expanded --main-void "${options[@]}" "$stage/$suite.o" -o "$elf"
        nm -u "$elf" > "$stage/imports"
        test ! -s "$stage/imports"
        approvals+=(--sha256 "$(sha256sum < "$elf" | cut -c1-64)" "$elf")
        tasks+=("$elf")
    done
done
echo 'Both upstream C++ suites linked with and without stack instrumentation.'
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to the expanded floating-point console checkout}"
pin=$(./dimension vessel-loader -o "$stage/disk.img" "${approvals[@]}")
unset ANOMALOUS_ROOT NILCC NIL_SDK
./dimension vessel-launch --transcript "$stage/session.jsonl" --sha256 "$pin" "$stage/disk.img" \
    "${tasks[@]}" > "$stage/actual"
python3 -B - "$stage" "${suites[@]}" <<'PY'
import json
from pathlib import Path
import re
import sys

stage, suites = Path(sys.argv[1]), sys.argv[2:]
runs, data = [], bytearray()
for event in map(json.loads, (stage / 'session.jsonl').read_bytes().splitlines()):
    if event['event'] == 'kernel.console_vessel.write':
        data.extend(bytes.fromhex(event['hex']))
    elif event['event'] == 'kernel.console_vessel.exited':
        runs.append((event['code'], bytes(data)))
        data.clear()
if len(runs) != 3 * len(suites) or data or b''.join(out for _, out in runs) != (stage / 'actual').read_bytes():
    raise SystemExit('Unexpected NIL suite transcript')
for i, suite in enumerate(suites):
    expected = (stage / f'{suite}.txt').read_bytes()
    if runs[3*i] != (0, expected):
        raise SystemExit(f'{suite} differs from the original Linux test')
    depths = []
    for code, output in runs[3*i+1:3*i+3]:
        match = re.fullmatch(re.escape(expected) + rb'stack write depth >= ([0-9]{5}) bytes\n', output)
        if code != 0 or not match or not 16 <= int(match[1]) <= 65536:
            raise SystemExit(f'Unexpected instrumented result for {suite}: {code} {output!r}')
        depths.append(int(match[1]))
    print(f'{suite} matched Linux on all three launches. Stack writes reached at least {max(depths)} bytes.')
PY
