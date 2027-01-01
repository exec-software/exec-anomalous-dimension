<!-- Copyright (C) 2008 - 2026 Execute Software. All rights reserved.
SPDX-License-Identifier: MIT -->

# Session-bound application properties

A trusted host can bind one declared property to a person or agent.

For example, a writer can change Studio's theme while an assistant can
only read it. They can share a preference in the same context even when
they use separate sessions. A different context has a different value.

## Try it

Run these commands on x86-64 Linux with the kit SDK and Python 3.

```sh
./dimension reactor code/examples/studio.nildata theme
make properties
```

The first command finds Editor and shows the public property declaration.
The second stages the dependencies, runs the [API checks](../tests/properties.ny)
and starts a [Ny host](../examples/property_host.ny) in a temporary profile.
The [Linux test supervisor](../tests/property_host.py) launches two client
processes. It checks the kernel-supplied sender credentials on each packet
before selecting a role. Clients can ask to read or set a theme. They
cannot choose a role, path, property, label, tick or grant. The supervisor
alone writes the host's private input stream. Never connect that stream
to clients directly.

The test disconnects the writer before a queued edit runs. It checks that
the assistant still sees the last committed version. The host then restarts
and a surviving client needs fresh approval. A fixed test policy assigns
the two roles and supplies logical time. This checks Linux processes.
Authenticating a person or agent and confining their programs are separate
host responsibilities. These processes run under the same system account.

## Open one property

Use `./dimension stage NEW_DIRECTORY anomalous.properties` to include
application, admission, settings and warrant. Use Ny imports for the
modules whose types or functions you reference.

1. Verify the installed package and its declaration. Start a trusted
   [admission session](../anomalous.admission/readme.md#bind-a-session-and-check-a-receipt).
   Resolve the current caller, context, placement and target in the host.
2. Select a `property_rule` from independent policy. Pin the package,
   version, module, property name, declared type, storage label and
   `read` or `read_write` access. Reserve this interface for ordinary local
   preferences. Keep secrets, actions and executable configuration separate.
3. Call `open_property(store, session, source, rule, now, expires)`. A
   rejected open returns an inactive binding. The admission session and
   setting store remain private to the serialized host.

```ny
let rule = property_rule {
    package_id: "example.studio", package_version: "1.0.0",
    module_id: "example.studio.editor", property_name: "theme",
    value_type: "string", label: "personal", access: "read_write"
}
let theme = open_property(store, session, source, rule, now, expires)
let previous = read_property(theme, generation, source, who, now)
if previous.status == "missing" then
    let saved = write_property(theme, generation, source, who, now, text_setting("dark"), 0)
    if saved.status != "ok" then return 1 end if
end if
close_property(theme)
```

Resolve the live generation, source, subject and monotonic tick anew at
each read or write. The example above assumes one serialized host turn.
Use version zero for creation and the observed version for an update.
A conflict requires another read and a new decision about the edit.

| Declared type | Accepted setting |
| --- | --- |
| `string` | `text_setting` with at most 256 bytes |
| `boolean` | `boolean_setting` |
| `number` | `integer_setting` with a signed 64-bit value |

No fractional conversion is performed. A type mismatch with an existing
record returns no value, label or version. See [settings](../anomalous.settings/readme.md)
for statuses, snapshot recovery and concurrency requirements.

## End access

A changed caller, changed declaration, backwards tick or tick at or after
expiry retires the binding. A changed provider generation revokes the
parent session as well. `close_property(binding)` ends one binding across
all aliases. `revoke_admission_session(session)` ends all property access
and pending action approvals for that session. Revoke on disconnection,
policy change, package replacement or sign-out. The operation checks
the parent at dispatch. No grants are written to storage.

Bindings do not launch a module, satisfy its port requirements, grant its
declared capabilities or spend an unrelated action approval. Host code that
can access the objects can also modify their fields. Do not load untrusted
code into the host. See [the decision record](../../docs/adr/0006-application-properties.md).

## Present the current card's settings

Call `resolve_card_settings(binding, generation, source, subject, now)` on
the trusted host with the same arguments as a read. The returned plan
identifies the current instance and its declared action. It contains no
value or handle. Use the existing property binding for reads and writes
throughout inline, overlay and Uniscreen navigation. Check the active
surface and obtain independent approval for the verb before dispatch.
A changed caller or expired binding fails as it would on a read. See the
[Ny example and tests](../tests/card_settings.ny) and
[ADR 0095](../../docs/adr/0095-card-settings.md).
