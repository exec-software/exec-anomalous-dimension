#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# The OS inspects a fixed unsigned program. Never launch the inspected edition.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
os=$(cd "${ANOMALOUS_ROOT:?Set ANOMALOUS_ROOT to a trusted Anomalous checkout}" && pwd -P)
rev=$(git -C "$os" rev-parse --verify --end-of-options "${ANOMALOUS_REVISION:-18bd5294917f679be1d54a33a4f8db0e14178bd0}^{commit}")
mkdir -p build
work=$(mktemp -d "$PWD/build/program-inventory.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/os" "$work/state"
echo "Testing the Anomalous program inspector at $rev"
git -C "$os" archive "$rev" | tar -xf - -C "$work/os"
(
    cd "$work/os"
    CARGO_TARGET_DIR="$work/target" CARGO_INCREMENTAL=0 CARGO_PROFILE_DEV_DEBUG=0 \
        env -u MAKEFLAGS -u MFLAGS cargo build -q --locked --offline -j "${CARGO_BUILD_JOBS:-2}" -p xtask
)
tool="$work/target/debug/xtask"
edition="$work/os/crates/anomalous-program-manifest/fixtures/console.nil"
image="$work/console.re"
pin=05486be07bb08311bc25f26f8566bf1d1d6e932b6d70cfef0d5b5525f40b45dd
[[ $(sha256sum < "$edition" | cut -d' ' -f1) == "$pin" ]]
"$tool" program-manifest-pack "$edition" "$image" > "$work/pack.json"
if "$tool" program-manifest-inspect "$image" none > "$work/denied" 2> "$work/reason"; then exit 1; fi
[[ ! -s $work/denied ]]
grep -Fq 'program image refused: manifest_ceiling' "$work/reason"
echo 'Empty service ceiling refused the console fixture'

NIL_SDK="$sdk" ./dimension build code/tests/program_inventory.ny "$work/host.nil" anomalous.inventory
case ${DIMENSION_INVENTORY_NATIVE:-0} in
    0) ;;
    1)
        mkdir "$work/native"
        "$sdk/nilassembler" -o "$work/host.o" "$work/host.nil"
        "$sdk/nillinker" -o "$work/host.native" "$work/host.o"
        ;;
    *) echo 'DIMENSION_INVENTORY_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
for operation in activate restore; do
    "$tool" program-manifest-inspect "$image" console_write > "$work/inspect.json"
    hash=$(sha256sum < "$image" | cut -d' ' -f1)
    jq -es --arg edition "$pin" --arg image "$hash" '
        length == 2 and .[0].status == "host_package_validated" and
        (.[0] | has("granted_services") | not) and
        .[1].status == "host_policy_admitted" and .[1].ceiling == 1 and .[1].granted_services == 1 and
        all(.[]; .schema == 1 and .profile == 1 and .executed == false and
            .required_services == 1 and .surface == ["console_write"] and
            .intent == "Write one greeting to the granted console and return zero" and
            .edition_sha256 == $edition and .image_sha256 == $image)
    ' "$work/pack.json" "$work/inspect.json" >/dev/null
    echo "Inspected unsigned image $hash for $operation without execution"
    observed=("$(jq -er .image_sha256 "$work/inspect.json")" "$(jq -er '.surface[0]' "$work/inspect.json")")
    "$sdk/nilinterpreter" --no-ai --strict-bounds "$work/host.nil" -- "$operation" "$work/state" "${observed[@]}" > "$work/output"
    echo "$operation checked one headless package and zero placement commands" | diff -u - "$work/output"
    cat "$work/output"
    if [[ ${DIMENSION_INVENTORY_NATIVE:-0} == 1 ]]; then
        "$work/host.native" "$operation" "$work/native" "${observed[@]}" > "$work/native.out"
        diff -u "$work/output" "$work/native.out"
        cmp "$work/state/inventory.bin" "$work/native/inventory.bin"
        echo "Native program inventory matched the interpreter on $operation"
    fi
done
