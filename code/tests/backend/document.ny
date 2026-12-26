# Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT

module tests.document
import anomalous.document

fn snapshot(doc: i64, generation: i64, request: i64, base: i64, revision: i64, content: text) -> save_snapshot
    return save_snapshot {
        document: doc, generation: generation, request: request,
        base_version: base, revision: revision, content: content
    }
end fn

fn check(condition: bool, label: text)
    if not condition then panic("failed: " + label) end if
end fn

fn main() -> i64
    let full = "abcdefghijklmnopqrstuvwxyz12345"
    check(valid_text(""), "empty document")
    check(valid_text(" ~"), "printable endpoints")
    check(valid_text(full), "31 bytes")
    check(not valid_text(full + "!"), "32 bytes")
    check(not valid_text("a\nb"), "line break")
    check(not valid_text("a\0b"), "embedded NUL")
    check(not valid_text("a\t"), "control byte at end")
    check(not valid_text("café"), "non-ASCII")

    let sent = snapshot(11, 7, 1, 3, 2, "before")
    check(matches_save(sent, snapshot(11, 7, 1, 3, 2, "before"), 4), "exact echo")
    check(not matches_save(sent, snapshot(12, 7, 1, 3, 2, "before"), 4), "other document")
    check(not matches_save(sent, snapshot(11, 8, 1, 3, 2, "before"), 4), "reopened handle")
    check(not matches_save(sent, snapshot(11, 7, 2, 3, 2, "before"), 4), "other request")
    check(not matches_save(sent, snapshot(11, 7, 1, 2, 2, "before"), 4), "other base")
    check(not matches_save(sent, snapshot(11, 7, 1, 3, 3, "before"), 4), "later revision")
    check(not matches_save(sent, snapshot(11, 7, 1, 3, 2, "Before"), 4), "changed bytes")
    check(not matches_save(sent, snapshot(11, 7, 1, 3, 2, "before\0x"), 4), "extra bytes")
    check(not matches_save(sent, sent, 3), "stale version")
    check(not matches_save(sent, sent, 5), "skipped version")
    check(not matches_save(sent, sent, -1), "negative version")

    let malformed = snapshot(11, 7, 1, 3, 2, "a\nb")
    check(not matches_save(malformed, malformed, 4), "identical invalid bytes")
    let absent = snapshot(11, 0, 1, 3, 2, "")
    check(not matches_save(absent, absent, 4), "absent handle")
    let negative = snapshot(-1, 7, 1, 3, 2, "")
    check(not matches_save(negative, negative, 4), "negative identity")
    let no_request = snapshot(11, 7, 0, 3, 2, "")
    check(not matches_save(no_request, no_request, 4), "absent request")
    let no_base = snapshot(11, 7, 1, 0, 2, "")
    check(not matches_save(no_base, no_base, 1), "absent base version")
    let no_revision = snapshot(11, 7, 1, 3, 0, "")
    check(not matches_save(no_revision, no_revision, 4), "absent revision")
    let maximum: i64 = 9223372036854775807
    let last = snapshot(11, 7, 1, maximum - 1, 2, "")
    check(matches_save(last, last, maximum), "last representable version")
    let exhausted = snapshot(11, 7, 1, maximum, 2, "")
    check(not matches_save(exhausted, exhausted, 1), "version never wraps")
    println("document checks passed")
    return 0
end fn
