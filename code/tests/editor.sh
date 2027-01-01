#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
case ${DIMENSION_EDITOR_NATIVE:-0} in
    0|1) ;;
    *) echo 'DIMENSION_EDITOR_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
if [[ ${1:-} == --if-supported && ${DIMENSION_EDITOR_NATIVE:-0} == 0 ]]; then
    . code/kit/editor.sh
    if dimension_legacy_editor_sdk "$sdk"; then
        echo "Skipped editor consumers on NIL 167ae3a (no verified rooted I/O)"
        exit 0
    fi
fi
mkdir -p build
work=$(mktemp -d "$PWD/build/test-editor.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

./dimension stage "$work/include" anomalous.editor >/dev/null
cmp code/anomalous.editor/open.ny "$work/include/anomalous/editor.ny"
cmp code/anomalous.editor/dimension.nildata "$work/include/manifests/anomalous.editor.nildata"
cp code/anomalous.editor/tests/editor.ny "$work/client.ny"
"$sdk/nilcompiler" -q --no-bundle -I "$work/include" -I "$sdk" -o "$work/ny.nil" "$work/client.ny"
./dimension build code/examples/editor.matrix "$work/matrix.nil" anomalous.editor >/dev/null

# Each consumer gets its own root. Only the Ny test requires refusal fixtures.
check_consumer() {
    local language=$1 run=$2
    shift 2
    local directory="$work/$language-$run"
    mkdir "$directory"
    if [[ $language == ny ]]; then
        printf untouched > "$directory.symlink"
        printf untouched > "$directory.hardlink"
        ln -s "$directory.symlink" "$directory/symlink.txt"
        ln "$directory.hardlink" "$directory/hardlink.txt"
        head -c 1048577 /dev/zero | tr '\000' x > "$directory/oversized.txt"
    fi
    "$@" "$directory" > "$directory.log"
    if [[ $language == ny ]]; then
        [[ -L $directory/symlink.txt && $directory/symlink.txt -ef $directory.symlink ]]
        [[ ! -L $directory/hardlink.txt && $directory/hardlink.txt -ef $directory.hardlink ]]
        cmp "$directory.symlink" <(printf untouched)
        cmp "$directory.hardlink" <(printf untouched)
        cmp "$directory/oversized.txt" <(head -c 1048577 /dev/zero | tr '\000' x)
    else
        [[ -f $directory/note.md && ! -L $directory/note.md ]]
        cmp "$directory/note.md" <(printf 'First line\ncafé 世界\n')
    fi
}

for language in ny matrix; do
    case $language in
        ny) expected='editor checks passed' ;;
        matrix) expected='Editor saved UTF-8 text.' ;;
    esac
    check_consumer "$language" vm "$sdk/nilinterpreter" --strict-bounds --no-ai --memory-mode=safe "$work/$language.nil" --
    diff -u <(printf '%s\n' "$expected") "$work/$language-vm.log"
    cat "$work/$language-vm.log"
    if [[ ${DIMENSION_EDITOR_NATIVE:-0} == 1 ]]; then
        "$sdk/nilassembler" -o "$work/$language.o" "$work/$language.nil"
        "$sdk/nillinker" -o "$work/$language" "$work/$language.o"
        check_consumer "$language" native "$work/$language"
        diff -u "$work/$language-vm.log" "$work/$language-native.log"
        echo "Native $language editor checks matched the interpreter"
    fi
done
