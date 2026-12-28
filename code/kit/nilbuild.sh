# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Source from Bash hosts that run loose VM output with a chosen interpreter.
dimension_nilbuild_options() {
    local help
    help=$("$1/nilbuild" --help) || return 1
    nilbuild_flags=()
    nilbuild_native_suffix=
    if [[ $help == *--no-bundle* ]]; then
        nilbuild_flags=(--no-bundle)
        nilbuild_native_suffix=.native
    fi
}
