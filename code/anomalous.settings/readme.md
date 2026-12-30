<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# anomalous.settings

**Hosted preview.** One trusted Linux host can share an in-memory store
or a durable snapshot across cooperating modules. For example, an editor can change its theme
while a preview reads the same preference. Both use the same package,
module, context and property identifiers. No lookup walks a path or
inherits values from a parent scope.

The store holds the current configuration. Keep tagged items and Reliquary
artifacts separate. A settings version detects stale writes. It carries
no history and cannot substitute for a journal.

## Host setup

Create one store with `new_settings_store()`. Each call makes an independent,
empty store in memory. The host supplies a `settings_scope` with `package_id`,
`module_id` and `context_id`, an exact record label and the access mode
`read` or `read_write`. Use `bind_setting` for one exact property. It rejects
an empty name. A sibling lookup or write returns `denied` even when the
sibling is absent or carries the same label. Reserve `bind_settings` for
a host that needs every property under the given scope and label.
For an application declaration and a live caller, use
[session-bound properties](../anomalous.properties/readme.md).
Bind once per client. An unknown mode, invalid scope
or label, or exhausted session table produces an inert session.

```ny
let store = new_settings_store()
let scope = settings_scope {
    package_id: "org.example", module_id: "editor", context_id: "work"
}
let editor = bind_setting(store, scope, "preference", "theme", "read_write")
let preview = bind_setting(store, scope, "preference", "theme", "read")
let saved = write_setting(editor, "theme", text_setting("dark"), 0)
close_settings(editor)
let theme = read_setting(preview, "theme")
close_settings(preview)
```

Only the host should choose bindings. Keep store and session fields internal.
Ny exposes fields to code in the same process. Anyone with access to those
objects must be trusted. Do not load untrusted clients or store secrets.
The model authenticates nobody and grants no kernel rights. Serialize calls
on one host thread. The in-memory constructor performs no disk I/O.

## Keep settings across restarts

Use **`open_portable_settings(directory, create)`** for native Linux
programs and stores shared with the interpreter. Both runtimes read and
write identical ADKS1 bytes for integers, booleans and text without NUL.
An embedded NUL in a saved value returns `invalid_snapshot` on open.
Writing one returns `invalid` without changing the file or record version.
Empty strings, UTF-8 and text up to 256 bytes remain valid.

Reserve `open_persistent_settings` for interpreter hosts that need the
original byte-exact text contract. Native NIL cannot represent an embedded
NUL in text and can stop the process if that entry point encounters one.
If a legacy snapshot contains NUL, reopen it with the interpreter. Only
replace such values through an authorized, versioned update. Ordinary
stores require no migration.

Pass an absolute path to an existing directory owned by the host user
with mode 0700 and no trailing slash. Keep its ancestors trusted and stable. This path belongs to the
Linux adapter. The key stays a package, module, context and property tuple.

1. On first setup, pass `true` for exclusive creation. For all subsequent
   opens pass `false`. A missing or damaged snapshot is an error.
2. Check `opened.status == "ok"` before passing `opened.store` to
   `bind_settings`. Error results carry an inert store. Bind each client
   again on every open. Sessions and permissions are never restored.
3. Use the regular read and write calls. Every successful write publishes
   a complete snapshot and synchronizes the parent directory before it
   acknowledges the version.
4. Call `close_settings_store(opened.store)` and check its result, including
   after an error. Closing revokes every binding on that store and releases
   its advisory lock. A second close is safe.

`settings_current(session)` is a host preflight for companion objects such as
an Oculus layout file. For a memory store it checks binding liveness. For a
persistent store it also checks the directory, private files, retained lock
token and snapshot digest. A failed storage check retires the whole store.
A closed or stale binding fails without affecting a replacement. Always
check the result of the subsequent write. Preflight reserves no version.

The host owns `settings.bin` and `settings.lock`. Do not move, delete or
replace the lock file. All writers must observe this protocol. The runtime can
confirm it holds a token but cannot establish that another process has
left the same lock inode at the path. A competing
open returns `lock_unavailable`. `already_exists` means exclusive creation
refused to replace an existing snapshot. After `create_uncertain`, check
the destination by opening with `false` before any retry. An invalid
directory, non-private file, malformed snapshot or read failure must be
investigated. Never fall back to an empty store automatically.

The [workbench example](../examples/workbench.ny) stores a selected view
under a shell-owned context. Keep larger layouts in an authorized object
store. A compact, stable reference can fit a text setting. Resolve that
reference and check access again before use.

[The snapshot format](../../docs/adr/0004-hosted-settings.md) detects
accidental corruption. It offers no encryption, authenticity, history or
protection against restoring an older valid snapshot.

## Read and update

Check `status` before using a result. On `ok`, `setting.kind` selects the
active field. A read returns a snapshot along with its label and version.
Durable reads verify the retained digest before returning a cached value.
The first read or publication that detects changed storage returns
`storage_changed`. Further calls refuse access until the host reopens.

| Constructor | Kind | Field |
| --- | --- | --- |
| `text_setting(content)` | `text` | `setting.content` |
| `integer_setting(quantity)` | `integer` | `setting.quantity` (signed 64-bit) |
| `boolean_setting(enabled)` | `boolean` | `setting.enabled` |

Pass version zero to create a property. The host binding supplies its label.
For updates, pass the exact positive version from the last successful read or
write. A write advances that property's version by one. Its type and label
stay fixed. `close_settings(session)` withdraws that binding, including all
aliases. Closing again is harmless. Reusing a slot cannot revive an old session.

| Status | Meaning |
| --- | --- |
| `missing` | The scoped property has no value. |
| `denied` | The session, access mode or record label does not permit the operation. |
| `conflict` | The expected version differs. Read again before deciding whether to retry. |
| `type_mismatch` | An update attempted to change the kind. |
| `invalid` | The property, value or expected version is malformed. |
| `full` | The store cannot accept another property. Existing entries remain writable. |
| `exhausted` | The version cannot advance without overflow. |
| `encode_failed` | No candidate was published. Check the input and host runtime. |
| `storage_changed` | Storage disappeared or changed. Close the store and recover before continuing. |
| `uncertain` | Publication failed or its durability could not be confirmed. Close, reopen and inspect the version before retrying. |

Failures return no record data. Policy and version refusals leave storage
unchanged. A label mismatch is distinguishable from a missing key. Labels are exact local
policy inputs and provide no confidentiality guarantee.

## Bounds and evidence

Each store holds up to 64 records and 16 live bindings. Each identifier
and label is 1–64 ASCII bytes, using letters, digits, underscores, hyphens
and single dots between nonempty parts. Matching is case sensitive. Text
values may be empty and use up to 256 bytes. No input is truncated.

The [Ny checks](../tests/settings.ny) cover scope separation, labels,
read-only access, invalid inputs, version conflicts, revocation, slot reuse
and capacity. [Restart tests](../tests/persistence.sh) also cover lock
contention, file permissions, damaged snapshots and stale sessions.
`make portable-settings` exercises the shared format. Set
`DIMENSION_SETTINGS_NATIVE=1` with a matched Linux LLVM SDK to exchange
snapshots between the VM and native processes in both directions.
The [Matrix example](../examples/settings.matrix) prints
`Editor theme is dark.` Run it from the kit root with the local SDK.

```sh
mkdir -p build
./dimension build code/examples/settings.matrix build/settings.nil anomalous.settings
.execute/toolchain/nil-sdk/bin/nilinterpreter --no-ai --strict-bounds build/settings.nil
```
