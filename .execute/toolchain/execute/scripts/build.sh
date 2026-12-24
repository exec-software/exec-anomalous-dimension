#!/usr/bin/env bash
# Build the execute CLI with nilbuild.
#
# Usage: ./scripts/build.sh [--target vm|native|all] [extra nilbuild flags]
set -euo pipefail
script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$script_directory/sdk.sh"
execute_setup_sdk
exec "$execute_sdk_directory/nilbuild" build \
    --project "$execute_tool_root/nil.project.nildata" \
    --sdk "$execute_sdk_directory" "$@"
