#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Exercise the same freestanding reader with real objects in the host
# interpreter and with raw records on the floating-point console.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-python-numeric.sh [--link-only]' >&2
    exit 2
fi
python=${PYTHON_FOR_BUILD:-python3}
mkdir -p build
stage=$(mktemp -d "$PWD/build/CPython numbers.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
"$python" -IB - "$stage" <<'PY'
import os
from pathlib import Path
import shutil
import sys
import sysconfig

if sys.implementation.name != "cpython" or sys.version_info[:2] != (3, 12):
    raise SystemExit("Use a CPython 3.12 interpreter with matching development files.")
if sysconfig.get_config_var("Py_TRACE_REFS") or sysconfig.get_config_var("Py_DEBUG"):
    raise SystemExit("A standard CPython 3.12 release build is required.")
include = Path(os.environ.get("PYTHON_INCLUDE") or sysconfig.get_path("include")).resolve()
library = Path(sysconfig.get_config_var("LIBDIR")) / sysconfig.get_config_var("LDLIBRARY")
if not (include / "Python.h").is_file() or not library.is_file() or not library.name.endswith(".so"):
    raise SystemExit("Install CPython 3.12 headers and the matching shared development library.")
stage = Path(sys.argv[1])
target = stage / "include"
(target / "cpython").mkdir(parents=True)
for name in ("pytypedefs.h", "exports.h", "object.h", "pystats.h", "floatobject.h",
             "complexobject.h", "cpython/floatobject.h", "cpython/complexobject.h"):
    shutil.copyfile(include / name, target / name)
(stage / "version").write_text(str(sys.hexversion))
(stage / "host").write_text(str(include))
(stage / "library").write_text(str(library))
print(f"Testing numeric object layouts against CPython {sys.version.split()[0]}.")
PY
src=code/tests/python-table
strict=(-std=c11 -Os -DNDEBUG -Wall -Wextra -Werror -pedantic-errors)
lib=$(<"$stage/library")
host=("${strict[@]}" "-DTEST_PY_VERSION=$(<"$stage/version")" -I "$(<"$stage/host")" -no-pie "$src/measure.c")
target=(--x87-sse2 "${strict[@]}" -I "$src" -I "$stage/include")
./dimension cc "${target[@]}" -c "$src/numeric.c" -o "$stage/reader.o"
nm -u "$stage/reader.o" > "$stage/imports"
test ! -s "$stage/imports"
# Use one normal reader and the exact freestanding object that will enter
# the guest. Both are called by a host compiled with complete Python.h.
for variant in reference mixed; do
    reader=$src/numeric.c
    if [[ $variant == mixed ]]; then reader=$stage/reader.o; fi
    ./dimension cc --host "${host[@]}" "$reader" "$lib" "-Wl,-rpath,${lib%/*}" -o "$stage/$variant"
    "$stage/$variant" > "$stage/$variant.txt"
done
cmp "$stage/reference.txt" "$stage/mixed.txt"
if command -v gcc >/dev/null; then
    gcc "${host[@]}" "$stage/reader.o" "$lib" "-Wl,-rpath,${lib%/*}" -o "$stage/gcc"
    "$stage/gcc" | cmp - "$stage/reference.txt"
    echo 'A GCC caller agreed with the Clang caller on the target object.'
fi
cat "$stage/reference.txt"
app=$stage/numbers.elf
./dimension cc --make --large "${target[@]}" "$src/measure.c" "$stage/reader.o" -o "$app"
nm -u "$app" > "$stage/imports"
test ! -s "$stage/imports"
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an x87/SSE2 console loader checkout}"
disk=$stage/numbers.img
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NILCC NIL_SDK
./dimension vessel-launch --sha256 "$pin" "$disk" "$app" "$app" > "$stage/guest"
cat "$stage/reference.txt" "$stage/reference.txt" | cmp - "$stage/guest"
echo 'Two raw-record launches matched the same reader on live CPython float and complex objects.'
