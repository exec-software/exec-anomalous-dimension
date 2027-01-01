<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Choose a directory in a hosted window

Use `anomalous.folder` with the **owning** `nil.std.ui.Window`, including
a window with a mounted [HTML control](../anomalous.html/readme.md).
The folder picker uses the window's UI event stream. It has no WebView
dependency and does not deliver paths to JavaScript.

## Use the host window

1. After a trusted Open Folder action, call `request_folder(window, title)`.
   Keep the returned request on the UI thread until the terminal event.
   Keep servicing the window and the mounted control's independent events.
2. From the window's event loop, pass only a matching dialog result to
   `finish_folder(request, event)`. Other events remain available for
   file, save and confirmation handlers. An accepted response has status
   `selected` and the exact absolute local path. Cancellation returns
   `cancelled` and an empty path. A malformed matching response ends the
   request with an error. Clear the request in all three cases.
3. To withdraw a picker, call `cancel_folder(request)` once. A successful
   dismissal queues a matching terminal event. Continue to dispatch it.
   If dismissal fails, a result may already be queued. The request will
   withhold its path either way. Discard requests on parent destruction.
4. Treat a selection as user intent. Use the host's own policy and
   directory binding to authorize operations and check the live directory
   before accessing it. Keep full paths private to the host.

```ny
# Inside the host event loop with an outstanding request.
if is_dialog_result(event) and event.window.handle == request.surface.handle and
   event_for(event, request.dialog) then
    let result = finish_folder(request, event)
    # Drop the UI's pending slot even if the result reports an error.
    # Forward only a "selected" result to the host's directory policy.
    return result
end if
```

An unchecked response or empty path always means cancellation on the
folder-capable SDK. Older file dialogs have different provider behavior.
The [Linux consumer](tests/linux.ny) shows the complete dialog lifecycle.
Never construct events from page messages or let the document choose the
dialog target. `event.checked` alone is insufficient for a path result.
No path is trimmed, interpreted as a URI or tested with an untrusted
filesystem probe. A path is a name that can change after selection.

## Check the optional dependency

Run `./dimension reach anomalous.folder request_folder` to inspect the
contract. Explicit staging or a hosted build needs a matching NIL SDK
with the public `nil.std.ui.choose_folder` routine and a supporting runtime.
The [Linux development pair](https://github.com/exec-software/exec-nilf/commit/3fed55949064c092379cf12772c86057e7795b4c)
includes the standard library, GTK dialog lifetime fix and native rooted
directory operations used by the hosted editor. The earlier comparison
build `49ee95ae` supports the picker and lacks the native editor operation.
An older SDK can still build other dimensions. Rebuild the consumer with
the matched runtime before using the new operation.

Run `DIMENSION_FOLDER_NATIVE=1 make folder` for the staged Ny and Matrix
event fixtures. Run `make folder-linux` for an isolated GTK and WebView
exercise with Xvfb, xauth, xdotool, xprop, xsel, dbus-run-session and Python 3.
Set `NIL_SDK`, `NILWEBVIEW_PROVIDER`, `NILWEBVIEW_SRC` and `NILWEB_SRC`
as in the [HTML tests](../anomalous.html/readme.md). The latter test runs
both the strict VM and native LLVM. See [ADR 0098](../../docs/adr/0098-window-folder-picker.md).
