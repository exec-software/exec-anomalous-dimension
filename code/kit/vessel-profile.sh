# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Sourced by the launcher and linker. The installed profile is intentionally
# narrower than an OS checkout. It cannot build or approve a boot image.
dimension_vessel_source() {
    local path=${ANOMALOUS_ROOT:?set ANOMALOUS_ROOT to a trusted Anomalous checkout}/vessels/ny-vessel
    if [[ ! -d $path ]]; then path=$ANOMALOUS_ROOT/vessels/anomalous-ny-vessel; fi
    [[ -f $path/entry.S && -f $path/vessel.ld ]] || fail "initialize the Ny vessel sources in ANOMALOUS_ROOT"
    printf '%s\n' "$path"
}

dimension_verify_profile() (
    # exec-anomalous-vessels-ny-vessel at 4da68551cbde87b44cc6324ad62cbeb1157cbd07
    [[ -d $1 && ! -L $1 ]] || fail "set ANOMALOUS_ROOT or run dimension vessel-install"
    cd "$1" || exit 1
    local file
    for file in entry.S vessel.ld license; do
        [[ -f $file && ! -L $file ]] || fail "missing or invalid vessel profile file: $file"
    done
    sha256sum --check --strict --quiet <<'DIGESTS' || fail "Ny vessel profile differs from revision 4da6855"
9a25852bab6662a99e269cdd11f03ffce56d8916108345a4fe6fda75f40f406f  entry.S
3a70a76a3938553c556169a560099797714d15f7fc103451d26b04372ceb3ab7  vessel.ld
70ea4606383c2e425ab389b60f33ce8b5ee6fef929833dee0c41ded286cd70e5  license
DIGESTS
)

dimension_install_profile() (
    local directory=$1/.execute/toolchain installed=$1/.execute/toolchain/ny-vessel
    local path stage
    path=$(dimension_vessel_source)
    dimension_verify_profile "$path"
    mkdir -p "$directory"
    if [[ -e $installed || -L $installed ]]; then
        dimension_verify_profile "$installed"
        return
    fi
    stage=$(mktemp -d "$directory/.ny-vessel.XXXXXXXX")
    trap 'rm -rf -- "$stage"' EXIT
    cp -- "$path"/{entry.S,vessel.ld,license} "$stage/"
    dimension_verify_profile "$stage"
    mv -T -- "$stage" "$installed"
    echo 'Installed Ny vessel 4da6855 for offline links.'
)
