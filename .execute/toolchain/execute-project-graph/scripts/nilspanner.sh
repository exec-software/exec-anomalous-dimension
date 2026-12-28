#!/usr/bin/env bash
# Run nilspanner, building it first if needed.
#
# nilspanner is built as a VM bundle and run through nilinterpreter, never as a
# native binary. Walking a project tree needs dir.list, and the native backend
# does not lower the dir.* family at all, so a natively built nilspanner could
# not census anything. That is measured, not assumed.
set -euo pipefail

script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$script_directory/sdk.sh"
execute_setup_sdk

vm_bundle="$execute_tool_root/build/nilspanner.nil"
if [[ ! -f "$vm_bundle" ]]; then
    build_log="$execute_tool_root/build-nilspanner.log"
    source "$execute_tool_root/../../../code/kit/nilbuild.sh"
    dimension_nilbuild_options "$execute_sdk_directory"
    if ! "$script_directory/build.sh" --target vm "${nilbuild_flags[@]}" >"$build_log" 2>&1; then
        printf 'nilspanner: build failed. See %s\n' "$build_log" >&2
        exit 1
    fi
fi

exec "$execute_sdk_directory/nilinterpreter" "$vm_bundle" "$@"
