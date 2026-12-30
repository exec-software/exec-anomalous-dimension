#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/../.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --link-only ]]; then
    echo 'Usage: hag-slab.sh [--link-only]' >&2
    exit 2
fi
: "${HAG_ROOT:?set HAG_ROOT to an exec-hag checkout}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/hag slab.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
revision=93c464c6c6256b142bb0cef3bae3f3eb03b63326
git -C "$HAG_ROOT" archive "$revision" -- legacy/tests/test_memory_slab.c \
    legacy/libs/unity/unity.{c,h} legacy/hag/memory/allocator.{c,h} | tar -xf - -C "$stage"
(
    cd "$stage"
    sha256sum --check --strict <<'SHA'
837775c78ef5de17391ca73b1d2a8abb55615e4b736f51d76e314583b4e002ee  legacy/tests/test_memory_slab.c
1c19422b7c3fe001c953a5176088115c20fbe8cb882f7863c0a2e366fc9f4efa  legacy/libs/unity/unity.c
bd7fe36ef9a9b93116c4b9c97c455571f3350a17138745aba1f7696f1a334e68  legacy/libs/unity/unity.h
f2a65d94c4bee6161cd4b7bda77fe02998f8ea50aeed26e7cb487eac523ac72a  legacy/hag/memory/allocator.c
e752658ba8fbeb922d9dfd0d68f717056683852713a4f31de52a729fa38e83fc  legacy/hag/memory/allocator.h
SHA
)
cat > "$stage/refuse.c" <<'C'
#include <stddef.h>
void *refuse_storage(size_t bytes) {
    (void)bytes;
    return NULL;
}
C
legacy=$stage/legacy
common=(-std=c11 -Os -Wall -Wextra -Werror "-ffile-prefix-map=$stage=/hag"
        -I "$legacy" -I "$legacy/libs/unity" code/tests/hag/slab/main.c
        "$legacy/libs/unity/unity.c" "$legacy/tests/test_memory_slab.c" "$legacy/hag/memory/allocator.c")
approvals=()
for variant in normal fault; do
    flags=()
    if [[ $variant == fault ]]; then flags=(-Dmalloc=refuse_storage "$stage/refuse.c"); fi
    ./dimension cc --host "${common[@]}" "${flags[@]}" -o "$stage/reference"
    "$stage/reference" > "$stage/$variant.txt"
    elf=$stage/$variant.elf
    ./dimension cc --make --large "${common[@]}" "${flags[@]}" -o "$elf"
    approvals+=(--sha256 "$(sha256sum < "$elf" | cut -c1-64)" "$elf")
done
# The bundled placeholder Unity harness always exits zero. Require the
# individual outcomes, including the two tests after the failed assertion.
cat <<'REPORT' | cmp - "$stage/normal.txt"
RUNNING: test_memory_arena_init_destroy ... PASS
RUNNING: test_memory_slab_init_destroy ... PASS
RUNNING: test_memory_slab_invalid_size ... PASS
REPORT
cat <<'REPORT' | cmp - "$stage/fault.txt"
RUNNING: test_memory_arena_init_destroy ... FAIL: /hag/legacy/tests/test_memory_slab.c:25: Values not equal
FAIL
RUNNING: test_memory_slab_init_destroy ... PASS
RUNNING: test_memory_slab_invalid_size ... PASS
REPORT
if [[ ${1:-} == --link-only ]]; then exit 0; fi

: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a large-profile console loader checkout}"
disk=$stage/allocator.img
pin=$(./dimension vessel-loader -o "$disk" "${approvals[@]}")
unset ANOMALOUS_ROOT NIL_SDK NILCC
./dimension vessel-launch --sha256 "$pin" "$disk" \
    "$stage"/{normal,fault,normal}.elf > "$stage/actual"
cat "$stage"/{normal,fault,normal}.txt | cmp - "$stage/actual"
echo 'Three HAG allocator tests matched Linux before, during and after a failed arena allocation.'
