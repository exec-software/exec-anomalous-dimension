<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.html.profile

A Linux host can mount an embedded HTML control that retains website data
across launches. This is a source-only extension for Ny and Matrix. Keep
using [anomalous.html](../anomalous.html/readme.md) and `mount_html` for a
temporary view. Ordinary HTML consumers need no profile API.

## Mount a view

```ny
import anomalous.html
import anomalous.html.profile

# The host has provisioned a private directory and an empty GTK4 slot.
let result = mount_profile_html(provider, slot, directory)
if result.is_error() then return Result.Error(result.unwrap_error()) end if
let view = result.unwrap()
```

`mount_profile_html(provider: text, parent: Widget, directory: text) -> Result<html_control, text>`
configures a trusted provider and mounts one pending control on the UI
thread. Matrix spells the call `mount-profile-html with provider, slot, directory`.
Use a dedicated row or column of the host's NIL UI window.

Poll `poll_html` for `Ready` before calling `show_html` or loading a
page. Show the containing window separately. The [base control](../anomalous.html/readme.md)
checks the pending operation and sends navigation requests back to the
host. Mounting never opts the view into automatic navigation. Close with
`close_html`, including after a terminal failure. Check mount errors
before keeping a view. There is no fallback to temporary storage.

## Choose storage

The host chooses an existing, normalized absolute directory owned by its
account with mode `0700`. Protect the parent tree too. Never take the path
from a web page, URL, package or assistant. The provider checks and locks
the directory and manages its data and cache. Keep one profile per provider
context. Use independent processes for different profiles, and wait for the
previous owner to exit before reopening the same directory. Closing one
view does not erase its profile or promise to release the context lock.

Persistent site data can identify someone to a site. It cannot establish
the caller's identity to Anomalous. The host still owns consent, profile
selection, retention and removal. A page message grants no permissions.

## Build and test

Use the [base host setup](../anomalous.html/readme.md#build-and-verify)
with all three profile extensions available.

- The Linux NIL SDK must support `webview.v1.mount_profile` in the compiler,
  interpreter and native runtime.
- `NILWEBVIEW_SRC/nilwebview/profile.matrix` must export `mount-profile-view`.
  Keep the companion `NILWEB_SRC` include path.
- `NILWEBVIEW_PROVIDER` must point to a trusted GTK4 library exporting
  `nilwebview_provider_v1_mount_profile_gtk4`.

```sh
./dimension reach anomalous.html.profile mount_profile_html
./dimension stage /new/include/directory anomalous.html.profile
make html-profile-consumer
xvfb-run -a dbus-run-session -- make html-profile
```

Staging includes `anomalous/html.ny`, `anomalous/html/profile.ny` and both
manifests. Add that include directory and the two external source roots
to the project. Request the same dimension with `./dimension build` for a
direct hosted build. The extension cannot be linked into a freestanding
vessel or installed by the guest.

The tested combination was Linux LLVM [exec-nilf at 60fc910](https://github.com/exec-software/exec-nilf/tree/60fc9109765aeacdde89adbb1088dc6c37d3d745),
[WebView at af331e7](https://github.com/exec-software/exec-nilf-webview/tree/af331e753a1aee448bdcdea8d98dad812bece765)
and [Web at ce0c89b](https://github.com/exec-software/exec-nilf-web/tree/ce0c89ba06169b061e9d910c97d866f34ee772fe).
The kit does not install or change these external tools.

The consumer checks require no display. The graphical fixture uses one
loopback origin and two disposable directories. It seeds each separately
and checks its exact value after restarting each client in the strict VM
and natively. It also checks that the server never receives a request
for an unapproved link. See [ADR 0019](../../docs/adr/0019-optional-website-profiles.md).
