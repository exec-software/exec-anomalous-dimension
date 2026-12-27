#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# No GUI needed. A closed control must refuse the operation before provider I/O.
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd -P)
root=$(cd "$here/../../.." && pwd -P)
sdk=$(cd "${NIL_SDK:?Set NIL_SDK to the flat host SDK}" && pwd -P)
webview=$(cd "${NILWEBVIEW_SRC:-$root/../exec-nil-framework-webview/src}" && pwd -P)
web=$(cd "${NILWEB_SRC:-$root/../exec-nil-framework-web/src}" && pwd -P)
export NIL_SDK=$sdk NILWEBVIEW_SRC=$webview NILWEB_SRC=$web
work=$(mktemp -d "${TMPDIR:-/tmp}/dimension-html-consumer.XXXXXXXX")
work=$(cd "$work" && pwd -P)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/external project"
cd "$work/external project"
"$root/dimension" stage dimensions anomalous.html anomalous.desk
for unit in html desk; do
    cmp "$root/code/anomalous.$unit/open.ny" "dimensions/anomalous/$unit.ny"
    cmp "$root/code/anomalous.$unit/dimension.nildata" "dimensions/manifests/anomalous.$unit.nildata"
done
printf '%s\n' 'Staged HTML and desk checks passed' > expected
# Newer nilbuild bundles VM programs by default and suffixes native
# executables. Ask for loose NIL to run the same strict interpreter check.
driver_help=$("$sdk/nilbuild" --help)
driver_flags=()
native_suffix=
if [[ $driver_help == *--no-bundle* ]]; then
    driver_flags=(--no-bundle)
    native_suffix=.native
fi
for lang in ny matrix; do
    cp "$here/consumer.$lang" .
    "$root/dimension" build "consumer.$lang" "direct-$lang.nil" anomalous.html anomalous.desk
    "$sdk/nilinterpreter" --no-ai --strict-bounds "direct-$lang.nil" > result
    diff -u expected result
    cat > nil.project.nildata <<PROJECT
nildata 1
object
  schema is "nil.project.v1"
  name is "consumer_$lang"
  entry is "consumer.$lang"
  includePaths is an array
    item is "dimensions"
    item is $(jq -Rn --arg path "$webview" '$path')
    item is $(jq -Rn --arg path "$web" '$path')
  end array
  outputDirectory is "build"
end object
PROJECT
    "$sdk/nilbuild" build --sdk "$sdk" --project nil.project.nildata --target all "${driver_flags[@]}" > build.log 2>&1 || {
        cat build.log >&2
        exit 1
    }
    "$sdk/nilinterpreter" --no-ai --strict-bounds "build/consumer_$lang.nil" > result
    diff -u expected result
    "./build/consumer_$lang$native_suffix" > result
    diff -u expected result
    echo "External $lang project used staged HTML and desk in the strict VM and native executable"
done
