#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# An empty provider path and an invalid handle never need a desktop.
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd -P)
root=$(cd "$here/../../.." && pwd -P)
sdk=$(cd "${NIL_SDK:?Set NIL_SDK to a profile-capable Linux SDK}" && pwd -P)
export NIL_SDK=$sdk
. "$root/code/anomalous.html/sources.sh"
dimension_web_sources "$root"
out=$(mktemp -d "${TMPDIR:-/tmp}/dimension-profile-consumer.XXXXXXXX")
trap 'rm -rf -- "$out"' EXIT
mkdir "$out/external project"
cd "$out/external project"
"$root/dimension" stage dimensions anomalous.html.profile
cmp "$root/code/anomalous.html/open.ny" dimensions/anomalous/html.ny
cmp "$root/code/anomalous.html.profile/open.ny" dimensions/anomalous/html/profile.ny
for name in anomalous.html anomalous.html.profile; do
    cmp "$root/code/$name/dimension.nildata" "dimensions/manifests/$name.nildata"
done
echo 'Profile mount refused invalid inputs and exposed the base HTML control' > expected
for lang in ny matrix; do
    cp "$here/consumer.$lang" .
    "$root/dimension" build "consumer.$lang" "direct-$lang.nil" anomalous.html.profile anomalous.html
    "$sdk/nilinterpreter" --no-ai --strict-bounds "direct-$lang.nil" > direct
    diff -u expected direct
    "$sdk/nilcompiler" -q --no-bundle -I dimensions -I "$webview" -I "$web" -I "$sdk" \
        -o staged.nil "consumer.$lang"
    "$sdk/nilinterpreter" --no-ai --strict-bounds staged.nil > result
    diff -u expected result
    "$sdk/nilassembler" -o staged.o staged.nil
    "$sdk/nillinker" -o staged.native staged.o
    ./staged.native > result
    diff -u expected result
    echo "External $lang profile checks passed in the strict VM and native client"
done
