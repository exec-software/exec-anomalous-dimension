<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.html

Host HTML, a rendered NYHTML template, a local application or an explicit
HTTP or HTTPS address in one native WebView. A page change reuses the same
view and event queue. For local apps, the host owns the server, its identity
and its lifetime.

**Source preview · v1-rc.1.** This optional Dimension module uses the Linux
GTK4 and WebKitGTK 6 provider. It is separate from the kit's pinned release
catalog. Use `mount_html` for each browser slot in a NIL UI window or
`open_html` for a standalone view. The running Anomalous guest does not
provide a WebKit surface. See the
[reach manifest](dimension.nildata) for the tested calls and limitations.

## Choose a document source

| Call after the Ready event | Use it for | Execution |
| --- | --- | --- |
| `load_document(control, html)` | A trusted self-contained HTML string with no server origin | Native WebView |
| `load_nyhtml(control, root, name, model)` | An application-owned template and a nil-web render context | Compiled or interpreted client, local render |
| `load_local(control, port, route)` | An application with relative assets, cookies or same-origin API calls | Compiled or interpreted client, separate server |
| `load_web(control, address)` | One web address approved by the host | Compiled or interpreted client, provider navigation |

For Antimatter, verify the server's private readiness token first, then call
`load_local(control, port, "/?surface=lambda")`. This selects Lambda for one
launch. Its JavaScript, static assets and API share the application's actual
loopback origin. The control creates no second server or frame. The
[Matrix example](examples/local.matrix) accepts a provider path and the port
of a server the host already verified.

## Open a web address

After `Ready`, a browser such as Photon can call the following Ny API.

```ny
let started = load_web(view, address)
if started.is_error() then return Result.Error(started.unwrap_error()) end if
let operation = started.unwrap()
```

`load_web(view: html_control, address: text) -> Result<i64, text>` starts
one operation in the existing view. Supply an absolute HTTP or HTTPS URL.
The control folds the scheme to lowercase and leaves the rest for WebKit.
It never invents a scheme or interprets a search query. The provider
checks URI syntax and enforces its 1 MiB input limit. Relative paths,
`about:blank`, file URLs, raw spaces, ASCII controls and backslashes
are refused. A refusal before the operation starts leaves any pending
operation intact. An accepted load may still fail.

Continue polling. Only a matching `NavigationCompleted` or
`NavigationFailed` ends that load. A redirect may report both
`NavigationRequested` and a cancellation of the original operation.
Wait for both before deciding whether to follow. A clicked link can
also produce a request while there is no pending load. The destination
is a JSON string in `event.payload_json`. Decode it as data, apply
the host's own policy and call `load_web` again only if approved.
Ignoring a request leaves it blocked. See [ADR 0010](../../docs/adr/0010-explicit-web-navigation.md).

## Lifecycle

1. On the UI thread, call `mount_html(provider, slot)` with an empty
   `nil.std.ui` row or column. Its layout controls the browser size. For a
   separate window use `open_html(provider, title, width, height)`. Both
   calls take an absolute path to a trusted provider.
2. Pump `poll_html` until `Ready`. An empty poll means no event is available.
   Use `show_html` to make the view visible. When embedding, show the
   enclosing UI window and keep polling its events as well.
3. Begin one load. The returned ID identifies its completion. Keep polling
   while the view is open. The control checks operation and window identity
   and rejects overlapping loads. A navigation completion alone says nothing
   about application readiness.
4. Handle navigation failures explicitly. A terminal event, polling error or
   close request requires `close_html`. Closing also cancels a pending load.
   Repeated close calls are safe. All aliases refer to the same control.
   Closing the child releases the slot for reuse. Removing its parent first
   invalidates the browser handle and subsequent polls fail.

The [live test](tests/browser.ny) exercises both ownership models. The core
of a Ny host with a previously created `host` window looks like this.

```ny
let slot = create_column(window_root(host)).unwrap()
let expanded = set_expansion(slot, true, true).unwrap()
let view = mount_html(provider, slot).unwrap()
```

Handle errors from these calls in applications. The host never passes GTK
addresses to Ny. A failed mount cannot silently create a separate window.

For a toolbar and page, use two slots and poll both controls on the UI
thread. Match events by control and operation. Each view can have one
pending load. Closing a page leaves the toolbar usable. Separate queues
keep events apart. They do not isolate cookies or authorize native actions.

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

The control uses `render_isolated` for inline templates. Each render reads
the template, its includes and layout from disk, without reading or updating
the server's template cache. This path runs in compiled and VM clients.
Use `load_local` for documents that need a live application origin.

## Build and verify

Inspect the contract with `./dimension show anomalous.html` or
`./dimension reach anomalous.html load_web`. The pinned kit can do that
without a graphical session or web sources. `list` and `check` still
cover the core catalog. A vessel `.o` cannot import this module.

For a hosted build use a flat Linux NIL SDK with LLVM, `nil.std.ui`,
`webview.v1.mount` and jq. The GTK4 provider must export
`nilwebview_provider_v1_mount_gtk4`. Set the two source directories to
the `src` trees of [exec-nilf-web](https://github.com/exec-software/exec-nilf-web)
and [exec-nilf-webview](https://github.com/exec-software/exec-nilf-webview).
The kit finds sibling checkouts named `exec-nilf-web` and
`exec-nilf-webview`. For either missing checkout it also accepts the
older `exec-nil-framework-web` or `exec-nil-framework-webview` name.
The explicit source paths below take priority. Both projects remain
separate from the framework's recursive checkout.

```sh
export NIL_SDK=/absolute/path/to/host-sdk
export NILWEB_SRC=/absolute/path/to/exec-nilf-web/src
export NILWEBVIEW_SRC=/absolute/path/to/exec-nilf-webview/src
export NILWEBVIEW_PROVIDER=/absolute/path/to/libnilwebview.so
mkdir -p build
./dimension build code/anomalous.html/examples/local.matrix build/local.nil anomalous.html
./dimension stage build/imports anomalous.html anomalous.application
```

`build` accepts a Ny or Matrix entry file. `stage` needs a new destination.
It checks each selected API and writes the Dimension modules, manifests
and license. For a `nil.project.v1` application, add the staged directory
and both external source directories to `includePaths`. The host supplies
the provider at runtime. See the [consumer test](tests/consumer.sh) for a
complete project build and [ADR 0011](../../docs/adr/0011-hosted-html-consumers.md)
for the packaging decision.

| Check from the kit root | What it exercises |
| --- | --- |
| `make html-consumer` | Direct builds and external staged Ny and Matrix clients, including refusal on a closed view. No display required. |
| `xvfb-run -a dbus-run-session -- make html` | Consumer checks, checked exports, a native Matrix example, and WebKitGTK in the strict VM and a native client. |
| `xvfb-run -a dbus-run-session -- make html-https` | The same checks plus a successful HTTPS load with a temporary test CA. |

Browser checks require Python 3 and OpenSSL. They contact private loopback
servers, verify the DOM and request order, refuse untrusted TLS, block
unapproved navigation and exercise two views through parent and child
teardown. The HTTPS target also needs bubblewrap with mount namespaces and
`/etc/ssl/certs/ca-certificates.crt`. Only the test client sees the temporary
bundle. The fixture checks that the host bundle remains byte-for-byte
unchanged. No public site or running Anomalous desktop is involved.
