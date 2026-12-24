# Licensing and attribution standard

## Default licence

Execute Software's default public licence is **MIT**, with this exact notice
line:

```
Copyright (C) 2008 - 2026 Execute Software.  All rights reserved.
```

The two spaces after the period are part of the house notice; keep them. The
root [`LICENSE`](../../LICENSE) carries this text unmodified.

Known drift to correct when it is encountered rather than copied forward:

- A notice naming an individual (`Copyright (c) 2026 Nathan Young`) where the
  work is company work. The entity in the notice is `Execute Software`.
- A repository on a different licence than its siblings without a recorded
  reason. A project may ship under Apache-2.0 or another licence when there is
  a reason to, but that reason belongs in a decision record in the project, not
  in an unexplained `LICENSE` swap.

## Per-unit licensing

Every unit repository split out of a parent carries its own `LICENSE`,
`CONTRIBUTORS.md`, and `NOTICE.md`. A unit is distributed on its own, so a
licence that exists only in the parent does not travel with it.

## Third-party work

Anything made by others that a project includes, links, bundles, or derives
from is recorded in `NOTICE.md` with its name, author, and licence, and its
full licence text is bundled under `licenses/`. Record the origin and licence
of a dependency when it is added, not at release time.

Retain existing copyright and third-party notices. Where a licence requires
exact attribution wording, reproduce it byte-for-byte and mark it in
`NOTICE.md` as required text that must not be edited or reflowed.

## Secrets

Keep local configuration and secrets outside the source tree. If a credential
is committed, revoke or rotate it and review historical exposure; removing the
current file does not remove the credential from history.
