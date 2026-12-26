#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Exercise the kit inside the OS's own inspected, freestanding Ny vessel.
set -euo pipefail
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to an Anomalous checkout with its pinned runtime}"
host=$(cd "$ANOMALOUS_ROOT" && pwd -P)
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/vessel.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
revision=$(git -C "$host" rev-parse --verify --end-of-options "${ANOMALOUS_REVISION:-HEAD}^{commit}")
echo "Testing the Ny vessel at $revision"
git -C "$host" archive "$revision" | tar -x -C "$stage"
ln -s "$host/runtime" "$stage/runtime"
vessel="$stage/vessels/anomalous-ny-vessel/vessel.ny"
# Only the mode cell and bounded text comparator stay fixture-local.
# Route all seven rite calls through the same sources an application uses.
for operation in console_write input_read yield display_fill port_declare endpoint_send endpoint_receive; do
    grep -Fq "fn anomalous_rite_$operation(" "$vessel" || {
        echo "Vessel at $revision lacks the expected $operation binding" >&2
        exit 1
    }
done
sed -E '
    /^import anomalous[.]vessel_reply$/a import anomalous.rite
    /^@interop\("host"\)$/ {
        N
        /fn anomalous_rite_(console_write|input_read|yield|display_fill|port_declare|endpoint_send|endpoint_receive)\(/ {
            N
            d
        }
    }
    s/anomalous_rite_console_write\(/anomalous.rite::console_write(/g
    s/anomalous_rite_input_read\(/anomalous.rite::session_input_read(/g
    s/anomalous_rite_yield\(/anomalous.rite::task_yield(/g
    s/anomalous_rite_(display_fill|port_declare|endpoint_send|endpoint_receive)\(/anomalous.rite::\1(/g
' "$vessel" > "$vessel.new"
printf '\n' >> "$vessel.new"
cat code/anomalous.rite/open.ny >> "$vessel.new"
mv "$vessel.new" "$vessel"
# The OS's source inspector expects direct calls in main. Require the same
# ordering through the wrappers, keeping the exact native import allowlist,
# layout, runtime pins, kernel, and transcript oracle unchanged.
inspector="$stage/tools/xtask/src/ny_vessel_artifact.rs"
sed -i '
    s/symbol == "anomalous_rite_yield"/symbol == "anomalous__rite__task_yield"/
    s/calls.next() != Some("anomalous_rite_console_write")/calls.next() != Some("anomalous__rite__console_write")/
' "$inspector"
grep -Fq 'symbol == "anomalous__rite__task_yield"' "$inspector"
grep -Fq 'calls.next() != Some("anomalous__rite__console_write")' "$inspector"
make -C "$stage" ny-vessel-smoke
# Also verify that the VM edition used to assemble the image really did
# call each wrapper. A retained private declaration is not sufficient.
for operation in console_write session_input_read task_yield display_fill port_declare endpoint_send endpoint_receive; do
    grep -Eq "^[[:space:]]*CALL[[:space:]]+anomalous__rite__${operation}[[:space:]]" \
        "$stage/build/ny-vessel/vessel.nil" || {
        echo "Missing compiled call to anomalous.rite::$operation" >&2
        exit 1
    }
done
cp "$stage/build/qemu_ny_vessel.log" build/qemu_ny_vessel.log
