#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
case "$#:${1:-}" in
    0:) runs=2 ;;
    1:--link-only) runs=0 ;;
    1:--stress) runs=8 ;;
    *) echo 'Usage: cc-expanded-limits.sh [--link-only|--stress]' >&2; exit 2 ;;
esac
mkdir -p build
stage=$(mktemp -d "$PWD/build/expanded limits.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
app=$stage/limit.elf

# Place the runtime before our final two bytes so its own state is counted.
sdk=${NIL_SDK:-$PWD/.execute/toolchain/nil-sdk/bin}
runtime=$sdk/nillib/native/libnilruntime_freestanding.a
if [[ ! -f $runtime ]]; then runtime=$sdk/libnilruntime_freestanding.a; fi
ld -r --whole-archive "$runtime" -o "$stage/runtime.o"
./dimension cc -Os -g -Wall -Wextra -Werror -pedantic-errors -c - -o "$stage/main.o" <<'C'
#include <stddef.h>
extern const volatile unsigned char last_rx;
extern volatile unsigned char last_state;
extern const unsigned char *anomalous_file_input(size_t *);
int main(void) {
    size_t size;
    const unsigned char *input = anomalous_file_input(&size);
    if (!input || size != 65536 || input[size - 1] != 0x41)
        return 1;
    if (last_rx != 0x5a || last_state)
        return 2;
    last_state = last_rx + input[size - 1];
    return last_state != 0x9b;
}
C
link() {
    as --64 --fatal-warnings --defsym rx="$1" --defsym state="$2" -o "$stage/end.o" <<'ASM'
.section .rodata,"a",@progbits
.space rx
.globl last_rx
last_rx: .byte 0x5a
.section .bss,"aw",@nobits
.space state
.globl last_state
last_state: .skip 1
.section .note.GNU-stack,"",@progbits
ASM
    ./dimension vessel-link --expanded --main-void -o "$app" \
        "$stage/main.o" "$stage/runtime.o" "$stage/end.o"
}
address() {
    awk -v name="$1" '$1 == name {print "0x" $3; found=1} END {exit !found}' "$stage/symbols"
}

# Measure the actual binding, compiler and library contributions first.
link 1 1
nm -P "$app" > "$stage/symbols"
start=$(address anomalous_ny_vessel_image_start)
state=$(address anomalous_ny_vessel_state_start)
arena=$(address anomalous_ny_vessel_arena_start)
(( state - start == 131072 && arena - state == 655360 ))
rx_pad=$((state - $(address last_rx)))
state_pad=$((arena - $(address last_state)))
link "$rx_pad" "$state_pad"
nm -P "$app" > "$stage/symbols"
(( $(address last_rx) + 1 == state && $(address last_state) + 1 == arena ))
cp "$app" "$stage/saved"
cp "$app.debug" "$stage/saved.debug"
refuse() {
    if link "$1" "$2" > "$stage/error" 2>&1; then echo "Accepted oversized $3" >&2; exit 1; fi
    grep -Fq "$3 exceeds" "$stage/error"
    cmp "$app" "$stage/saved"
    cmp "$app.debug" "$stage/saved.debug"
}
refuse "$((rx_pad + 1))" "$state_pad" RX
refuse "$rx_pad" "$((state_pad + 1))" state
echo 'Exact 128 KiB RX and 640 KiB state linked. Both one-byte overflows preserved the ELF and debug companion.'
if (( ! runs )); then exit 0; fi
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an expanded console loader checkout}"

# The file limit includes non-mapped bytes. Pad before approval and transfer.
(( $(stat -c %s "$app") < 262144 ))
truncate -s 262144 "$app"
truncate -s 65535 "$stage/input"
printf A >> "$stage/input"
disk=$stage/loader.img
pin=$(./dimension vessel-loader -o "$disk" --sha256 "$(sha256sum < "$app" | cut -c1-64)" "$app")
unset ANOMALOUS_ROOT NIL_SDK NILCC
tasks=()
for ((i=0; i<runs; ++i)); do tasks+=(--input "$stage/input" "$app"); done
./dimension vessel-launch --sha256 "$pin" "$disk" "${tasks[@]}"
echo "$runs launches passed with a 256 KiB ELF and 64 KiB input each."
