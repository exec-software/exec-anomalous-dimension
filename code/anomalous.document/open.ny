# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module anomalous.document

# The application retains this copy until it resolves the save. The editor
# may already show a newer revision when the service answers.
pub struct save_snapshot
    document: i64
    generation: i64
    request: i64
    base_version: i64
    revision: i64
    content: text
end struct

# Bounded native document text, including an empty document. Check the
# original bytes so trimming or replacement cannot change the snapshot.
pub fn valid_text(content: text) -> bool
    if content.len() > 31 then return false end if
    let mut i: i32 = 0
    while i < content.len()
        let part = content.substr(i, 1)
        if part < " " or part > "~" then return false end if
        i = i + 1
    end while
    return true
end fn

# Call only for a decoded successful save on the authenticated route.
# A match correlates one reply. The caller still owns pending state.
pub fn matches_save(pending: save_snapshot, echoed: save_snapshot, version: i64) -> bool
    if pending.document <= 0 or pending.generation <= 0 or pending.request <= 0 then
        return false
    end if
    if pending.base_version <= 0 or pending.revision <= 0 then return false end if
    # Subtract only from a positive version. Adding one to an untrusted
    # base version could overflow at the end of the representable range.
    if version <= 1 then return false end if
    if version - 1 != pending.base_version then return false end if
    return pending.document == echoed.document and
           pending.generation == echoed.generation and
           pending.request == echoed.request and
           pending.base_version == echoed.base_version and
           pending.revision == echoed.revision and
           valid_text(pending.content) and pending.content == echoed.content
end fn
