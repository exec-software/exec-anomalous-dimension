#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
mkdir -p build
work=$(mktemp -d "$PWD/build/test-applications.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

exercise() {
    local source=$1 expected=$2
    shift 2
    ./dimension build "$source" "$work/program.nil" "$@" >/dev/null
    "$sdk/nilinterpreter" --no-ai --strict-bounds "$work/program.nil" > "$work/result"
    printf '%s\n' "$expected" > "$work/expected"
    diff -u "$work/expected" "$work/result"
    cat "$work/result"
}

exercise code/tests/application.ny 'application checks passed' anomalous.application anomalous.settings
exercise code/examples/card-settings.matrix 'Keyboard preferences / inline / keyboard-1
Requires keyboard.read
Requires layout.read' anomalous.application
./dimension reactor code/examples/card-settings.nildata "keyboard preferences" >"$work/card"
grep -Fxq '    settings  inline  preferences  Keyboard preferences' "$work/card"
grep -Fxq '    launch  single' "$work/card"
./dimension palette code/examples/card-settings.nildata preferences >"$work/palette"
[[ $(<"$work/palette") == 'place.example.keyboard.shortcuts  Place Shortcuts' ]]
sed 's/route is "inline"/route is "unknown"/' code/examples/card-settings.nildata >"$work/invalid-card"
if ./dimension reactor "$work/invalid-card" >"$work/menu" 2>"$work/error"; then exit 1; fi
grep -Fq 'invalid card settings' "$work/error"
[[ ! -s "$work/menu" ]]
exercise code/tests/settings.ny 'settings checks passed' anomalous.settings
./code/tests/persistence.sh
./code/tests/workbench.sh
exercise code/anomalous.desk/tests/desk.ny 'Desk strip checks passed' anomalous.desk
exercise code/anomalous.desk/tests/desk.matrix 'Matrix desk checks passed' anomalous.desk
exercise code/examples/settings.matrix 'Editor theme is dark.' anomalous.settings
exercise code/examples/studio.matrix 'example.studio.export / export-text -> text/plain
Requires note.read
Requires text.export
Plan only. No capabilities granted.' anomalous.application

./dimension build code/examples/tools.ny "$work/count.nil" anomalous.application >/dev/null
[[ $("$sdk/nilinterpreter" --no-ai --strict-bounds "$work/count.nil" -- "one two   three") == 3 ]]
[[ $("$sdk/nilinterpreter" --no-ai --strict-bounds "$work/count.nil" -- "") == 0 ]]

# Read data only. Check paths outside the kit and a headless-only package.
kit=$PWD/dimension
cp code/examples/studio.nildata "$work/my studio.nildata"
(cd "$work" && "$kit" reactor "my studio.nildata") >"$work/menu"
grep -Fq 'view  edit (default)' "$work/menu"
grep -Fq 'view  focus' "$work/menu"
grep -Fq 'headless  example.studio.export' "$work/menu"
grep -Fxq '    property  theme  string  Preferred writing theme.' "$work/menu"
./dimension reactor code/examples/studio.nildata THEME >"$work/properties"
grep -Fq 'card  example.studio.editor' "$work/properties"
if grep -Eq 'studio.preview|studio.export' "$work/properties"; then exit 1; fi
[[ $(grep -c '^  card  ' "$work/menu") == 2 ]]
./dimension reactor code/examples/studio.nildata PROOFREAD > "$work/hits"
grep -Fq 'card  example.studio.preview' "$work/hits"
if grep -Eq 'studio.editor|studio.export' "$work/hits"; then exit 1; fi
./dimension reactor code/examples/tools.nildata > "$work/tools"
grep -Fq 'headless  example.tools.count' "$work/tools"
if grep -Eq '^  (view|card)  ' "$work/tools"; then exit 1; fi
sed 's/default is true/mine is true/' code/examples/studio.nildata > "$work/invalid.nildata"
if ./dimension reactor "$work/invalid.nildata" > "$work/output" 2>"$work/error"; then exit 1; fi
grep -Fq 'invalid shipped view' "$work/error"
[[ ! -s "$work/output" ]]
# Free placement belongs to a personal Lambda field, including for a view
# containing only one card. Both CLI paths must fail without partial output.
sed 's/arrangement is "stack"/arrangement is "free"/' code/examples/studio.nildata > "$work/field.nildata"
for inspect in reactor palette; do
    if ./dimension "$inspect" "$work/field.nildata" > "$work/output" 2>"$work/error"; then exit 1; fi
    grep -Fq 'free positioning belongs to the host field' "$work/error"
    [[ ! -s "$work/output" ]]
done
for unit in anomalous.application anomalous.desk anomalous.settings; do
    if ./dimension build code/examples/studio.matrix "$work/fail.o" "$unit" >"$work/error" 2>&1; then exit 1; fi
    grep -Fq 'requires the hosted NIL runtime' "$work/error"
    [[ ! -e $work/fail.o ]]
done
echo 'Reactor inspection and hosted build profiles passed'
