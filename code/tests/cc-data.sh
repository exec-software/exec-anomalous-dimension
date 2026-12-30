#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/data limits.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
app="$stage/data.elf"
printf 'volatile int n = 17; int anomalous_main(void) { return n; }\n' |
    ./dimension cc -g -c - -o "$stage/app.o"
link=(./dimension vessel-link -o "$app" "$stage/app.o")
"${link[@]}"
cp "$app" "$stage/saved"
cp "$app.debug" "$stage/saved.debug"
refuse() {
    if "${link[@]}" "$stage/extra.o" > "$stage/error" 2>&1; then
        echo "Unexpected success for $1" >&2
        exit 1
    fi
    grep -Eq "$2" "$stage/error" || { cat "$stage/error" >&2; exit 1; }
    cmp "$stage/saved" "$app"
    cmp "$stage/saved.debug" "$app.debug"
}

# The ordinary and initialized links must enforce the same binding limits.
for declaration in '_Thread_local int a' '_Thread_local int a = 3' \
        'extern volatile int n; __attribute__((constructor)) void setup(void) { n = 0; }'; do
    printf '%s;\n' "$declaration" | ./dimension cc -c - -o "$stage/extra.o"
    refuse "$declaration" 'unsupported sections'
done
printf 'extern int absent; int *p = &absent;\n' | ./dimension cc -c - -o "$stage/extra.o"
refuse 'missing initializer target' 'undefined reference.*absent'
assemble() {
    printf '%s\n' "$@" '.section .note.GNU-stack,"",@progbits' | as --64 -o "$stage/extra.o"
}
assemble '.section .data.rel.ro.ptr,"aw",@progbits' '.quad 1'
refuse 'RELRO' 'read-only after relocation'
assemble '.section .invalid,"awx",@progbits' '.byte 1'
objcopy --rename-section .invalid=.data.executable "$stage/extra.o"
refuse 'executable data' 'unsupported sections'
for symbol in __dimension_data_begin __dimension_data_end __dimension_data_image \
        __wrap___ny_entry __real___ny_entry; do
    assemble ".weak $symbol" ".set $symbol, 1"
    refuse "$symbol" 'reserved data startup symbol'
done
echo 'Initializer imports, startup symbols, section restrictions and failed-link preservation passed.'
