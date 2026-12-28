#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Run under xvfb-run -a dbus-run-session -- on a Linux host with GTK4.
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd -P)
root=$(cd "$here/../../.." && pwd -P)
sdk=$(cd "${NIL_SDK:?Set NIL_SDK to a profile-capable Linux SDK}" && pwd -P)
export NIL_SDK=$sdk
provider=${NILWEBVIEW_PROVIDER:?Set NILWEBVIEW_PROVIDER to the trusted profile provider}
[[ $provider == /* && -f $provider ]] || { echo 'Expected an absolute provider path' >&2; exit 2; }
out=$(mktemp -d "${TMPDIR:-/tmp}/dimension-profile.XXXXXXXX")
trap 'rm -rf -- "$out"' EXIT
"$root/dimension" build "$here/browser.ny" "$out/profile.nil" anomalous.html.profile
"$sdk/nilassembler" -o "$out/profile.o" "$out/profile.nil"
"$sdk/nillinker" -o "$out/profile.native" "$out/profile.o"
python3 -IB "$here/loopback.py" "$provider" "$sdk/nilinterpreter" --no-ai --strict-bounds "$out/profile.nil" --
python3 -IB "$here/loopback.py" "$provider" "$out/profile.native"
