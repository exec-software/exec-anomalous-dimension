# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# $1 is the kit root. Keep an explicit source path authoritative, even if
# invalid. A renamed checkout can coexist with its older local spelling.
dimension_web_sources() {
    webview=${NILWEBVIEW_SRC:-"$1/../exec-nilf-webview/src"}
    web=${NILWEB_SRC:-"$1/../exec-nilf-web/src"}
    if [ -z "${NILWEBVIEW_SRC:-}" ] && [ ! -e "$1/../exec-nilf-webview" ]; then
        webview="$1/../exec-nil-framework-webview/src"
    fi
    if [ -z "${NILWEB_SRC:-}" ] && [ ! -e "$1/../exec-nilf-web" ]; then
        web="$1/../exec-nil-framework-web/src"
    fi
    case $webview in /*) [ -d "$webview/nilwebview" ] ;; *) false ;; esac || {
        echo 'Set NILWEBVIEW_SRC to the absolute WebView source directory' >&2
        return 1
    }
    case $web in /*) [ -d "$web/nilweb/template" ] ;; *) false ;; esac || {
        echo 'Set NILWEB_SRC to the absolute nil-web source directory' >&2
        return 1
    }
}
