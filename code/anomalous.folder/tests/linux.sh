#!/usr/bin/env bash
# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Opt-in only. Never send input to a caller's graphical session.
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd -P)
root=$(cd "$here/../../.." && pwd -P)
sdk=$(cd "${NIL_SDK:?Set NIL_SDK to a folder-capable Linux SDK with LLVM}" && pwd -P)
export NIL_SDK=$sdk
provider=${NILWEBVIEW_PROVIDER:?Set NILWEBVIEW_PROVIDER to the trusted GTK WebView provider}
[[ $provider == /* && -f $provider ]] || { echo 'Expected an absolute provider path' >&2; exit 2; }
for tool in Xvfb xvfb-run xauth xdotool xprop xsel dbus-run-session python3; do
    command -v "$tool" >/dev/null || { echo "Missing $tool for the Linux folder test" >&2; exit 2; }
done
# WebKit creates Unix sockets below XDG_RUNTIME_DIR, so keep this path short.
out=$(mktemp -d /tmp/dak-folder.XXXXXXXX)
trap 'rm -rf -- "$out"' EXIT
"$root/dimension" build "$here/linux.ny" "$out/linux.nil" anomalous.folder anomalous.html
"$sdk/nilassembler" -o "$out/linux.o" "$out/linux.nil"
"$sdk/nillinker" -o "$out/linux.native" "$out/linux.o"

run_picker() (
    mkdir "$out/$1"
    cd "$out/$1"
    shift
    unset DISPLAY WAYLAND_DISPLAY XAUTHORITY DBUS_SESSION_BUS_ADDRESS XDG_CURRENT_DESKTOP
    export HOME=$PWD TMPDIR=$PWD/tmp XDG_RUNTIME_DIR=$PWD/run XDG_CONFIG_HOME=$PWD/config
    export XDG_CACHE_HOME=$PWD/cache XDG_DATA_HOME=$PWD/data XDG_STATE_HOME=$PWD/state
    mkdir tmp run config cache data state
    export GDK_BACKEND=x11 GSK_RENDERER=cairo GSETTINGS_BACKEND=memory GTK_A11Y=none
    export GTK_USE_PORTAL=0 GIO_USE_VFS=local
    touch display.auth
    if ! xvfb-run -a -f "$PWD/display.auth" -s '-screen 0 1280x900x24' \
        dbus-run-session -- python3 -IB "$here/linux.py" "$@" "$provider" > picker.log 2>&1; then
        cat picker.log >&2
        exit 1
    fi
    grep -Fx 'Mounted WebView and GTK folder checks passed' picker.log
)
run_picker vm "$sdk/nilinterpreter" --no-ai --strict-bounds "$out/linux.nil" --
run_picker native "$out/linux.native"
