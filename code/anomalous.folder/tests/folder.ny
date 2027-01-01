# Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
# SPDX-License-Identifier: MIT
module tests.folder
import nil.std.core
import nil.std.io
import nil.std.text
import nil.std.ui
import nil.std.system
import anomalous.folder

fn check(ok: bool, message: text)
    if not ok then panic(message) end if
end fn

# Only a test builds its own requests or events. The consumer receives both
# from the host UI, never from a notebook, a page message or a saved path.
fn fixture() -> folder_request
    return folder_request { surface: Window { handle: 4 }, dialog: Widget { handle: 12 },
        pending: true, cancelling: false }
end fn

fn reply(content: text) -> Event
    return Event { kind: EventKind.DialogFinished, window: Window { handle: 4 },
        target: Option.Some(Widget { handle: 12 }), content: content, checked: true, position: 0 }
end fn

fn unrelated(event: Event)
    let request = fixture()
    check(finish_folder(request, event).unwrap_error() == "unrelated_event" and request.pending, "consumed another event")
    check(finish_folder(request, reply("/valid")).unwrap().path == "/valid", "missed real selection")
end fn

fn invalid(path: text)
    let request = fixture()
    check(finish_folder(request, reply(path)).unwrap_error() == "invalid_folder_path", "invalid selection")
    check(finish_folder(request, reply("/late")).is_error(), "reused a malformed terminal event")
end fn

fn main() -> i32
    check(request_folder(Window { handle: 0 }, "Select").is_error(), "invalid parent")
    let mut wrong = reply("/wrong")
    wrong.window = Window { handle: 9 }
    unrelated(wrong)
    wrong = reply("/wrong")
    wrong.target = Option.Some(Widget { handle: 13 })
    unrelated(wrong)
    wrong = reply("/wrong")
    wrong.target = Option.None
    unrelated(wrong)
    wrong = reply("/wrong")
    wrong.kind = EventKind.Clicked
    unrelated(wrong)
    let original = fixture()
    let alias = original
    let selected = finish_folder(alias, reply("/tmp/Some café 一 ")).unwrap()
    check(selected.status == "selected" and selected.path == "/tmp/Some café 一 ", "changed path")
    check(not original.pending and finish_folder(original, reply("/again")).is_error(), "replayed result")
    check(cancel_folder(original).is_error(), "cancelled completed request")
    let mut empty = reply("")
    empty.checked = true
    let cancelled = finish_folder(fixture(), empty).unwrap()
    check(cancelled.status == "cancelled" and cancelled.path == "", "empty reply")
    let mut declined = reply("/withheld")
    declined.checked = false
    let refused = finish_folder(fixture(), declined).unwrap()
    check(refused.status == "cancelled" and refused.path == "", "declined event disclosed a path")
    let mut late = fixture()
    late.cancelling = true
    let withheld = finish_folder(late, reply("/private")).unwrap()
    check(withheld.status == "cancelled" and withheld.path == "", "selection after cancellation")
    check(finish_folder(fixture(), reply("/")).unwrap().path == "/", "root path")
    invalid("notes")
    invalid("file:///tmp/notes")
    invalid("/" + from_byte(192) + from_byte(175))
    invalid("/" + from_byte(237) + from_byte(160) + from_byte(128))
    invalid("/" + from_byte(240) + from_byte(144))
    if arg_count() == 1 and arg(0) == "nul" then invalid("/notes" + from_byte(0) + "/other") end if
    println("Folder result checks passed")
    return 0
end fn
