#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Exercise the exact distribution, with no access to the checkout's config.
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
mkdir -p build
stage=$(mktemp -d "$PWD/build/distribution.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
archive=$(./code/tests/package.sh)
cp "$archive" "$stage/first.tar.gz"
./code/tests/package.sh >/dev/null
cmp "$archive" "$stage/first.tar.gz"
tar -xzf "$archive" -C "$stage"
(
    cd "$stage/exec-anomalous-dimension-$(<VERSION)"
    [[ ! -e .git && ! -e .execute/project.nildata && ! -e build && ! -e .execute/toolchain/nil-sdk ]]
    unset NIL_SDK ANOMALOUS_ROOT
    # Any attempt to fetch during either setup must fail.
    export GIT_ALLOW_PROTOCOL=''
    ./code/tests/bootstrap.sh
    NIL_SDK="$sdk" ./setup.sh --offline
    ./setup.sh --offline
    [[ -f .execute/toolchain/execute/build/execute.nil ]]
    .execute/toolchain/execute/scripts/execute.sh sdk status
    .execute/toolchain/execute-project-graph/scripts/nilspanner.sh help
    [[ -f .execute/toolchain/execute-project-graph/build/nilspanner.nil ]]
    make NIL_SDK="$PWD/.execute/toolchain/nil-sdk/bin" ANOMALOUS_ROOT= check
)
printf 'Reproducible archive verified: %s\n' "$archive"
