#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Optional ABI fixture. Use a trusted CPython installation and its matching
# development files. No CPython objects or Linux library enter the guest.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: cc-python-table.sh [--link-only]' >&2
    exit 2
fi
python=${PYTHON_FOR_BUILD:-python3}
command -v "$python" >/dev/null || { echo 'Set PYTHON_FOR_BUILD to a CPython executable.' >&2; exit 2; }
mkdir -p build
stage=$(mktemp -d "$PWD/build/CPython table.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
fixture=code/tests/python-table
include=$("$python" -IB - "$stage" <<'PY'
import os
from pathlib import Path
import shutil
import sys
import sysconfig

if sys.implementation.name != "cpython" or sys.version_info.major != 3:
    raise SystemExit("Set PYTHON_FOR_BUILD to CPython 3 with matching development files.")
include = Path(os.environ.get("PYTHON_INCLUDE") or sysconfig.get_path("include"))
source = Path(os.environ.get("PYTHON_CONFIG_C") or Path(sysconfig.get_config_var("LIBPL") or "") / "config.c")
if not (include / "Python.h").is_file():
    raise SystemExit("Missing CPython headers. Set PYTHON_INCLUDE to the directory containing Python.h.")
if not source.is_file():
    raise SystemExit("Missing CPython development source. Set PYTHON_CONFIG_C to the generated config.c.")
stage = Path(sys.argv[1])
# Allow only the platform-independent import declarations into the target.
guest = stage / "include"
(guest / "cpython").mkdir(parents=True)
for name in ("pytypedefs.h", "exports.h", "import.h", "cpython/import.h"):
    if not (include / name).is_file():
        raise SystemExit(f"Missing CPython import header {name} under {include}.")
    shutil.copyfile(include / name, guest / name)
shutil.copyfile(source, stage / "config.c")
(stage / "minor").write_text(str(sys.version_info.minor))
print(include.resolve())
PY
)
strict=(-std=c11 -Os -Wall -Wextra -Werror -pedantic-errors)
host=(./dimension cc --host "${strict[@]}" -I "$include")
"${host[@]}" -c "$stage/config.c" -o "$stage/host.o"
target=("${strict[@]}" -I "$fixture" -I "$stage/include")
./dimension cc "${target[@]}" -c "$stage/config.c" -o "$stage/guest.o"

# Use the compiler's symbol table rather than assuming a particular list
# of built-ins or parsing platform-specific C source.
bytes=$("$python" -IB - "$stage" <<'PY'
from pathlib import Path
import re
import subprocess
import sys

stage = Path(sys.argv[1])

def symbols(name):
    listing = subprocess.check_output(["nm", "-g", "-P", "-S", stage / name], text=True)
    rows = [line.split() for line in listing.splitlines()]
    sizes = [int(row[3], 16) for row in rows if row[:2] == ["_PyImport_Inittab", "D"]]
    functions = sorted(row[0] for row in rows if row[1] == "U")
    if len(sizes) != 1 or not functions or not all(
            re.fullmatch(r"PyInit_\w+|_?Py\w+_Init", f, re.ASCII) for f in functions):
        raise SystemExit(f"Unsupported CPython built-in table in {name}.")
    return sizes[0], functions


size, names = symbols("host.o")
if symbols("guest.o") != (size, names):
    raise SystemExit("Table extent or callback imports differ from the hosted object.")
(stage / "callbacks.inc").write_text("".join(f"CALLBACK({f})\n" for f in names))
print(size)
PY
)
probe=(-I "$stage" "-DTABLE_BYTES=$bytes" "$fixture/probe.c")
"${host[@]}" "-DTEST_PY_MINOR=$(<"$stage/minor")" "${probe[@]}" "$stage/host.o" -o "$stage/reference"
"$stage/reference" > "$stage/expected"
"$python" -IB - "$stage/expected" <<'PY'
from pathlib import Path
import sys

layout, *lines = Path(sys.argv[1]).read_text().splitlines()
names = [line.split()[0] for line in lines]
if sorted(names) != sorted(sys.builtin_module_names) or not {"builtins -", "sys -"} <= set(lines):
    raise SystemExit("The reference table does not match PYTHON_FOR_BUILD and its null entries.")
nulls = sum(line.endswith(" -") for line in lines)
print(f"CPython {sys.version.split()[0]} reference has {len(lines)} built-ins, "
      f"{len(lines) - nulls} callbacks and {nulls} null entries.")
print(f"Record size, alignment and offsets are {layout.split(' ', 1)[1]}.")
PY

app="$stage/table.elf"
./dimension cc --make --large "${target[@]}" "${probe[@]}" "$stage/guest.o" -o "$app"
if [[ ${1:-} == --link-only ]]; then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
disk="$stage/table.img"
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NIL_SDK NILCC
./dimension vessel-launch --sha256 "$pin" "$disk" "$app" "$app" > "$stage/output"
cat "$stage/expected" "$stage/expected" | cmp - "$stage/output"
echo 'CPython built-in table layout, names and stand-in callbacks matched on two fresh launches.'
