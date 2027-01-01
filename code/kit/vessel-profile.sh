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

# Keep earlier verified offline installs available for compact builds.
dimension_installed_profile() {
    local path=$1/.execute/toolchain/ny-vessel-f8aad67
    if [[ ! -e $path && ! -L $path ]]; then path=$1/.execute/toolchain/ny-vessel-12a7ab6; fi
    if [[ ! -e $path && ! -L $path ]]; then path=$1/.execute/toolchain/ny-vessel-5c64ec0; fi
    if [[ ! -e $path && ! -L $path ]]; then path=$1/.execute/toolchain/ny-vessel; fi
    printf '%s\n' "$path"
}

dimension_verify_profile() (
    [[ -d $1 && ! -L $1 ]] || fail "set ANOMALOUS_ROOT or run dimension vessel-install"
    cd "$1" || exit 1
    local file
    for file in entry.S vessel.ld license; do
        [[ -f $file && ! -L $file ]] || fail "missing or invalid vessel profile file: $file"
    done
    # Pin complete triples. Do not mix a binding and a script from different revisions.
    local hashes
    hashes=$(sha256sum entry.S vessel.ld license)
    case "$hashes" in
        '03fcff276d9b137bbc7934267faeee7b1442fc3c97f39a2cc0d4af02749534ec  entry.S
95698805438fa8e55e30680602943a0ef885b0a3404ed9d516100610af4414fe  vessel.ld
70ea4606383c2e425ab389b60f33ce8b5ee6fef929833dee0c41ded286cd70e5  license')
            echo ny-vessel-f8aad67 ;;
        'bde0cda8c303eb42181a80cb041527777f8b1c2525f48520c2c43ae6a199f806  entry.S
0955088efd43875cefda4a581ff7031ea4fce6c22144acc1a8f06672cce7b908  vessel.ld
70ea4606383c2e425ab389b60f33ce8b5ee6fef929833dee0c41ded286cd70e5  license')
            echo ny-vessel-12a7ab6 ;;
        '1b5ff3a473a910a3dff756c8b85980e407fac328f5bedaa19bbbfc35a95d9f9a  entry.S
6a5ebefe30615420198bb7e214a2e8ec72754b88ea875335b4550ff04e6679dd  vessel.ld
70ea4606383c2e425ab389b60f33ce8b5ee6fef929833dee0c41ded286cd70e5  license')
            echo ny-vessel-5c64ec0 ;;
        '9a25852bab6662a99e269cdd11f03ffce56d8916108345a4fe6fda75f40f406f  entry.S
3a70a76a3938553c556169a560099797714d15f7fc103451d26b04372ceb3ab7  vessel.ld
70ea4606383c2e425ab389b60f33ce8b5ee6fef929833dee0c41ded286cd70e5  license')
            echo ny-vessel ;;
        *) fail "Ny vessel profile differs from the pinned bindings" ;;
    esac
)

dimension_install_profile() (
    local directory=$1/.execute/toolchain installed name path stage
    path=$(dimension_vessel_source)
    name=$(dimension_verify_profile "$path")
    installed=$directory/$name
    mkdir -p "$directory"
    if [[ -e $installed || -L $installed ]]; then
        [[ $(dimension_verify_profile "$installed") == "$name" ]] || fail 'installed profile differs'
        return
    fi
    stage=$(mktemp -d "$directory/.ny-vessel.XXXXXXXX")
    trap 'rm -rf -- "$stage"' EXIT
    cp -- "$path"/{entry.S,vessel.ld,license} "$stage/"
    [[ $(dimension_verify_profile "$stage") == "$name" ]] || fail "Ny vessel changed during install"
    mv -T -- "$stage" "$installed"
    echo "Installed $name for offline links."
)
