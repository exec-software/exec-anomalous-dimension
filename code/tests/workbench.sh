#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
mkdir -p build
work=$(mktemp -d "$PWD/build/test-workbench.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

project="$work/external project"
mkdir -p "$project/code/examples"
cp code/examples/{workbench.ny,studio.nildata} "$project/code/examples/"
cp code/examples/nil.project.nildata "$project/"
./dimension stage "$project/dimensions" anomalous.application anomalous.desk anomalous.settings
if ./dimension stage "$project/dimensions" anomalous.rite >"$work/error" 2>&1; then exit 1; fi
grep -q 'already exists' "$work/error"
if ./dimension stage "$project/bad" anomalous.unknown >"$work/error" 2>&1; then exit 1; fi
[[ ! -e $project/bad ]]
for name in application desk settings; do
    cmp "code/anomalous.$name/open.ny" "$project/dimensions/anomalous/$name.ny"
    cmp "code/anomalous.$name/dimension.nildata" "$project/dimensions/manifests/anomalous.$name.nildata"
done

source code/kit/nilbuild.sh
dimension_nilbuild_options "$sdk"
cd "$project"
"$sdk/nilbuild" check --sdk "$sdk" --project nil.project.nildata >"$work/check.log"
"$sdk/nilbuild" build --sdk "$sdk" --project nil.project.nildata "${nilbuild_flags[@]}" >"$work/build.log" 2>&1 || {
    cat "$work/build.log" >&2
    exit 1
}
mkdir -m 700 state
run_view() {
    local action=$1
    shift
    "$sdk/nilinterpreter" --no-ai --strict-bounds build/workbench.nil -- "$action" "$PWD/state" "$@"
}
[[ $(run_view create default) == 'default  example.studio  edit' ]]
[[ $(run_view select a2e focus) == 'a2e  example.studio  focus' ]]
[[ $(run_view show default) == 'default  example.studio  edit' ]]
[[ $(run_view show named.review) == 'named.review  example.studio  edit' ]]
[[ $(run_view show a2e) == 'a2e  example.studio  focus' ]]
cp state/settings.bin "$work/saved"
if run_view select a2e unknown >"$work/out" 2>"$work/error"; then exit 1; fi
grep -q 'Unknown view' "$work/error"
cmp state/settings.bin "$work/saved"
# The newer package no longer offers the remembered ID. Revalidate it.
sed -i 's/id is "focus"/id is "concentrate"/' code/examples/studio.nildata
if run_view show a2e >"$work/out" 2>"$work/error"; then exit 1; fi
grep -q 'Unknown view' "$work/error"
cmp state/settings.bin "$work/saved"
[[ $(run_view select a2e concentrate) == 'a2e  example.studio  concentrate' ]]
echo 'External NIL project restored desk views across processes and isolated three profiles'
