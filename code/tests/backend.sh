#!/bin/sh
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -eu

cd "$(dirname "$0")/../.."
sdk=${NIL_SDK:-.execute/toolchain/nil-sdk/bin}
mkdir -p build/backend

run_document() {
    artifact="build/backend/$1.nil"
    "$sdk/nilcompiler" --quiet --no-stdlib --no-bundle -o "$artifact" \
        "$2" code/anomalous.document/open.ny
    output=$("$sdk/nilinterpreter" --no-ai "$artifact")
    if [ "$output" != "$3" ]; then
        printf '%s\n' "$2: unexpected output" "$output" >&2
        exit 1
    fi
    printf '%s\n' "$output"
}

run_document checks code/tests/backend/document.ny "document checks passed"
run_document document code/examples/document.matrix "Saved revision 2. Newer edits remain unsaved."
