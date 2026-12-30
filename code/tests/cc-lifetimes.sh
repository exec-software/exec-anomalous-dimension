#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-lifetimes.sh [--link-only]' >&2
    exit 2
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/C++ lifetimes.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
src=code/tests/lifetimes
strict=(-Os -Wall -Wextra -Werror -pedantic-errors)
for target in host guest; do
    cc=() cxx=(--libstdc++)
    if [[ $target == host ]]; then cc=(--host); cxx=(--host); fi
    ./dimension cc "${cc[@]}" "${strict[@]}" -c "$src/handlers.c" -o "$stage/$target-c.o"
    for file in main library; do
        ./dimension c++ "${cxx[@]}" -std=c++23 "${strict[@]}" -g -ffunction-sections -fdata-sections \
            -c "$src/$file.cpp" -o "$stage/$target-$file.o"
    done
    ar rcs "$stage/$target.a" "$stage/$target-library.o" "$stage/$target-c.o"
done
./dimension c++ --host "$stage/host-main.o" "$stage/host.a" -o "$stage/reference"
# An unused archive member must have no effect on the lifetime table.
printf '.section .fini_array,"aw",@fini_array\n.quad 0\n.section .note.GNU-stack,"",@progbits\n' |
    as --64 -o "$stage/fini.o"
ar r "$stage/guest.a" "$stage/fini.o"
app=$stage/app.elf
link=(./dimension vessel-link --large --startup --main lifetime -o "$app" "$stage/guest-main.o" "$stage/guest.a")
"${link[@]}"
objcopy --remove-section='.debug_*' "$app.debug" "$stage/saved"
cmp "$app" "$stage/saved"
cp "$app.debug" "$stage/saved.debug"
refuse() {
    local expected=$1
    shift
    if "$@" > "$stage/error" 2>&1; then echo "Unexpected success: $*" >&2; exit 1; fi
    grep -Eq "$expected" "$stage/error" || { cat "$stage/error" >&2; exit 1; }
    cmp "$stage/saved" "$app"
    cmp "$stage/saved.debug" "$app.debug"
}
refuse 'unsupported sections' "${link[@]}" "$stage/fini.o"
printf '.globl __cxa_atexit\n.set __cxa_atexit,1\n.section .note.GNU-stack,"",@progbits\n' |
    as --64 -o "$stage/override.o"
refuse 'reserved.*lifetime' "${link[@]}" "$stage/override.o"
for section in .init_array.70000 .init_array; do
    printf '.section %s,"aw",@init_array\n.quad 0\n.section .note.GNU-stack,"",@progbits\n' "$section" |
        as --64 -o "$stage/invalid.o"
    reason='invalid constructor section'
    if [[ $section == .init_array ]]; then reason='invalid constructor array'; fi
    refuse "$reason" "${link[@]}" "$stage/invalid.o"
done

# Require both directions independently: constructors without destructors,
# and function-local guards and destructors without an initializer table.
unset ANOMALOUS_GXX_INCLUDE ANOMALOUS_GXX_CONFIG
printf 'int anomalous_main(void) { return 0; }\n' | ./dimension cc -c - -o "$stage/native.o"
# Clang sorts each translation unit by priority. Reverse the objects
# themselves so the linker must still order the two constructors.
for step in 2 1; do
    ./dimension c++ -std=c++23 "${strict[@]}" -DSTEP="$step" -DPRIORITY=$((100 + 100 * step)) \
        -c - -o "$stage/only-$step.o" <<'CPP'
#include <cstdio>
extern int ready;
struct startup {
    explicit startup(int id) {
        std::printf("constructor %d\n", id);
        ready = ready * 10 + id;
    }
};
static startup instance __attribute__((init_priority(PRIORITY))) (STEP);
#if STEP == 1
int ready;
int main() { return ready != 12; }
#endif
CPP
done
ordered=("$stage/only-2.o" "$stage/only-1.o")
refuse 'unsupported sections' ./dimension vessel-link -o "$app" "$stage/native.o" "${ordered[@]}"
./dimension vessel-link --large --main-void -o "$stage/only.elf" "${ordered[@]}"
./dimension c++ -std=c++23 "${strict[@]}" -c "$src/local.cpp" -o "$stage/local.o"
./dimension vessel-link --large --main-void -o "$stage/local.elf" "$stage/local.o"
readelf -SW "$stage/local.o" > "$stage/sections"
if grep -q '[.]init_array' "$stage/sections"; then exit 1; fi
nm -u "$stage/local.o" > "$stage/undefined"
grep -q ' U __cxa_guard_release$' "$stage/undefined"
# The native entry can initialize a local static without requiring a
# destructor service or running any application constructors at startup.
./dimension c++ -std=c++23 "${strict[@]}" -c - -o "$stage/guard.o" <<'CPP'
#include <cstdio>
static int count;
static int cached() {
    static int value = 40 + ++count;
    return value;
}
extern "C" int anomalous_main() {
    int first = cached(), second = cached();
    std::printf("native %d %d %d\n", first, second, count);
    return first != 41 || second != 41 || count != 1;
}
CPP
./dimension vessel-link --large -o "$stage/guard.elf" "$stage/guard.o"
nm "$stage/guard.elf" > "$stage/symbols"
grep -q ' T __cxa_guard_acquire$' "$stage/symbols"
if grep -Eq ' (__cxa_atexit|__dimension_init_begin)$' "$stage/symbols"; then exit 1; fi
approvals=()
for file in "$app" "$stage/only.elf" "$stage/local.elf" "$stage/guard.elf"; do
    nm -u "$file" > "$stage/undefined"
    test ! -s "$stage/undefined"
    approvals+=(--sha256 "$(sha256sum < "$file" | cut -c1-64)" "$file")
done
pin=
if [[ ${1:-} != --link-only ]]; then
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
    pin=$(./dimension vessel-loader -o "$stage/disk.img" "${approvals[@]}")
fi
unset ANOMALOUS_ROOT NILCC NIL_SDK

python3 -B - "$stage" "$pin" <<'PY'
import json
from pathlib import Path
import subprocess
import sys

stage, pin = Path(sys.argv[1]), sys.argv[2]
app, local, only = (stage / f'{name}.elf' for name in ('app', 'local', 'only'))
tasks, expected = [], []
for mode, status in [('return', 0), ('exit', 17), ('quick', 18), ('x', 19), ('stop', 21), ('return', 0)]:
    env = {'STOP': '1'} if mode == 'stop' else {}
    host = subprocess.run(['lifetime', mode], executable=stage / 'reference', env=env, stdout=subprocess.PIPE)
    if host.returncode != status:
        raise SystemExit(f'Unexpected Linux status {host.returncode} for {mode}')
    expected.append((status, host.stdout))
    if env:
        tasks.extend(['--env', 'STOP=1'])
    tasks.extend(['--arg', mode, app])
if not pin:
    print('Linux lifetime checks, C++ links, refusals and debug output preservation passed.')
    sys.exit(0)


def compare(tasks, expected):
    log = stage / 'session.jsonl'
    result = subprocess.run(['./dimension', 'vessel-launch', '--transcript', log, '--sha256', pin,
                             stage / 'disk.img', *tasks], stdout=subprocess.PIPE)
    actual, output = [], bytearray()
    for row in map(json.loads, log.read_bytes().splitlines()):
        if row['event'] == 'kernel.console_vessel.write':
            output.extend(bytes.fromhex(row['hex']))
        elif row['event'] == 'kernel.console_vessel.exited':
            actual.append((row['code'], bytes(output)))
            output.clear()
    if (result.returncode != next(code for code, _ in expected if code) or actual != expected or
            result.stdout != b''.join(data for _, data in expected)):
        raise SystemExit(f'Unexpected lifetime results {actual!r}, expected {expected!r}')


compare(tasks, expected)
print('Global and local objects, C callbacks and early exits matched Linux on six launches.')
overflow, recursion = stage / 'overflow', stage / 'recursion'
overflow.write_bytes(b'd')
recursion.write_bytes(b'g')
complete = (0, b'items 32 32\n')
guard = stage / 'guard.elf'
native = (0, b'native 41 41 1\n')
compare([guard, only, local, '--input', overflow, local, local, '--input', recursion, local, local, guard],
        [native, (0, b'constructor 1\nconstructor 2\n'), complete, (70, b'C++ vessel destructor limit'), complete,
         (70, b'C++ vessel recursive static initialization'), complete, native])
print('Guard recursion and destructor overflow terminated only their own tasks.')
PY
