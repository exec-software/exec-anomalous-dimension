#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
case ${DIMENSION_PRESENTATION_NATIVE:-0} in
    0|1) ;;
    *) echo 'DIMENSION_PRESENTATION_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
mkdir -p build
work=$(mktemp -d "$PWD/build/test-presentation.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
unit=code/anomalous.presentation
./dimension stage "$work/include" anomalous.presentation >/dev/null
cmp "$unit/open.ny" "$work/include/anomalous/presentation.ny"
cmp "$unit/dimension.nildata" "$work/include/manifests/anomalous.presentation.nildata"

# The CLI runs the packaged example. The two consumers import from a
# developer's staged include directory without the checkout on the search path.
./dimension presentation >"$work/example"
printf '%s\n' 'Atom presentation ready.' | cmp - "$work/example"
cp "$unit"/tests/presentation.{ny,matrix} "$work/"
cd "$work"
for language in ny matrix; do
    "$sdk/nilcompiler" -q --no-bundle -I include -I "$sdk" -o "$language.nil" "presentation.$language"
    "$sdk/nilinterpreter" --strict-bounds --no-ai --memory-mode=safe "$language.nil" >"$language.vm"
    printf '%s\n' 'Atom presentation checks passed.' | cmp - "$language.vm"
    if [[ ${DIMENSION_PRESENTATION_NATIVE:-0} == 1 ]]; then
        "$sdk/nilassembler" -o "$language.o" "$language.nil"
        "$sdk/nillinker" -o "$language.native" "$language.o"
        "./$language.native" >"$language.out"
        cmp "$language.vm" "$language.out"
        echo "Native $language presentation checks matched the interpreter"
    fi
done
echo 'Atom presentation passed the CLI and staged Ny and Matrix checks'
