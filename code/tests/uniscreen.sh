#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
host=$(cd "${ANOMALOUS_ROOT:?Set ANOMALOUS_ROOT to a trusted Anomalous checkout with its pinned runtime}" && pwd -P)
revision=$(git -C "$host" rev-parse --verify --end-of-options "${ANOMALOUS_REVISION:-HEAD}^{commit}")
echo "Testing native Uniscreen shortcuts at $revision"
mkdir -p build
work=$(mktemp -d "$PWD/build/uniscreen.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
git -C "$host" archive "$revision" | tar -xf - -C "$work"
ln -s "$host/runtime" "$work/runtime"
unset DISPLAY WAYLAND_DISPLAY
"$sdk/nilcompiler" -q --no-bundle -I "$sdk" -o "$work/compare.nil" \
    code/tests/uniscreen.ny code/anomalous.desk/open.ny "$work/oculus/src/oculus/lambda/desk_actions.ny"
"$sdk/nilinterpreter" --no-ai --strict-bounds "$work/compare.nil" > "$work/keys"
make -C "$work" uniscreen-image
python3 -IB code/tests/uniscreen.py "$work" "$work/keys"
