#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
usage() {
    echo 'usage: darwin.sh [--guest | --dynamic-guest | --startup-guest]' >&2
    exit 2
}
(( $# <= 1 )) || usage
if (( $# )); then
    case $1 in
        --guest) profile=c; record=reach.nildata; previous= ;;
        --dynamic-guest) profile=dynamic; record=dynamic-reach.nildata; previous=c; label=static ;;
        --startup-guest) profile=startup; record=startup-reach.nildata; previous=dynamic; label=dynamic ;;
        *) usage ;;
    esac
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a trusted Anomalous checkout with the pinned guest SDK}"
    : "${ANOMALOUS_DARWIN_NILASSEMBLER:?set ANOMALOUS_DARWIN_NILASSEMBLER to the export-capable Mach-O assembler}"
    host=$(cd -- "$ANOMALOUS_ROOT" && pwd -P)
    ANOMALOUS_DARWIN_NILASSEMBLER=$(realpath -e -- "$ANOMALOUS_DARWIN_NILASSEMBLER")
    LLVM_BIN=$(cd -- "${LLVM_BIN:-/usr/lib/llvm-18/bin}" && pwd -P)
    export ANOMALOUS_DARWIN_NILASSEMBLER LLVM_BIN
    : "${CLANG:=$LLVM_BIN/clang}"
    : "${LLVM_NM:=$LLVM_BIN/llvm-nm}"
fi
cd "$(dirname "$0")/../.."
export LC_ALL=C
mkdir -p build
work=$(mktemp -d build/darwin.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT

compiler=${CLANG:-clang}
reader=${LLVM_NM:-$("$compiler" -print-prog-name=llvm-nm)}
flags=(-std=c11 -ffreestanding -nostdinc -fno-stack-protector -mno-red-zone -Os -fno-omit-frame-pointer
       -fno-unwind-tables -fno-asynchronous-unwind-tables -Wall -Wextra -Werror
       -pedantic-errors -Icode -c)
compile_client() {
    local source=$1 name=$2
    shift 2
    "$compiler" -target x86_64-apple-macos11 "${flags[@]}" "$source" -o "$work/$name.o"
    "$reader" --undefined-only --just-symbol-name "$work/$name.o" | sort > "$work/$name.imports"
    printf '%s\n' "$@" | diff -u - "$work/$name.imports"
    "$reader" --defined-only --extern-only --just-symbol-name "$work/$name.o" > "$work/exports"
    printf '%s\n' _darwin_consumer | diff -u - "$work/exports"
}
compile_client code/tests/darwin.c client ___error __exit _write
if [[ $# == 0 ]]; then
    compile_client code/tests/darwin_discovery.c indirect __exit _write
    echo 'The second Darwin client imports only __exit and _write.'
fi

for target in x86_64-unknown-linux-gnu arm64-apple-macos11; do
    if "$compiler" -target "$target" "${flags[@]}" code/tests/darwin.c -o "$work/wrong.o" 2>"$work/rejection"; then
        echo "unexpected Darwin header acceptance for $target" >&2
        exit 1
    fi
    grep -Fq 'Anomalous Darwin interop requires the x86-64 Darwin LP64 target' "$work/rejection"
done
echo 'Darwin C11 consumer imports exactly ___error, __exit and _write.'

if [[ -n ${DARWIN_CALLER:-} ]]; then
    "$reader" --undefined-only --just-symbol-name "$DARWIN_CALLER" | sort > "$work/guest"
    diff -u "$work/guest" "$work/client.imports"
    echo 'C and guest assembly callers request the same symbols.'
fi

[[ $# == 1 ]] || exit 0
# Only the OS builds the disk and judges a boot. Independently compile our
# public consumer and require the exact object that the OS used to link it.
export ANOMALOUS_DARWIN_DIMENSION="$PWD"
"$host/runtime/nilcompiler" --to-json "code/interop/darwin/$record" > "$work/reach.json"
check_pin() {
    local key=$1 file=$2 expected
    expected=$(jq -er --arg key "$key" '.evidence[$key] | select(test("^[0-9a-f]{64}$"))' "$work/reach.json")
    printf '%s  %s\n' "$expected" "$file" | sha256sum --check -
}
check_pin header_sha256 code/interop/darwin/open.h
check_pin source_sha256 code/tests/darwin.c
check_pin object_sha256 "$work/client.o"
(
    cd "$host"
    ./djinn run -- "darwin-${profile}-smoke"
    for size in 96M 320M; do
        log="build/qemu_darwin_${profile}_${size}.log"
        ./djinn run -- "verify-darwin-${profile}-log" "$log"
        if [[ -n $previous ]]; then
            # Binding adds one record to the static run. Initialization adds
            # another. A command failure cannot count as a rejected replay.
            if output=$(./djinn run -- "verify-darwin-${previous}-log" "$log" 2>&1) ||
                    ! grep -Fq 'extra or oversized Darwin record' <<<"$output"; then
                printf 'Expected %s replay to reject the extra record in %s\n%s\n' "$label" "$log" "$output" >&2
                exit 1
            fi
        fi
    done
)
artifacts="$host/build/darwin-$profile"
cmp "$work/client.o" "$artifacts/consumer.o"
if [[ $profile == c ]]; then
    check_pin image_sha256 "$artifacts/fixture.macho"
    echo 'The kit consumer matched the booted Darwin C fixture at 96 and 320 MiB.'
    exit 0
fi

image="$artifacts/consumer.macho"
library="$artifacts/libanomalous_darwin.dylib"
check_pin image_sha256 "$image"
check_pin library_sha256 "$library"
"$reader" --undefined-only --just-symbol-name "$image" | sort > "$work/image-imports"
diff -u "$work/client.imports" "$work/image-imports"
"$reader" --defined-only --extern-only --just-symbol-name "$library" | sort > "$work/library-exports"
"$reader" --undefined-only --just-symbol-name "$library" > "$work/library-imports"
if [[ $profile == dynamic ]]; then
    diff -u "$work/client.imports" "$work/library-exports"
    test ! -s "$work/library-imports"
    echo 'The kit consumer matched the dynamically bound Darwin executable and library at 96 and 320 MiB.'
    exit 0
fi

reply="$artifacts/libanomalous_reply.dylib"
check_pin reply_sha256 "$reply"
result=_anomalous_darwin_system__exec_anomalous_darwin_write_result
printf '%s\n' __exit _write | diff -u - "$work/library-exports"
printf '%s\n' "$result" | diff -u - "$work/library-imports"
"$reader" --defined-only --extern-only --just-symbol-name "$reply" | sort > "$work/reply-exports"
printf '%s\n' ___error "$result" | diff -u - "$work/reply-exports"
"$reader" --undefined-only --just-symbol-name "$reply" > "$work/reply-imports"
test ! -s "$work/reply-imports"

# Inspect the actual chains, including the provider of every import, and
# the single initializer offset in each library. LLVM lists the install
# name of a dylib first, then its dependencies in ordinal order.
for file in "$image" "$library" "$reply"; do
    echo "${file##*/}"
    "$LLVM_BIN/llvm-objdump" --macho --dyld-info --chained-fixups --dylibs-used --section-headers "$file" |
        awk '$2 == "__init_offsets" { print "initializer", $3 }
             $5 == "bind" { print "bind", $1, $2, $7, $8 }
             $5 == "rebase" { print "rebase", $1, $2 }
             $1 == "pointer_format" { print "pointer", $4 }
             $2 == "(compatibility" { print "install", $1 }'
done > "$work/startup"
diff -u - "$work/startup" <<EXPECTED
consumer.macho
bind __DATA_CONST __got libanomalous_darwin __exit
bind __DATA_CONST __got libanomalous_reply ___error
bind __DATA_CONST __got libanomalous_darwin _write
pointer (DYLD_CHAINED_PTR_64)
install @rpath/libanomalous_darwin.dylib
install @rpath/libanomalous_reply.dylib
libanomalous_darwin.dylib
initializer 00000004
bind __DATA_CONST __got libanomalous_reply $result
pointer (DYLD_CHAINED_PTR_64)
install @rpath/libanomalous_darwin.dylib
install @rpath/libanomalous_reply.dylib
libanomalous_reply.dylib
initializer 00000004
rebase __DATA_CONST __const
pointer (DYLD_CHAINED_PTR_64)
install @rpath/libanomalous_reply.dylib
EXPECTED
echo 'The kit consumer matched both Darwin libraries and the startup run at 96 and 320 MiB.'
