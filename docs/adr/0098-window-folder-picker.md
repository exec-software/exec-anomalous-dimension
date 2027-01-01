<!-- Copyright (C) 2008 - 2027 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# 0098 · Attach directory selection to the owning UI window

Proposed for the hosted Linux preview on 2027-01-01.

## Problem

A notebook editor can display a mounted WebView inside a native window.
The standalone browser's folder intrinsic is unavailable in this host.
Choosing a file inside a folder cannot open empty directories. Paths sent
by the page cannot authenticate a user selection. A late response can
also arrive after the host cancels the outstanding picker.

## Decision

Use the optional [anomalous.folder](../../code/anomalous.folder/readme.md)
dimension with the host window and NIL's native folder dialog. Retain a
detached copy of the parent and dialog handles. Match the event kind,
owning window and exact target before changing request state. Unrelated
events leave the request live. Every matching reply is terminal, including
invalid results. Aliases share that decision.

An unchecked reply or empty payload denotes cancellation. The new folder
provider captures acceptance before moving path bytes. Accept only checked,
absolute local UTF-8 paths without NUL. Preserve spaces and Unicode exactly. Never derive a
path from a checkbox flag. Explicit cancellation suppresses any queued
selection before attempting native dismissal, even if the provider no
longer has the dialog. Do not retry with an unrelated control.

## Tradeoffs

The host keeps a pending request and polls two independent event streams
when a WebView is mounted. The UI owner is trusted. A Ny object cannot
authenticate arbitrary constructed events. The result conveys no directory
handle, read authority or stable identity. File policy and revalidation
remain with the host. The hosted picker does not change native document
protocols, editor saves or existing standalone browser APIs. A matched
UI provider is required. An older SDK can inspect metadata while explicit
compilation refuses the missing dependency.

## NIL dependency

The [initial NIL revision](https://github.com/exec-software/exec-nilf/commit/49ee95ae68fd5e7e479a6d8ea8c45f6b24185c2e)
pairs compiler and runtime `c3e2742d` with standard library `12a88837`.
An earlier UI build could report a selected path with its acceptance flag
clear, and an immediate dismissal after two earlier file choosers could
leave GTK processing work for a destroyed dialog. The tested provider
captures acceptance before moving the path and schedules presentation on
the next GTK dispatch. Dismissal cancels any queued presentation. The
Linux fixture keeps the immediate dismissal case with no delay.

The [paired editor SDK](https://github.com/exec-software/exec-nilf/commit/3fed55949064c092379cf12772c86057e7795b4c)
pairs compiler `698a169a` and standard library `4423763a` on the editor's
`49977115` base. The initial revision lacked native compilation of rooted
directory checks. The paired SDK passed both routes with a mounted HTML
view, directory selection, exclusive creation and reopening of UTF-8 text
with CRLF. The picker remains independent of the editor.

## Verification

Run `DIMENSION_FOLDER_NATIVE=1 make folder` for target and window mismatch,
missing target, non-dialog input, single consumption across aliases, invalid
paths, Unicode, empty replies and cancellation races. Run `make folder-linux`
for the real native chooser attached to the host of a mounted HTML control,
with separate strict VM and native runs on an isolated virtual display.
Check the X11 transient parent, the exact absolute path with spaces and
Unicode, immediate dismissal and withdrawal after native acceptance.
Verify that the mounted control remains usable. Test both an empty folder
and the same folder containing a single file. The GTK location entry can
append the sole child's name. The isolated keyboard fixture first pastes
a nonmatching suffix, then removes it before submitting. The consumer
still requires the exact original directory. Repeat the ordinary kit checks with an
older SDK to confirm that unrelated consumers remain usable.
