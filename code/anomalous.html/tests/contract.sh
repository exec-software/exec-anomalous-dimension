#!/bin/sh
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# The core kit deliberately pins its release set. Check this opt-in module
# independently, including its imports, without editing the release catalog.
set -eu
root=$(cd "$(dirname "$0")/../../.." && pwd)
sdk=$(cd "${NIL_SDK:?Set NIL_SDK to a flat host SDK}" && pwd)
webview=${NILWEBVIEW_SRC:-"$root/../exec-nil-framework-webview/src"}
web=${NILWEB_SRC:-"$root/../exec-nil-framework-web/src"}
out=$(mktemp -d "${TMPDIR:-/tmp}/dimension-html-check.XXXXXX")
trap 'rm -rf "$out"' EXIT
unit="$root/code/anomalous.html"
"$sdk/nilcompiler" --sdk-path "$sdk/nilstd" -I "$webview" -I "$web" \
    --analyze "$unit/open.ny" > "$out/report.json"
# Imports also appear in the compiler's reflection. Select by source path
# before comparing the module name so a renamed export cannot disappear.
jq -e --arg file "$unit/open.ny" \
    '.reflection.declarations |= map(select(.source_path == $file))' \
    "$out/report.json" > "$out/anomalous.html.json"
"$sdk/nilcompiler" --quiet --sdk-path "$sdk/nilstd" -I "$webview" -I "$web" \
    --native -o "$out/local" "$unit/examples/local.matrix" "$unit/open.ny"
# Source checkouts from before the CLI landed can still verify their own
# exports. Use the kit's full schema and reach checks whenever present.
cd "$root"
if [ ! -f code/kit/cli.ny ]; then
    "$sdk/nilcompiler" --to-json "$unit/dimension.nildata" > "$out/manifest.json"
    jq -e --slurpfile manifest "$out/manifest.json" '
        $manifest[0] as $m | .success and .reflection.semantic_checked and
        (.reflection.truncated == false) and $m.name == "anomalous.html" and
        $m.version == "v1-rc.1" and
        ([.reflection.declarations[] | select(.kind == "function" and .is_public) |
            .qualified_name] | sort) == ($m.reach.proven | map("anomalous::html::" + .) | sort)
    ' "$out/anomalous.html.json" >/dev/null
    echo "checked anomalous.html exports (standalone)"
    exit 0
fi
"$sdk/nilcompiler" --quiet --no-bundle --sdk-path "$sdk/nilstd" \
    -o "$out/kit.nil" code/kit/cli.ny code/kit/manifest.ny
"$sdk/nilinterpreter" --no-ai --strict-bounds "$out/kit.nil" -- check "" "$out" anomalous.html v1-rc.1
