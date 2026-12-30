#!/usr/bin/env bash
# Shared SDK discovery; source this file and call execute_setup_sdk.
#
# Discovery order:
#   1. $NIL_SDK
#   2. .sdk/ inside this tool folder
#   3. ../nil-sdk/bin (toolchain-level install made by setup.sh)
#   4. Framework SDK in .execute/runtime (current or legacy checkout)
#   5. nilbuild on PATH

execute_setup_sdk() {
    execute_tool_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
    execute_sdk_directory=""

    if [[ -n "${NIL_SDK:-}" ]]; then
        if [[ ! -d "$NIL_SDK" ]]; then
            printf 'NIL_SDK must name an existing SDK directory.\n' >&2
            return 2
        fi
        execute_sdk_directory="$(cd -- "$NIL_SDK" && pwd)"
    elif [[ -x "$execute_tool_root/.sdk/nilbuild" ]]; then
        execute_sdk_directory="$(cd -- "$execute_tool_root/.sdk" && pwd)"
    elif [[ -x "$execute_tool_root/../nil-sdk/bin/nilbuild" ]]; then
        execute_sdk_directory="$(cd -- "$execute_tool_root/../nil-sdk/bin" && pwd)"
    elif [[ -x "$execute_tool_root/../nil-sdk/nilbuild" ]]; then
        execute_sdk_directory="$(cd -- "$execute_tool_root/../nil-sdk" && pwd)"
    elif [[ -x "$execute_tool_root/../../runtime/exec-nilf/sdk/nilbuild" ]]; then
        execute_sdk_directory="$(cd -- "$execute_tool_root/../../runtime/exec-nilf/sdk" && pwd)"
    elif [[ -x "$execute_tool_root/../../runtime/exec-nil-framework/sdk/nilbuild" ]]; then
        execute_sdk_directory="$(cd -- "$execute_tool_root/../../runtime/exec-nil-framework/sdk" && pwd)"
    elif [[ -x "$execute_tool_root/../../../runtime/exec-nil-framework/sdk/nilbuild" ]]; then
        execute_sdk_directory="$(cd -- "$execute_tool_root/../../../runtime/exec-nil-framework/sdk" && pwd)"
    elif command -v nilbuild >/dev/null 2>&1; then
        local builder_path
        builder_path="$(command -v nilbuild)"
        execute_sdk_directory="$(cd -- "$(dirname -- "$builder_path")" && pwd)"
    else
        printf 'NIL SDK not found. Set NIL_SDK or run ../../setup.sh first.\n' >&2
        return 2
    fi

    local tool_name
    for tool_name in nilbuild nilcompiler nilinterpreter; do
        if [[ ! -x "$execute_sdk_directory/$tool_name" ]]; then
            printf 'SDK is missing executable %s. Set NIL_SDK to a complete SDK.\n' "$tool_name" >&2
            return 2
        fi
    done

    export NIL_STRICT_BOUNDS=1
}
