# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
# Only the original clean kit SDK predates verified rooted I/O. Do not
# treat a compiler failure or a missing SDK manifest as a reason to skip.
dimension_legacy_editor_sdk() {
    local manifest=$1/manifest.json
    [[ -f $manifest ]] && jq -e '
        .source.revision == "167ae3a6b0abb69c26e943a008ee6eb1eac8f13d" and
        .source.worktree_dirty == false
    ' "$manifest" >/dev/null
}
