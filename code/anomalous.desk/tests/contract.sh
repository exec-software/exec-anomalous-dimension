#!/bin/sh
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -eu
root=$(cd "$(dirname "$0")/../../.." && pwd)
sdk=$(cd "${NIL_SDK:?Set NIL_SDK to a flat host SDK with LLVM}" && pwd)
unit="$root/code/anomalous.desk"
out=$(mktemp -d "${TMPDIR:-/tmp}/dimension-desk.XXXXXX")
out=$(cd "$out" && pwd)
trap 'rm -rf "$out"' EXIT
trap 'exit 1' HUP INT TERM

compile() {
    "$sdk/nilcompiler" --quiet --sdk-path "$sdk/nilstd" "$@"
}

# Check the opt-in module against the same reach rules as the release kit.
cd "$root"
"$sdk/nilcompiler" --sdk-path "$sdk/nilstd" --analyze "$unit/open.ny" > "$out/report.json"
jq -e --arg file "$unit/open.ny" \
    '.reflection.declarations |= map(select(.source_path == $file))' \
    "$out/report.json" > "$out/anomalous.desk.json"
if [ -f code/kit/cli.ny ]; then
    compile --no-bundle -o "$out/kit.nil" code/kit/cli.ny code/kit/manifest.ny
    "$sdk/nilinterpreter" --no-ai --strict-bounds "$out/kit.nil" -- check "" "$out" anomalous.desk v1-rc.1
else
    # Standalone source trees may predate the catalog CLI.
    "$sdk/nilcompiler" --to-json "$unit/dimension.nildata" > "$out/manifest.json"
    jq -e --slurpfile manifest "$out/manifest.json" '
        $manifest[0] as $m | .success and .reflection.semantic_checked and
        (.reflection.truncated == false) and $m.name == "anomalous.desk" and
        $m.version == "v1-rc.1" and
        ([.reflection.declarations[] | select(.kind == "function" and .is_public) |
            .qualified_name] | sort) == ($m.reach.proven | map("anomalous::desk::" + .) | sort)
    ' "$out/anomalous.desk.json" >/dev/null
    echo "checked anomalous.desk exports (standalone)"
fi

cd "$out"
for language in ny matrix; do
    source="$unit/tests/desk.$language"
    compile --no-bundle -o "$language.nil" "$source" "$unit/open.ny"
    "$sdk/nilinterpreter" --no-ai --strict-bounds "$language.nil" > "$language.vm.log"
    compile --native -o "$language.native" "$source" "$unit/open.ny"
    "./$language.native" > "$language.native.log"
    cmp "$language.vm.log" "$language.native.log"
    case "$language" in
        ny) grep -Fx 'Desk strip checks passed' "$language.vm.log" ;;
        matrix) grep -Fx 'Matrix desk checks passed' "$language.vm.log" ;;
    esac
done
