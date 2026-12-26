<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.html

Host application HTML, a rendered NYHTML template or a server-backed application
in one native WebView. A page change reuses the same view and event queue.
The host owns the server, its identity and its lifetime.

**Source preview · v1-rc.1.** This optional Dimension module uses the Linux
GTK4 and WebKitGTK 6 provider. It is separate from the kit's pinned release
catalog. The current provider creates a top-level window. It has no child
surface binding for a running Anomalous guest. See the
[reach manifest](dimension.nildata) for the tested calls and limitations.

## Choose a document source

| Call after the Ready event | Use it for | Execution |
| --- | --- | --- |
| `load_document(control, html)` | A trusted self-contained HTML string with no server origin | Native WebView |
| `load_nyhtml(control, root, name, model)` | An application-owned template and a nil-web render context | NIL VM renders, native WebView displays |
| `load_local(control, port, route)` | An application with relative assets, cookies or same-origin API calls | Compiled or interpreted client, separate server |

For Antimatter, verify the server's private readiness token first, then call
`load_local(control, port, "/?surface=lambda")`. This selects Lambda for one
launch. Its JavaScript, static assets and API share the application's actual
loopback origin. The control creates no second server or frame. The
[Matrix example](examples/local.matrix) accepts a provider path and the port
of a server the host already verified.

## Lifecycle

1. Call `open_html(provider, title, width, height)` on the UI thread with an
   absolute path to a trusted provider. Keep the returned control on that thread.
2. Pump `poll_html` until `Ready`. An empty poll means no event is available.
   Use `show_html` to make the view visible.
3. Begin one load. The returned ID identifies its completion. Keep polling
   while the view is open. The control checks operation and window identity
   and rejects overlapping loads. A navigation completion alone says nothing
   about application readiness.
4. Handle navigation failures explicitly. A terminal event, polling error or
   close request requires `close_html`. Closing also cancels a pending load.
   Repeated close calls are safe. All aliases refer to the same control.

A page message is untrusted data. No message is executed as a native command.
The provider blocks unrequested document navigation. The control never follows
one automatically. `local_address` accepts a numeric loopback port and a
single-slash path. It does not authenticate the server, constrain requests
made by the loaded application, or sandbox inline scripts.

## NYHTML

[The example template](examples/status.nyhtml) uses the maintained nil-web
Matrix engine's NyWeb-compatible syntax. Pass model values through escaped
`<%= name %>` slots. Templates can also use sections, rows, layouts and
includes. Use trusted templates and a trusted template root. Raw slots
deliberately bypass escaping. Never give a page control of template paths.
An unsuccessful template render leaves the current document in place.

The host SDK at NIL revision `68c2b8e` cannot compile the renderer's global
template cache to native code. A compiled client can open a server-rendered
NYHTML page using `load_local`. The template engine stays on the server.
In a VM application, `load_nyhtml` renders directly before loading the view.

## Build and verify

Use a flat Linux NIL SDK with LLVM and the WebView v1 intrinsics. Check out
`exec-nil-framework-web` and `exec-nil-framework-webview` beside this repo.
The scripts also accept absolute `NILWEB_SRC` and `NILWEBVIEW_SRC` overrides
pointing to their respective source directories.

Run these commands from the kit root with the host SDK and provider selected.

```sh
export NIL_SDK=/absolute/path/to/host-sdk
export NILWEBVIEW_PROVIDER=/absolute/path/to/libnilwebview.so
code/anomalous.html/tests/contract.sh
code/anomalous.html/tests/browser.sh
```

The contract check uses jq and the kit's manifest reader to compare this
module's checked exports with its manifest. It compiles the Matrix client
to a native executable. The browser check needs a graphical session or
`xvfb-run -a`. It verifies the live DOM, escaped Unicode text, window reuse,
rejected loads, closure during a load and calls after closure.

To build the Matrix client directly, run the following from the same directory.

```sh
mkdir -p build
"$NIL_SDK/nilcompiler" --native --sdk-path "$NIL_SDK/nilstd" \
  -I ../exec-nil-framework-webview/src -I ../exec-nil-framework-web/src \
  -o build/local-html code/anomalous.html/examples/local.matrix code/anomalous.html/open.ny
```
