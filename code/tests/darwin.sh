#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
if [[ $# == 1 && ( $1 == --guest || $1 == --dynamic-guest ) ]]; then
    : "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a trusted Anomalous checkout with the pinned guest SDK}"
    : "${ANOMALOUS_DARWIN_NILASSEMBLER:?set ANOMALOUS_DARWIN_NILASSEMBLER to the export-capable Mach-O assembler}"
    host=$(cd -- "$ANOMALOUS_ROOT" && pwd -P)
    ANOMALOUS_DARWIN_NILASSEMBLER=$(realpath -e -- "$ANOMALOUS_DARWIN_NILASSEMBLER")
    LLVM_BIN=$(cd -- "${LLVM_BIN:-/usr/lib/llvm-18/bin}" && pwd -P)
    export ANOMALOUS_DARWIN_NILASSEMBLER LLVM_BIN
    : "${CLANG:=$LLVM_BIN/clang}"
    : "${LLVM_NM:=$LLVM_BIN/llvm-nm}"
elif [[ $# != 0 ]]; then
    echo 'usage: darwin.sh [--guest | --dynamic-guest]' >&2
    exit 2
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
       -pedantic-errors -Icode -c code/tests/darwin.c)
"$compiler" -target x86_64-apple-macos11 "${flags[@]}" -o "$work/client.o"
"$reader" --undefined-only --just-symbol-name "$work/client.o" | sort > "$work/imports"
printf '%s\n' ___error __exit _write > "$work/expected"
diff -u "$work/expected" "$work/imports"
"$reader" --defined-only --extern-only --just-symbol-name "$work/client.o" > "$work/exports"
printf '%s\n' _darwin_consumer | diff -u - "$work/exports"

for target in x86_64-unknown-linux-gnu arm64-apple-macos11; do
    if "$compiler" -target "$target" "${flags[@]}" -o "$work/wrong.o" 2>"$work/rejection"; then
        echo "unexpected Darwin header acceptance for $target" >&2
        exit 1
    fi
    grep -Fq 'Anomalous Darwin interop requires the x86-64 Darwin LP64 target' "$work/rejection"
done
echo 'Darwin C11 consumer imports exactly ___error, __exit and _write.'

if [[ -n ${DARWIN_CALLER:-} ]]; then
    "$reader" --undefined-only --just-symbol-name "$DARWIN_CALLER" | sort > "$work/guest"
    diff -u "$work/guest" "$work/imports"
    echo 'C and guest assembly callers request the same symbols.'
fi

[[ $# == 1 ]] || exit 0
# Only the OS builds the disk and judges a boot. Independently compile our
# public consumer and require the exact object that the OS used to link it.
export ANOMALOUS_DARWIN_DIMENSION="$PWD"
profile=c
record=reach.nildata
if [[ $1 == --dynamic-guest ]]; then
    profile=dynamic
    record=dynamic-reach.nildata
fi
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
        if [[ $profile == dynamic ]]; then
            # A dynamic transcript has one extra record for the bound imports.
            # A command or build failure cannot count as a rejected replay.
            if output=$(./djinn run -- verify-darwin-c-log "$log" 2>&1) ||
                    ! grep -Fq 'extra or oversized Darwin record' <<<"$output"; then
                printf 'Expected static replay to reject the extra record in %s\n%s\n' "$log" "$output" >&2
                exit 1
            fi
        fi
    done
)
artifacts="$host/build/darwin-$profile"
cmp "$work/client.o" "$artifacts/consumer.o"
if [[ $profile == dynamic ]]; then
    image="$artifacts/consumer.macho"
    library="$artifacts/libanomalous_darwin.dylib"
    check_pin image_sha256 "$image"
    check_pin library_sha256 "$library"
    # The executable must still import the names the compiler requested.
    # Exactly the same three definitions must be public in the library.
    "$reader" --undefined-only --just-symbol-name "$image" | sort > "$work/image-imports"
    "$reader" --defined-only --extern-only --just-symbol-name "$library" | sort > "$work/library-exports"
    diff -u "$work/imports" "$work/image-imports"
    diff -u "$work/imports" "$work/library-exports"
    "$reader" --undefined-only --just-symbol-name "$library" > "$work/library-imports"
    test ! -s "$work/library-imports"
    echo 'The kit consumer matched the dynamically bound Darwin executable and library at 96 and 320 MiB.'
else
    check_pin image_sha256 "$artifacts/fixture.macho"
    echo 'The kit consumer matched the booted Darwin C fixture at 96 and 320 MiB.'
fi
