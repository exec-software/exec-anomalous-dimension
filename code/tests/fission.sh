#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
cd "$(dirname "$0")/../.."
export NIL_SDK="${NIL_SDK:-$PWD/.execute/toolchain/nil-sdk/bin}"
declaration="${FISSION_ROOT:-../exec-anomalous-reliquary-fission}/code/fission.nildata"
if [[ ! -f $declaration ]]; then
    echo 'Set FISSION_ROOT to the exec-anomalous-reliquary-fission checkout' >&2
    exit 1
fi

mkdir -p build
work=$(mktemp -d "$PWD/build/test-fission.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

# Fission supplies a declaration only. Build exclusively from kit sources.
./dimension build code/examples/fission.ny "$work/example.nil" anomalous.admission >/dev/null
run_example() {
    "$NIL_SDK/nilinterpreter" --no-ai --strict-bounds "$work/example.nil" -- "$1"
}
cat > "$work/expected" <<'OUTPUT'
Fission host status is public.
Read-only status approved for guest-1. The sample snapshot shows a paused guest.
Checked separate approvals for start, pause, resume and shutdown.
No guest provider was called.
OUTPUT
run_example "$declaration" > "$work/result"
diff -u "$work/expected" "$work/result"
cat "$work/result"

# Change independent copies. A package cannot grant itself a different
# operation or merge read-only status and lifecycle control.
reject_change() {
    local original=$1 replacement=$2 reason=$3
    local pattern=${original//./\\.}
    sed "s/\"$pattern\"/\"$replacement\"/g" "$declaration" > "$work/changed.nildata"
    if cmp -s "$declaration" "$work/changed.nildata"; then
        echo "Missing expected Fission field $original" >&2
        exit 1
    fi
    if run_example "$work/changed.nildata" > "$work/output" 2> "$work/error"; then
        echo "Accepted an unexpected Fission declaration for $original" >&2
        exit 1
    fi
    grep -Fq "$reason" "$work/error"
    [[ ! -s "$work/output" ]]
}
reject_change 'fission.vm.status.read' 'fission.vm.start' 'Guest status contract changed.'
reject_change 'fission.vm.pause' 'fission.vm.resume' 'Unexpected lifecycle contract for pause.'
reject_change 'org.anomalous.fission.host' 'org.anomalous.fission.other' 'Unexpected host status contract.'
