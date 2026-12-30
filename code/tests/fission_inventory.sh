#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
set -euo pipefail
umask 077
prefix=$(cd -- "${FISSION_PREFIX:?Set FISSION_PREFIX to a trusted packaged Linux prefix}" && pwd -P)
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
export NIL_SDK=$sdk
mkdir -p build
work=$(mktemp -d "$PWD/build/test-fission-inventory.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

# This test treats the supplied release as the trusted reference. Measure
# the private launcher, modules and runtime by relative name and full bytes.
# Never import or execute package code. Only copy these regular files.
files=(fission code/fission.nildata
       code/{admission,chooser,desk,local_model,machine,media,monitor,provider,startup}.py
       runtime/{approval.native,desk.native,linux-nested.so,planner.native})
source_root=$prefix/lib/fission
for dir in "$prefix/lib" "$source_root" "$source_root/code" "$source_root/runtime"; do
    [[ -d $dir && ! -L $dir ]] || { echo "Expected a regular directory at $dir" >&2; exit 1; }
done
for path in "${files[@]}"; do
    [[ -f $source_root/$path && ! -L $source_root/$path ]] || { echo "Missing or indirect $path" >&2; exit 1; }
done
[[ $(wc -c < "$source_root/code/fission.nildata") -le 65536 ]]
(cd "$source_root" && sha256sum -- "${files[@]}") > "$work/expected"
./dimension build code/examples/fission_inventory.ny "$work/host.nil" anomalous.inventory >/dev/null

# Each invocation is a separate host process with a fresh measurement.
observe() {
    local measured
    measured=$(cd "$install" && sha256sum -- "${files[@]}" | sha256sum | cut -c1-64)
    "${runner[@]}" "$1" "$store" "$install/code/fission.nildata" "$measured" "${2:-none}"
}

exercise() {
    local base=$work/$1
    local store=$base/store install=$base/private reviewed
    mkdir -p "$store" "$install/code" "$install/runtime"
    (cd "$source_root" && cp --parents -- "${files[@]}" "$install")
    (cd "$install" && sha256sum --quiet -c "$work/expected")
    observe preview > "$base/proposal"
    reviewed=$(<"$base/proposal")
    [[ $reviewed =~ ^[0-9a-f]{64}$ ]]
    cp "$store/inventory.bin" "$base/empty"

    # Simulate an approval for the original bytes. A change to a host
    # module alone must invalidate that proposal, even at the same version.
    chmod u+w "$install/code/machine.py"
    cp "$install/code/machine.py" "$base/original"
    printf '\n# changed after review\n' >> "$install/code/machine.py"
    cmp "$source_root/code/fission.nildata" "$install/code/fission.nildata"
    observe refuse "$reviewed"
    cmp "$store/inventory.bin" "$base/empty"
    cp "$base/original" "$install/code/machine.py"
    (cd "$install" && sha256sum --quiet -c "$work/expected")
    observe activate "$reviewed"
    cp "$store/inventory.bin" "$base/active"
    mv "$install" "$base/relocated Fission"
    install="$base/relocated Fission"
    observe restore "$reviewed"
    printf '\n# changed after activation\n' >> "$install/code/machine.py"
    observe changed
    cmp "$store/inventory.bin" "$base/active"
    cp "$base/original" "$install/code/machine.py"
    observe restore "$reviewed"
    cmp "$store/inventory.bin" "$base/active"
}

runner=("$sdk/nilinterpreter" --no-ai --strict-bounds "$work/host.nil" --)
exercise vm
echo 'Fission inventory verified four commands, placement, relocation and refusal of changed host code'
case ${DIMENSION_INVENTORY_NATIVE:-0} in
    0) exit 0 ;;
    1) ;;
    *) echo 'DIMENSION_INVENTORY_NATIVE must be 0 or 1' >&2; exit 2 ;;
esac
"$sdk/nilassembler" -o "$work/host.o" "$work/host.nil"
"$sdk/nillinker" -o "$work/host.native" "$work/host.o"
runner=("$work/host.native")
exercise native
cmp "$work/vm/proposal" "$work/native/proposal"
cmp "$work/vm/active" "$work/native/active"
echo 'Native Fission inventory proposal and snapshot matched the interpreter'
