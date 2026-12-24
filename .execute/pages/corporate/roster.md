# Company roster

The canonical list of Execute Software people and the roles they are credited
under. A project's `contributors.md` credits only the roles that project
actually used; it never invents a role that does not appear here, and it never
credits a person under a role they did not hold on that work.

The three groups are distinct and are not interchangeable. **Core team** made
the work. **Supporting team** sustained it without being on the core team.
**Special thanks** made it possible without contributing to it. Moving a person
between them is a statement about that person, so it is a company-level change
and never a tidy-up.

## Core team

| Person | Roles |
| --- | --- |
| Nathan Young | Programming, Audio |
| Eli Young | Programming |
| Evie Young | Art |
| Elizabeth Young | Human Resources & Operations |

## Supporting team

Recognised for sustained contribution and support to Execute Software work
without being on the core team.

| Person | Note |
| --- | --- |
| George Gilbert | Supporting team |
| Ryan Nierman | Supporting team |

## Special thanks

Recognised for support that made the work possible without being contribution
to the work itself. Not a role, and not ordered by discipline.

| Person | Note |
| --- | --- |
| Jennifer Young | Special thanks |
| Lance Young | Special thanks |

## Credit order

Within a role, order people alphabetically by first name. Order roles with the
disciplines that produced the work first (Programming, Art, Audio), then
Human Resources & Operations. Keep the order stable between releases so a
reader can diff two credits surfaces meaningfully.

## Changing this file

Adding, removing, or renaming a role is a company-level change: update this
file, then re-render each project's `contributors.md` from it. Do not fix a
credit in one project's `contributors.md` alone, because the next render will
overwrite it.

## Rendered, 2026-12-23

All four public repositories were re-rendered from this roster. They had
carried four different structures between them: one flat list under three
different headings, and George Gilbert and Ryan Nierman filed as core
contributors in three of them and under special thanks in the fourth.

What changed, and why each is a statement rather than a tidy-up:

- **George Gilbert and Ryan Nierman are supporting team everywhere.** They had
  stood as core contributors in three repositories. This is the group defined
  above for sustained contribution without being on the core team.
- **Evie Young is credited under Art** in the three repositories she was absent
  from. Each of them carries its own graphics, which is the evidence the credit
  rests on.
- **Jennifer Young and Lance Young are credited** for the first time in any
  repository.
- **Audio is credited nowhere.** None of the four contains an audio asset, so
  Nathan Young appears under Programming alone. A role this roster lists is
  still only credited where the work exists.

| Repository | Licence header | Branch |
| --- | --- | --- |
| `exec-anomalous` | MIT | `main`, local only, repository push blocked |
| `exec-nil-framework` | MIT | `docs/credits-roster` |
| `exec-antimatter` | MIT | `docs/credits-roster` |
| `exec-beholdd` | **Apache-2.0** | `docs/credits-roster` |

Beholdd is Apache-2.0 and its header says so. A uniform header would have
mislabelled its licence, which is the kind of error a credits render is well
placed to introduce.

The filename stays `CONTRIBUTORS.md` in all four. Lowercase is the spec for new
projects, and renaming a file four public repositories already link to is a
separate change.
