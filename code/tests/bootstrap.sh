#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Test source discovery without contacting GitHub or using personal Git config.
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
work=$(cd "$work" && pwd -P)
kit="$work/test kit"
mkdir "$kit"
cp setup.sh "$kit/"
unset NIL_SDK NILWEB_SRC NILWEBVIEW_SRC GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_ALLOW_PROTOCOL=file GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$work/gitconfig"
git config --file "$GIT_CONFIG_GLOBAL" user.name Fixture
git config --file "$GIT_CONFIG_GLOBAL" user.email fixture@example.invalid
git config --file "$GIT_CONFIG_GLOBAL" "url.file://$work/framework.insteadOf" https://github.com/exec-software/exec-nilf.git

# Advance the source past the parent's gitlink so a floating clone fails.
git init -q "$work/unit"
echo first > "$work/unit/version"
git -C "$work/unit" add version
git -C "$work/unit" commit -qm first
pin=$(git -C "$work/unit" rev-parse HEAD)
git init -q "$work/framework"
mkdir "$work/framework/scripts"
touch "$work/framework/scripts/build-sdk.sh" "$work/framework/nilf.units.json"
chmod +x "$work/framework/scripts/build-sdk.sh"
git -C "$work/framework" submodule add -q "$work/unit" nilcompiler
git -C "$work/framework" add scripts nilf.units.json
git -C "$work/framework" commit -qm parent
echo next > "$work/unit/version"
git -C "$work/unit" commit -qam next

runtime="$kit/.execute/runtime"
current="$runtime/exec-nilf"
legacy="$runtime/exec-nil-framework"
expect_hint() {
    local hint=$1
    shift
    if "$kit/setup.sh" "$@" >"$work/out" 2>&1; then echo 'Unexpected setup success' >&2; exit 1; fi
    grep -Fq "$hint" "$work/out" || { cat "$work/out" >&2; exit 1; }
}
for flag in --offline --no-clone; do
    expect_hint 'set NIL_SDK' "$flag"
    [[ ! -e $current ]]
done
expect_hint 'cd .execute/runtime/exec-nilf &&'
[[ $(git -C "$current/nilcompiler" rev-parse HEAD) == "$pin" ]]
git -C "$current" submodule deinit -q -- nilcompiler
expect_hint 'submodule update --init --recursive' --offline
expect_hint 'submodule update --init --recursive'
[[ ! -e $current/nilcompiler/version ]]
mv "$current" "$legacy"
expect_hint 'git -C .execute/runtime/exec-nil-framework submodule update'
[[ ! -e $current ]]

# Resolve both web components independently. A broken explicit path is an error.
source code/anomalous.html/sources.sh
mkdir -p "$work/exec-nil-framework-web/src/nilweb/template" "$work/exec-nil-framework-webview/src/nilwebview"
dimension_web_sources "$kit"
[[ $web == */exec-nil-framework-web/src && $webview == */exec-nil-framework-webview/src ]]
mkdir -p "$work/exec-nilf-web/src/nilweb/template"
dimension_web_sources "$kit"
[[ $web == */exec-nilf-web/src && $webview == */exec-nil-framework-webview/src ]]
mkdir -p "$work/exec-nilf-webview/src/nilwebview"
dimension_web_sources "$kit"
[[ $webview == */exec-nilf-webview/src ]]
NILWEB_SRC="$work/exec-nil-framework-web/src" dimension_web_sources "$kit"
[[ $web == */exec-nil-framework-web/src ]]
if NILWEBVIEW_SRC="$work/missing" dimension_web_sources "$kit" 2>/dev/null; then exit 1; fi
echo 'Verified recursive pinned setup, offline and legacy checkouts, and web source selection'
