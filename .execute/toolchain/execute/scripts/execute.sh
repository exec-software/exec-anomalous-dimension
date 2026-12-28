#!/usr/bin/env bash
# Run the execute CLI, building it first if needed.
#
# Two artifacts can exist, and this script runs whichever is there:
#
#   build/execute       a native ELF, from --target native
#   build/execute.nil   a VM bundle, from --target vm, run by nilinterpreter
#
# The native binary is preferred when both exist. setup.sh builds the bundle,
# because that needs no C++ toolchain; a native build is an explicit step.
#
# Usage: ./scripts/execute.sh <command> [args...]
set -euo pipefail
script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$script_directory/sdk.sh"
execute_setup_sdk

native_binary="$execute_tool_root/build/execute"
vm_bundle="$execute_tool_root/build/execute.nil"

# Build only when neither artifact is present. Default to the bundle, so a
# machine without a working C++ toolchain still gets a usable CLI.
if [[ ! -x "$native_binary" && ! -f "$vm_bundle" ]]; then
    source "$execute_tool_root/../../../code/kit/nilbuild.sh"
    dimension_nilbuild_options "$execute_sdk_directory"
    "$script_directory/build.sh" --target vm "${nilbuild_flags[@]}" >/dev/null
fi

if [[ -x "$native_binary" ]]; then
    exec "$native_binary" "$@"
elif [[ -f "$vm_bundle" ]]; then
    exec "$execute_sdk_directory/nilinterpreter" "$vm_bundle" "$@"
else
    printf 'execute: no CLI artifact in %s/build after building.\n' "$execute_tool_root" >&2
    printf '         Expected build/execute (native) or build/execute.nil (vm).\n' >&2
    exit 1
fi
