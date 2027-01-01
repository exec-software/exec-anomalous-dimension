#!/usr/bin/env bash
# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Exercise the exact distribution, with no access to the checkout's config.
set -euo pipefail
cd "$(dirname "$0")/../.."
sdk=$(cd "${NIL_SDK:-.execute/toolchain/nil-sdk/bin}" && pwd -P)
checkout=
if [[ -n ${ANOMALOUS_ROOT:-} ]]; then checkout=$(realpath -e "$ANOMALOUS_ROOT"); fi
if [[ -n ${HAG_ROOT:-} ]]; then HAG_ROOT=$(realpath -e "$HAG_ROOT"); fi
if [[ -n ${NIBZ_ROOT:-} ]]; then NIBZ_ROOT=$(realpath -e "$NIBZ_ROOT"); fi
if [[ -n ${ZPIPE_SOURCE:-} ]]; then ZPIPE_SOURCE=$(realpath -e "$ZPIPE_SOURCE"); fi
if [[ -n ${A2E_ROOT:-} ]]; then A2E_ROOT=$(realpath -e "$A2E_ROOT"); fi
if [[ -n ${NIL_COMPILER_ROOT:-} ]]; then NIL_COMPILER_ROOT=$(realpath -e "$NIL_COMPILER_ROOT"); fi
if [[ -n ${NIL_FRAMEWORK_ROOT:-} ]]; then NIL_FRAMEWORK_ROOT=$(realpath -e "$NIL_FRAMEWORK_ROOT"); fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/distribution.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
archive=$(./code/tests/package.sh)
cp "$archive" "$stage/first.tar.gz"
./code/tests/package.sh >/dev/null
cmp "$archive" "$stage/first.tar.gz"
tar -xzf "$archive" -C "$stage"
kit="$stage/exec-anomalous-dimension-$(<VERSION)"
# Reproducibility alone would also accept a consistently omitted fixture.
for file in code/anomalous.presentation/{open.ny,dimension.nildata,readme.md} \
    code/anomalous.presentation/tests/presentation.{ny,matrix} \
    code/examples/presentation.ny code/tests/presentation.sh docs/adr/0092-atom-presentation.md; do
    cmp "$file" "$kit/$file"
done
(
    cd "$kit"
    [[ ! -e .git && ! -e .execute/project.nildata && ! -e build && ! -e .execute/toolchain/nil-sdk && ! -e .execute/toolchain/ny-vessel && ! -e .execute/toolchain/ny-vessel-5c64ec0 && ! -e .execute/toolchain/ny-vessel-12a7ab6 && ! -e .execute/toolchain/ny-vessel-f8aad67 ]]
    unset NIL_SDK NILCC ANOMALOUS_ROOT
    # Any attempt to fetch during either setup must fail.
    export GIT_ALLOW_PROTOCOL=''
    ./code/tests/bootstrap.sh
    NIL_SDK="$sdk" ./setup.sh --offline
    ./setup.sh --offline
    [[ -f .execute/toolchain/execute/build/execute.nil ]]
    .execute/toolchain/execute/scripts/execute.sh sdk status
    .execute/toolchain/execute-project-graph/scripts/nilspanner.sh help
    [[ -f .execute/toolchain/execute-project-graph/build/nilspanner.nil ]]
    export NIL_SDK="$PWD/.execute/toolchain/nil-sdk/bin"
    make ANOMALOUS_ROOT= check
    python3 -B code/tests/console/transcript.py
    python3 -B code/tests/console/loader.py
    python3 -B code/tests/console/startup.py
    if [[ -x $NIL_SDK/nilcc ]] && command -v "${NIL_CLANG:-clang}" >/dev/null; then
        driver_help=$("$NIL_SDK/nilcc" --help)
        make cc cc-file cc-exit cc-streams cc-charconv cc-sort cc-calendar cc-heap-model
        if [[ -n $checkout ]]; then
            ANOMALOUS_ROOT="$checkout" ./dimension vessel-install
            make cc-cmake
            if [[ -d .execute/toolchain/ny-vessel-f8aad67 && $driver_help == *-gline-tables-only* ]]; then
                ./code/tests/cc-compact-headers.sh --link-only
            fi
            if [[ -d .execute/toolchain/ny-vessel-12a7ab6 || -d .execute/toolchain/ny-vessel-f8aad67 ]]; then
                if [[ $driver_help == *--static-lifetimes* && $driver_help == *-gline-tables-only* ]]; then
                    ./code/tests/cc-stack-usage.sh --link-only
                    ./code/tests/cc-heap-usage.sh --link-only
                fi
                if [[ $driver_help == *--exceptions* ]]; then
                    ./code/tests/cc-exceptions-link.sh
                    ./code/tests/cc-exceptions.sh --link-only
                    if [[ ${ANOMALOUS_TEST_GXX:-} == 1 ]]; then
                        if [[ ${ANOMALOUS_TEST_A2E_PATTERN:-} == 1 ]]; then
                            ./code/tests/cc-a2e-pattern.sh --link-only
                        fi
                        ./code/tests/cc-deque.sh --link-only
                        ./code/tests/cc-checked.sh --link-only
                        if [[ -n ${NIL_FRAMEWORK_ROOT:-} ]]; then
                            ./code/tests/cc-nil-contracts.sh --link-only
                        fi
                    fi
                fi
                if [[ $driver_help == *--rtti* ]]; then
                    ./code/tests/cc-rtti.sh --link-only
                fi
                ./code/tests/cc-descriptors.sh --link-only
                ./code/tests/cc-writable.sh --link-only
                ./code/tests/cc-result.sh --link-only
                if [[ ${ANOMALOUS_TEST_ZPIPE:-} == 1 ]]; then
                    ./code/tests/cc-zpipe.sh --link-only
                fi
                ./code/tests/cc-stdout-file.sh --link-only
                ./code/tests/cc-arena-usage.sh --link-only
                ./code/tests/cc-arena.sh --link-only
                ./code/tests/cc-expanded.sh --link-only
                ./code/tests/cc-expanded-limits.sh --link-only
                if [[ $driver_help == *--x87-sse2* ]]; then
                    ./code/tests/cc-fp-state.sh --link-only
                    ./code/tests/cc-math.sh --link-only
                    ./code/tests/cc-fp-format.sh --link-only
                    ./code/tests/cc-fp-parse.sh --link-only
                    ./code/tests/cc-statistics.sh --link-only
                    if [[ ${ANOMALOUS_TEST_PYTHON_NUMERIC:-} == 1 ]]; then
                        ./code/tests/cc-python-numeric.sh --link-only
                    fi
                fi
            fi
            if [[ -d .execute/toolchain/ny-vessel-5c64ec0 || -d .execute/toolchain/ny-vessel-12a7ab6 ]]; then
                ./code/tests/cc-large.sh --link-only
                ./code/tests/cc-startup.sh --link-only
                ./code/tests/cc-time.sh --link-only
                ./code/tests/cc-exit-guest.sh --link-only
                ./code/tests/cc-setjmp.sh --link-only
                if [[ -n ${HAG_ROOT:-} ]]; then
                    ./code/tests/hag-slab.sh --link-only
                fi
                make cc-data
                ./code/tests/cc-data-guest.sh --link-only
                ./code/tests/cc-assert.sh --link-only
                if [[ ${ANOMALOUS_TEST_PYTHON:-} == 1 ]]; then
                    ./code/tests/cc-python-table.sh --link-only
                fi
                if [[ ${ANOMALOUS_TEST_GXX:-} == 1 ]]; then
                    ./code/tests/cc-string-view.sh --link-only
                    ./code/tests/cc-vector.sh --link-only
                    ./code/tests/cc-string.sh --link-only
                    ./code/tests/cc-ostream.sh --link-only
                    if [[ $driver_help == *--static-lifetimes* ]]; then
                        ./code/tests/cc-lifetimes.sh --link-only
                    fi
                    if [[ -n ${NIL_COMPILER_ROOT:-} ]]; then
                        ./code/tests/cc-bindings.sh --link-only
                    fi
                    if [[ $driver_help == *--x87-sse2* ]]; then
                        ./code/tests/cc-fp-link.sh --link-only
                        if [[ -n ${NIL_COMPILER_ROOT:-} ]]; then
                            ./code/tests/cc-binary32.sh --link-only
                        fi
                    fi
                    ./code/tests/cc-gnu-projects.sh
                fi
            fi
            if [[ $driver_help == *-gline-tables-only* ]]; then make cc-debug cc-make; fi
        fi
    fi
)
printf 'Reproducible archive verified: %s\n' "$archive"
