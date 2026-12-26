#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail

if [[ -z ${HIVE_SDK:-} || ! -x $HIVE_SDK/nilcompiler || ! -x $HIVE_SDK/nilinterpreter ]]; then
    echo 'Set HIVE_SDK to the Hivemind SDK directory containing nilcompiler and nilinterpreter.' >&2
    exit 2
fi
export NIL_SDK
NIL_SDK=$(cd -- "$HIVE_SDK" && pwd -P)
code=$(cd -- "$(dirname "$0")/.." && pwd -P)
work=$(mktemp -d "${TMPDIR:-/tmp}/dimension-hive.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

# The .hvb file is graph source. Compiling it requires no Python tooling.
(
    cd "$work"
    "$NIL_SDK/nilcompiler" -q --no-bundle --no-stdlib -o review.nil \
        "$code/anomalous.warrant/open.ny" "$code/tests/hivemind/review.hvb" \
        "$code/tests/hivemind/main.ny"
    "$NIL_SDK/nilinterpreter" --no-ai --strict-bounds review.nil > actual
    printf '%s\n' 'Hivemind counted one grantable refusal' > expected
    diff -u expected actual
    cat actual
)
