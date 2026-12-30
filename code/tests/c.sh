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
    case "$1" in
        c11) compiler=${CC:-cc} ;;
        c++20|c++23) compiler=${CXX:-c++} ;;
        *) exit 2 ;;
    esac
    standard=$1
    shift
    "$compiler" -std="$standard" -pedantic-errors -Wall -Wextra -Werror -Wconversion -Wshadow -Icode "$@"
}

compile c11 code/examples/hello.c -o "$out/hello"
"$out/hello" > "$out/greeting"
printf '%s\n' 'Hello from Anomalous Dimension!' > "$out/expected"
diff -u "$out/expected" "$out/greeting"

compile c11 code/tests/interop.c -o "$out/interop"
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

# Compile the stand-ins as C, then call them through each C++ binding. Using
# separate translation units catches accidental C++ linkage in the adapter.
compile c11 -Dmain=anomalous_c_tests -c code/tests/interop.c -o "$out/doubles.o"
cat > "$out/interop.cpp" <<'SOURCE'
#include <anomalous.rite/vessel.h>
#include <anomalous.warrant/open.h>
#include <cassert>

int main() {
    const auto host = anomalous_rite_vessel_host();
    anomalous_rite_scope scope{};
    anomalous_rite rite{};
    assert(host.release == nullptr);
    assert(anomalous_rite_open(&scope, &host, &rite) == ANOMALOUS_OK);
    assert(anomalous_rite_reflect(rite, "console_write") == ANOMALOUS_OK);
    assert(anomalous_call_task_yield(rite).value == 1);
    assert(anomalous_rite_close(rite) == ANOMALOUS_OK);
    assert(anomalous_call_task_yield(rite).status == ANOMALOUS_CLOSED);
    assert(!anomalous_warrant_unattended_may(ANOMALOUS_CONSEQUENCE_OUTWARD));
}
SOURCE
for mode in c++20 c++23; do
    compile "$mode" "$out/interop.cpp" "$out/doubles.o" -o "$out/interop-cxx"
    "$out/interop-cxx"
    echo "$mode checks passed (hosted C callbacks, reflection, close, warrants)."
done

# Optional x86-64 check against the OS checkout. A relocatable link leaves
# the Ny entry point and runtime to the vessel build. No host code is run.
if [ -n "${ANOMALOUS_ROOT:-}" ]; then
    host="$ANOMALOUS_ROOT/vessels/ny-vessel"
    if [ ! -d "$host" ]; then host="$ANOMALOUS_ROOT/vessels/anomalous-ny-vessel"; fi
    as --64 --fatal-warnings -o "$out/entry.o" "$host/entry.S"
    cat > "$out/adapter.src" <<'SOURCE'
#include <anomalous.rite/vessel.h>
anomalous_rite_host bind_vessel(void) { return anomalous_rite_vessel_host(); }
SOURCE
    cat > "$out/required" <<'SYMBOLS'
anomalous_rite_console_write
anomalous_rite_display_fill
anomalous_rite_endpoint_receive
anomalous_rite_endpoint_send
anomalous_rite_input_read
anomalous_rite_port_declare
anomalous_rite_yield
SYMBOLS
    for mode in c11 c++20 c++23; do
        case "$mode" in c11) language=c ;; *) language=c++ ;; esac
        compile "$mode" -ffreestanding -fno-pie -mno-red-zone -mcmodel=large -Os \
            -x "$language" -c "$out/adapter.src" -o "$out/adapter.o"
        # A dropped callback would leave no undefined symbol after linking.
        # Verify the seven exact imports before resolving them as well.
        nm -u -P "$out/adapter.o" > "$out/adapter.imports"
        awk '/^anomalous_rite_/ {print $1}' "$out/adapter.imports" | sort > "$out/requested"
        diff -u "$out/required" "$out/requested"
        ld -r --fatal-warnings -o "$out/bound.o" "$out/adapter.o" "$out/entry.o"
        nm -u -P "$out/bound.o" > "$out/imports"
        if grep '^anomalous_rite_' "$out/imports" >&2; then
            echo "$mode: unresolved Ny vessel host symbols" >&2
            exit 1
        fi
        echo "$mode: resolved all seven x86-64 Ny vessel symbols (relocatable link)."
    done
fi
