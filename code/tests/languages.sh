#!/bin/sh
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -eu

cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd)
out=build/languages
mkdir -p "$out"

compile() {
    "$sdk/nilcompiler" --quiet --no-bundle --no-stdlib -o "$1" "$2" "$3"
}

check_warrant() {
    compile "$1" code/anomalous.warrant/open.ny "$2"
    observed=$("$sdk/nilinterpreter" --no-ai "$1")
    if [ "$observed" != "$3" ]; then
        printf '%s\n' "$2: unexpected output" "$observed" >&2
        exit 1
    fi
    printf '%s\n' "$observed"
}

check_warrant "$out/warrant-ny.nil" code/tests/languages/warrant.ny "Ny warrant checks passed"
check_warrant "$out/warrant-matrix.nil" code/tests/languages/warrant.matrix "Matrix warrant checks passed"
check_warrant build/hello.nil code/examples/hello.matrix "Queue the outward action for review."

# Test consumers against the real host symbol names, including the ones
# that differ from the public API. The VM must refuse the first host call.
cat >"$out/expected" <<'SYMBOLS'
anomalous_rite_console_write
anomalous_rite_display_fill
anomalous_rite_endpoint_receive
anomalous_rite_endpoint_send
anomalous_rite_input_read
anomalous_rite_port_declare
anomalous_rite_yield
SYMBOLS

if [ -n "${ANOMALOUS_ROOT:-}" ]; then
    host="$ANOMALOUS_ROOT/vessels/ny-vessel"
    if [ ! -d "$host" ]; then host="$ANOMALOUS_ROOT/vessels/anomalous-ny-vessel"; fi
    runtime="$sdk/nillib/native/libnilruntime_freestanding.a"
    if [ ! -f "$runtime" ]; then runtime="$sdk/libnilruntime_freestanding.a"; fi
    as --64 --fatal-warnings -o "$out/entry.o" "$host/entry.S"
fi

for lang in ny matrix; do
    base="$out/rite-$lang"
    compile "$base.nil" code/anomalous.rite/open.ny "code/tests/languages/rite.$lang"
    # A VM refusal can produce a diagnostic file in its working directory.
    status=0
    (cd "$out" && "$sdk/nilinterpreter" --no-ai "rite-$lang.nil") 2>"$base.stderr" || status=$?
    if [ "$status" -ne 1 ] || ! grep -q 'anomalous_rite_console_write.*host-supplied symbol' "$base.stderr"; then
        cat "$base.stderr" >&2
        echo "$lang: expected the VM to refuse the first host call" >&2
        exit 1
    fi

    NIL_SDK="$sdk" ./dimension build "code/tests/languages/rite.$lang" "$base.o" anomalous.rite
    nm -u -P "$base.o" >"$base.imports"
    awk '$1 !~ /^nyrt_/ {print $1}' "$base.imports" | LC_ALL=C sort >"$base.host"
    diff -u "$out/expected" "$base.host"
    echo "$lang: seven native host imports verified, VM call refused"

    if [ -n "${ANOMALOUS_ROOT:-}" ]; then
        ld --build-id=none --fatal-warnings --no-undefined --orphan-handling=error \
            -nostdlib -static -z max-page-size=0x1000 -T "$host/vessel.ld" \
            -o "$base.elf" "$out/entry.o" "$base.o" \
            "$runtime"
        echo "$lang: linked with the x86-64 Anomalous vessel host"
    fi
done
