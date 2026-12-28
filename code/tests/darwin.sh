#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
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
