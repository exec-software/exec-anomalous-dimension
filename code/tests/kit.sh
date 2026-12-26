#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
NIL_SDK=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK
mkdir -p build
work=$(mktemp -d "$PWD/build/test-kit.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

"$NIL_SDK/nilcompiler" -q --no-bundle -I "$NIL_SDK" -o "$work/test.nil" \
    code/tests/manifest.ny code/kit/manifest.ny
"$NIL_SDK/nilinterpreter" --strict-bounds --no-ai "$work/test.nil"
./dimension check
./dimension build code/examples/reflect.ny "$work/reflect.nil" --reflect
[[ $("$NIL_SDK/nilinterpreter" --no-ai "$work/reflect.nil") == proven ]]
./dimension list > "$work/list"
awk '{print $1, $2}' "$work/list" > "$work/catalog"
awk '{print $1, $2}' code/kit/catalog > "$work/expected-catalog"
diff -u "$work/expected-catalog" "$work/catalog"
./dimension json anomalous.rite > "$work/rite.json"
"$NIL_SDK/nilcompiler" --to-json code/anomalous.rite/dimension.nildata > "$work/expected"
diff -u "$work/expected" "$work/rite.json"
[[ $(./dimension reach anomalous.rite session_input_read) == proven ]]
for name in port_declare endpoint_send endpoint_receive; do
    [[ $(./dimension reach anomalous.rite "$name") == proven ]]
done
[[ $(./dimension reach anomalous.rite input_read) == specified ]]
./dimension show anomalous.warrant > "$work/warrant"
grep -q 'open  attendance alone' "$work/warrant"

expect_error() {
    local message=$1
    shift
    if "$@" > "$work/output" 2>&1; then
        echo "Unexpected success: $*" >&2
        exit 1
    fi
    if ! grep -Fq "$message" "$work/output"; then
        cat "$work/output" >&2
        echo "Expected '$message' from $*" >&2
        exit 1
    fi
}
expect_error unknown ./dimension reach anomalous.rite console
expect_error 'requires the hosted' ./dimension build code/examples/reflect.ny "$work/rejected.o" --reflect
expect_error 'invalid dimension name' ./dimension show anomalous.../oops
expect_error 'unknown dimension' ./dimension show anomalous.absent

# Check the public build command as an external developer, including spaces
# in paths and keeping the previous output when compilation fails.
cp code/examples/hello.matrix "$work/my app.matrix"
kit=$PWD/dimension
(
    cd "$work"
    "$kit" build "my app.matrix" "my app.nil" anomalous.warrant
    cp "my app.nil" saved.nil
    [[ $("$NIL_SDK/nilinterpreter" --no-ai "my app.nil") == 'Queue the outward action for review.' ]]
    echo 'not Ny source' > invalid.ny
    if "$kit" build invalid.ny "my app.nil" anomalous.warrant >log 2>&1; then exit 1; fi
    cmp saved.nil "my app.nil"
)

# Exercise drift detection in a separate tree. No test rewrites a user file.
cp dimension "$work/"
mkdir -p "$work/code"
cp -R code/kit code/anomalous.rite "$work/code/"
echo 'anomalous.rite v2' > "$work/code/kit/catalog"
expect_error 'version differs' "$work/dimension" check
echo 'anomalous.rite v1' > "$work/code/kit/catalog"
rm "$work/code/anomalous.rite/open.h"
expect_error 'C interop' "$work/dimension" check
cp code/anomalous.rite/open.h "$work/code/anomalous.rite/"
sed -i 's/^pub fn task_yield/fn task_yield/' "$work/code/anomalous.rite/open.ny"
expect_error 'missing public function task_yield' "$work/dimension" check
sed -i 's/^fn task_yield/pub fn extra/' "$work/code/anomalous.rite/open.ny"
expect_error 'unlisted public function extra' "$work/dimension" check
echo "CLI, external build and compiler reflection checks passed"
