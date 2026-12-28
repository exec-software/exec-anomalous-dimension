#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Install a local NIL SDK and build the bundled Execute CLI for the kit.
set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd -P)
runtime=$root/.execute
sources=$runtime/runtime
tools=$runtime/toolchain
installed=$tools/nil-sdk/bin
project=exec-anomalous-dimension
kind=nil-module
clone=yes
fail() { printf 'setup: %s\n' "$*" >&2; exit 1; }
usage() {
    cat <<'HELP'
Usage: NIL_SDK=/path/to/sdk ./setup.sh [--offline | --no-clone]
       ./setup.sh [--name NAME] [--project-type nil-module|matrix-app|existing]

A supplied or installed SDK requires no network access. Without one, setup
can fetch framework sources for a separate SDK build. --offline and
--no-clone prevent all source fetches. Existing checkouts are left alone.
HELP
}
while (( $# )); do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --offline|--no-clone) clone=no ;;
        --name|--project-type)
            if (( $# < 2 )); then usage >&2; exit 2; fi
            if [[ $1 == --name ]]; then project=$2; else kind=$2; fi
            shift ;;
        --name=*) project=${1#*=} ;;
        --project-type=*) kind=${1#*=} ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done
case "$kind" in nil-module|matrix-app|existing) ;; *) usage >&2; exit 2 ;; esac
[[ $project =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]] || fail "invalid project name"
mkdir -p "$sources" "$tools/nil-sdk" "$runtime"/{void/enigama,library,files,temp}
sdk=${NIL_SDK:-}
if [[ -z $sdk ]]; then
    for candidate in "$installed" "$sources/exec-nil-framework/sdk"; do
        if [[ -x $candidate/nilcompiler ]]; then sdk=$candidate; break; fi
    done
fi
if [[ -z $sdk ]]; then
    if [[ $clone == yes && ! -e $sources/exec-nil-framework ]]; then
        git clone --quiet https://github.com/exec-software/exec-nilf.git "$sources/exec-nil-framework"
    fi
    if [[ -x $sources/exec-nil-framework/scripts/build-sdk.sh ]]; then
        fail "run .execute/runtime/exec-nil-framework/scripts/build-sdk.sh and retry, or set NIL_SDK"
    fi
    fail "set NIL_SDK to the directory containing the NIL tools"
fi
sdk=$(cd "$sdk" && pwd -P) || fail "NIL_SDK is not a directory"
for tool in nilbuild nilcompiler nilinterpreter nilassembler; do
    [[ -x $sdk/$tool ]] || fail "missing $tool in $sdk"
done
[[ -d $sdk/nilstd ]] || fail "missing nilstd in $sdk"
stage=$(mktemp -d "$tools/nil-sdk/.setup.XXXXXXXX")
cleanup() {
    if [[ -d $stage/previous && ! -e $installed ]]; then mv "$stage/previous" "$installed"; fi
    rm -rf -- "$stage"
}
trap cleanup EXIT
# Never clear the installation being used as the source of a repeat setup.
if [[ ! $sdk -ef $installed ]]; then
    mkdir "$stage/bin"
    cp -R "$sdk"/. "$stage/bin/"
    sdk=$stage/bin
fi
export NIL_SDK=$sdk
cd "$root"
./dimension check
execute=$tools/execute
source code/kit/nilbuild.sh
dimension_nilbuild_options "$sdk"
if ! "$execute/scripts/build.sh" --target vm "${nilbuild_flags[@]}" >"$runtime/build-execute.log" 2>&1; then
    tail -n 15 "$runtime/build-execute.log" >&2
    fail "could not build Execute"
fi
"$sdk/nilinterpreter" --no-ai "$execute/build/execute.nil" -- --version
if [[ $sdk == "$stage/bin" ]]; then
    if [[ -e $installed ]]; then mv "$installed" "$stage/previous"; fi
    mv "$stage/bin" "$installed"
fi
if [[ ! -e $runtime/project.nildata ]]; then
    cat >"$runtime/project.nildata" <<CONFIG
nildata 1
object
  name is "$project"
  projectType is "$kind"
  sdk is "toolchain/nil-sdk/bin"
  enigama is "void/enigama"
end object
CONFIG
fi
printf '%s\n' 'Anomalous Dimension is ready. Run ./dimension list or make check.'
