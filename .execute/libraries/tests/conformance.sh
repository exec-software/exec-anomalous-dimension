#!/bin/sh
# Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
# SPDX-License-Identifier: MIT
#
# Run every runtime shim against one project and compare their reports.
#
# The shims must agree: each prints the same report but for its first line,
# which names the language. This compares the rest byte for byte. A shim whose
# toolchain is absent is reported as SKIP, never as a pass.
#
# Usage: .execute/libraries/tests/conformance.sh [project-root]
# Exit:  0 all built shims agree, 1 a shim disagreed or failed to build.
set -eu

libraries_dir="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
project_root="${1:-$(CDPATH= cd -- "$libraries_dir/../.." && pwd)}"

if [ ! -f "$project_root/.execute/project.nildata" ]; then
    printf 'conformance: %s holds no .execute/project.nildata\n' "$project_root" >&2
    printf '             pass a bootstrapped project root.\n' >&2
    exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT INT TERM

printf 'conformance: project %s\n\n' "$project_root"

reference=""
failures=0
builds=0

record() {
    name="$1"; output_file="$2"
    # Drop the first line; it names the language and is meant to differ.
    tail -n +2 "$output_file" > "$work/$name.body"
    builds=$((builds + 1))
    if [ -z "$reference" ]; then
        reference="$name"
        printf '  %-7s built, taken as the reference\n' "$name"
        return 0
    fi
    if cmp -s "$work/$reference.body" "$work/$name.body"; then
        printf '  %-7s agrees with %s\n' "$name" "$reference"
    else
        printf '  %-7s DISAGREES with %s:\n' "$name" "$reference"
        diff "$work/$reference.body" "$work/$name.body" | sed 's/^/      /' || true
        failures=$((failures + 1))
    fi
}

# --- python -----------------------------------------------------------------
if command -v python3 >/dev/null 2>&1; then
    if python3 "$libraries_dir/python/execute_runtime.py" "$project_root" \
            > "$work/python.out" 2>"$work/python.err"; then
        record python "$work/python.out"
    else
        printf '  python  FAILED to run:\n'; sed 's/^/      /' "$work/python.err"
        failures=$((failures + 1))
    fi
else
    printf '  python  SKIP (python3 not present)\n'
fi

# --- c ----------------------------------------------------------------------
if command -v cc >/dev/null 2>&1; then
    if cc -std=c99 -Wall -Wextra -Wpedantic -Werror -DEXECUTE_RUNTIME_MAIN \
            -o "$work/execute_c" "$libraries_dir/c/execute_runtime.c" \
            2>"$work/c.build"; then
        if "$work/execute_c" "$project_root" > "$work/c.out" 2>"$work/c.err"; then
            record c "$work/c.out"
        else
            printf '  c       FAILED to run:\n'; sed 's/^/      /' "$work/c.err"
            failures=$((failures + 1))
        fi
    else
        printf '  c       FAILED to build:\n'; sed 's/^/      /' "$work/c.build"
        failures=$((failures + 1))
    fi
else
    printf '  c       SKIP (cc not present)\n'
fi

# --- rust -------------------------------------------------------------------
if command -v rustc >/dev/null 2>&1; then
    if rustc --edition 2021 --cfg execute_runtime_main -D warnings \
            -o "$work/execute_rs" "$libraries_dir/rust/execute_runtime.rs" \
            2>"$work/rust.build"; then
        if "$work/execute_rs" "$project_root" > "$work/rust.out" 2>"$work/rust.err"; then
            record rust "$work/rust.out"
        else
            printf '  rust    FAILED to run:\n'; sed 's/^/      /' "$work/rust.err"
            failures=$((failures + 1))
        fi
    else
        printf '  rust    FAILED to build:\n'; sed 's/^/      /' "$work/rust.build"
        failures=$((failures + 1))
    fi
else
    printf '  rust    SKIP (rustc not present)\n'
fi

printf '\n'
if [ "$builds" -eq 0 ]; then
    printf 'conformance: no shim could be built; nothing was verified.\n' >&2
    exit 1
fi
if [ "$failures" -ne 0 ]; then
    printf 'conformance: %d shim(s) disagreed or failed.\n' "$failures" >&2
    exit 1
fi
printf 'conformance: %d shim(s) built, all agree.\n' "$builds"
