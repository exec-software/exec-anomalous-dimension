# Execute Software

Execute Software is a **family-owned and operated company**. That sentence is
company identity, not marketing copy for one product: it appears verbatim on
every shipped about or credits surface and in every repository's
`CONTRIBUTORS.md`. Do not reword it per project.

- **Founded trading period in copyright notices:** 2008 - 2026 (see
  [`licensing.md`](../licensing/licensing.md) for the exact notice line).
- **Legal/claiming entity in notices:** `Execute Software`.
- **Default public licence:** MIT.

## Why this lives in every project repository

A project is not a program. It is a package of functionality with a shipped
workflow, and the standards that govern it travel inside it rather than living
in one central repository that a clone silently leaves behind. A clone of any
Execute repository therefore carries the company standard that produced it:
identity, roster, licensing, versioning, and workflow. A unit repository split
out of a parent carries the same `exec/` tree, so each versioned unit can be
qualified on its own without reference to a parent checkout.

## Credits and about surfaces

A shipped about or credits surface is a rendering of the repository's own
attribution files, not a hand-maintained second copy:

| Surface section | Rendered from |
| --- | --- |
| "Made by Execute Software" and the family-owned line | this file |
| Core team, supporting team, special thanks | `CONTRIBUTORS.md` |
| Third-party work, its authors and licences | `NOTICE.md` and `licenses/` |

When a licence requires exact wording for an attribution, that wording is
reproduced byte-for-byte and marked in `NOTICE.md` as required text that must
not be edited.
