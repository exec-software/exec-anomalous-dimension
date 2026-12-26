#!/bin/sh
# Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
set -eu
cd "$(dirname "$0")/../.."
mkdir -p build
out=$(mktemp -d build/c.XXXXXXXX)
trap 'rm -rf "$out"' EXIT
export LC_ALL=C

compile() {
    "${CC:-cc}" -std=c11 -pedantic-errors -Wall -Wextra -Werror -Wconversion -Wshadow -Icode "$@"
}

compile code/examples/hello.c -o "$out/hello"
"$out/hello" > "$out/greeting"
printf '%s\n' 'Hello from Anomalous Dimension!' > "$out/expected"
diff -u "$out/expected" "$out/greeting"

compile code/tests/interop.c -o "$out/interop"
"$out/interop" > "$out/reflection"
# Compare the running C catalogue with both reach lists, ignoring order.
awk -F '"' '
    /^( +)(proven|specified) is an array/ { split($1, fields, " "); reach = fields[1] }
    /end array/ { reach = "" }
    reach && /^ +item is / { print reach, $2 }
' code/anomalous.rite/dimension.nildata > "$out/manifest"
sort "$out/manifest" > "$out/expected"
sort "$out/reflection" > "$out/actual"
diff -u "$out/expected" "$out/actual"
printf '%s\n' 'C11 checks passed (local host, reflection, close, warrants, vessel symbol doubles).'

# Optional x86-64 check against the OS checkout. A relocatable link leaves
# the Ny entry point and runtime to the vessel build. No host code is run.
if [ -n "${ANOMALOUS_ROOT:-}" ]; then
    host="$ANOMALOUS_ROOT/vessels/anomalous-ny-vessel"
    as --64 --fatal-warnings -o "$out/entry.o" "$host/entry.S"
    compile -ffreestanding -fno-pie -mno-red-zone -mcmodel=large -Os \
        -x c -c -o "$out/adapter.o" - <<'SOURCE'
#include <anomalous.rite/vessel.h>
anomalous_rite_host bind_vessel(void) { return anomalous_rite_vessel_host(); }
SOURCE
    # Check what the adapter requested before the relocatable link too.
    # A dropped callback would otherwise leave no undefined symbol to catch.
    nm -u -P "$out/adapter.o" > "$out/adapter.imports"
    awk '/^anomalous_rite_/ {print $1}' "$out/adapter.imports" | sort > "$out/requested"
    cat > "$out/required" <<'SYMBOLS'
anomalous_rite_console_write
anomalous_rite_display_fill
anomalous_rite_endpoint_receive
anomalous_rite_endpoint_send
anomalous_rite_input_read
anomalous_rite_port_declare
anomalous_rite_yield
SYMBOLS
    diff -u "$out/required" "$out/requested"
    ld -r --fatal-warnings -o "$out/bound.o" "$out/adapter.o" "$out/entry.o"
    nm -u -P "$out/bound.o" > "$out/imports"
    if grep '^anomalous_rite_' "$out/imports" >&2; then
        echo 'C11: unresolved Ny vessel host symbols' >&2
        exit 1
    fi
    echo 'C11: resolved all seven x86-64 Ny vessel symbols (relocatable link).'
fi
