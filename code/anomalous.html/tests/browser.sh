#!/bin/sh
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Run on a graphical session or under xvfb-run -a on Linux.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
siblings=$(cd "$here/../../../.." && pwd)
sdk=$(cd "${NIL_SDK:?Set NIL_SDK to the flat host SDK with LLVM and WebView mount}" && pwd)
webview=${NILWEBVIEW_SRC:-"$siblings/exec-nil-framework-webview/src"}
web=${NILWEB_SRC:-"$siblings/exec-nil-framework-web/src"}
case "${NILWEBVIEW_PROVIDER:-}" in
    /*) test -f "$NILWEBVIEW_PROVIDER" || { echo "Provider is missing: $NILWEBVIEW_PROVIDER" >&2; exit 2; } ;;
    *) echo "Set NILWEBVIEW_PROVIDER to the absolute path of a trusted browser provider" >&2; exit 2 ;;
esac

out=$(mktemp -d "${TMPDIR:-/tmp}/dimension-html.XXXXXX")
trap 'rm -rf "$out"' EXIT
"$sdk/nilcompiler" --quiet --sdk-path "$sdk/nilstd" --no-bundle \
    -I "$webview" -I "$web" -o "$out/browser.nil" \
    "$here/../open.ny" "$here/browser.ny"
cd "$out"
run_browser() {
    python3 -IB "$here/loopback.py" "$@" "$NILWEBVIEW_PROVIDER" "$here/../examples" > result || { cat result; return 1; }
    cat result
    grep -Fxq 'Standalone and embedded HTML and NYHTML browser checks passed' result
}
run_browser "$sdk/nilinterpreter" --no-ai --strict-bounds browser.nil --
"$sdk/nilassembler" -o browser.o browser.nil
"$sdk/nillinker" -o browser.native browser.o
run_browser ./browser.native
