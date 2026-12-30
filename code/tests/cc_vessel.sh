#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Exercise both languages inside the OS's inspected, user-mode Ny vessel.
set -euo pipefail
export LC_ALL=C
: "${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a trusted OS checkout with its pinned runtime}"
host=$(cd "$ANOMALOUS_ROOT" && pwd -P)
runtime=$(cd "${ANOMALOUS_RUNTIME:-$host/runtime}" && pwd -P)
# The default snapshot includes the fixture and needs no child checkouts.
baseline=21f7364c37c3aa5a5b96e923077e9cf14d75ec51
revision=$(git -C "$host" rev-parse --verify --end-of-options "${ANOMALOUS_REVISION:-$baseline}^{commit}")
cd "$(dirname "$0")/../.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/cc-vessel.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
echo "Testing the C and C++ vessel at $revision"
git -C "$host" archive "$revision" | tar -x -C "$stage"
ln -s "$runtime" "$stage/runtime"
vessel=$stage/vessels/anomalous-ny-vessel
if [[ -d $stage/vessels/ny-vessel ]]; then
    # In an assembled checkout, export the exact child commits selected by
    # the OS. Never edit, update or build in the source submodules.
    vessel=$stage/vessels/ny-vessel
    git -C "$host" ls-tree -r "$revision" -- crates vessels oculus > "$stage/units"
    while read -r mode kind pin unit; do
        [[ $mode == 160000 && $kind == commit ]] || continue
        case $unit in vessels/atoma|vessels/cleanup) continue ;; esac
        if [[ ! -e $host/$unit/.git ]]; then
            echo "Missing OS unit $unit. Run setup in the OS checkout or use ANOMALOUS_REVISION=$baseline." >&2
            exit 1
        fi
        git -C "$host/$unit" archive "$pin" | tar -x -C "$stage/$unit"
    done < "$stage/units"
fi
entry=$vessel/entry.S
if [[ ! -f $entry || ! -f $vessel/vessel.ld ]] ||
        ! grep -Fxq '.global anomalous_vessel_text_equal' "$entry" ||
        ! grep -Fxq '.size anomalous_vessel_text_equal, . - anomalous_vessel_text_equal' "$entry"; then
    echo "Expected the embedded Ny vessel comparator. Use ANOMALOUS_REVISION=$baseline." >&2
    exit 1
fi

# Replace only the fixture's pure comparison routine. Ny still reads the
# refused and delivered messages, and the kernel still checks exit code 43.
sed -i '/^\.global anomalous_vessel_text_equal$/,/^\.size anomalous_vessel_text_equal, \. - anomalous_vessel_text_equal$/d' "$entry"
mkdir -p "$stage/build"
./dimension cc -Oz -DANOMALOUS_TEST_REUSE -c code/examples/compare.c -o "$stage/build/compare_c.o"
./dimension c++ -Oz -c code/examples/compare.cpp -o "$stage/build/compare_cpp.o"
./code/kit/vessel-library.sh "$stage/build" "$stage/build/compare_c.o" "$stage/build/compare_cpp.o"
printf '\nINPUT(build/compare_c.o build/compare_cpp.o build/libvessel.a)\n' >> "$vessel/vessel.ld"
# Only the staged fixture link needs the generated lifecycle flags. Keep
# the OS's pinned archive and object-import and image checks unchanged.
builder=$stage/tools/xtask/src/ny_vessel_artifact.rs
if [[ ! -f $builder || $(grep -Fxc '            "--build-id=none".into(),' "$builder") != 1 ]]; then
    echo 'Expected a single Ny vessel linker invocation in the staged OS.' >&2
    exit 1
fi
sed -i '/^            "--build-id=none"\.into(),$/a\            "@build/heap.ldflags".into(),' "$builder"
(
    cd "$stage"
    export CARGO_INCREMENTAL=0 CARGO_PROFILE_DEV_DEBUG=0
    if ! cargo xtask ny-vessel-smoke; then
        for log in build/ny-vessel/linker.stderr build/qemu_ny_vessel.log; do
            if [[ -s $log ]]; then tail -n 15 "$log" >&2; fi
        done
        exit 1
    fi
)

# A green boot must depend on both compiled objects. The OS verifier also
# checks the pinned runtime, admitted imports, mapped image and transcript.
image=$stage/build/ny-vessel
nm -P "$image/vessel.o" | grep -E '^anomalous_vessel_text_equal U ' >/dev/null
nm -P "$stage/build/compare_c.o" | grep -E '^anomalous_compare_bytes U ' >/dev/null
nm -P "$image/vessel.elf" > "$stage/symbols"
for symbol in anomalous_vessel_text_equal anomalous_compare_bytes _ZnamRKSt9nothrow_t _ZdaPv \
        malloc free memcpy memset_explicit __wrap_nyrt_heap_init __wrap_nyrt_context_end; do
    grep -E "^$symbol T " "$stage/symbols"
done
cp "$stage/build/qemu_ny_vessel.log" build/qemu_cc_vessel.log
echo 'Mixed C and C++ vessel passed 320 snapshots per comparison. Transcript saved in build/qemu_cc_vessel.log.'
