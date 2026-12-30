# Dimension roadmap

## Package qualification

The first source candidate is `v1-rc.1`.

- Reproduce the [Djinn package](djinn.md) in two clean checkouts at the same revision and compare SHA-256 digests.
- Verify that the archive contains the Ny workbench, application kit and examples, preserving the existing SDK archive selection.
- Run the workbench checks with the pinned NIL tools and verify the original package inventory separately.

Advance the package version only after recording the results in the release review.

## Guest page surface

**Candidate for Photon.** An independent Ny guest needs a scrollable
panel for a locally rendered page. This is a proposed host contract.
There is no public page surface or trusted activation event in `v1-rc.1`.

### What can be reused

The [native vessel fixture](../code/anomalous.rite/readme.md) can fill
one solid rectangle of at most 1,338 pixels and read inserted session
text. Neither operation identifies a focused control. Physical input,
display updates and semantic surfaces are still listed as specified.
The [hosted desk](../code/anomalous.desk/readme.md) can inspect shape
metadata and look up shortcuts. It cannot authenticate an input event.

Uniscreen already [draws clipped rows](https://github.com/exec-software/exec-anomalous/blob/e3b0e64b6f4c682c688a007e9667862237d03198/docs/adr/0245-render-lambda-in-bounded-rows.md)
and [tracks enabled controls during paint](https://github.com/exec-software/exec-anomalous/blob/e3b0e64b6f4c682c688a007e9667862237d03198/docs/adr/0249-explore-the-painted-unibar.md).
These are private presenter features. The guest text renderer at that
revision covers printable ASCII. The [Linux WebView](../code/anomalous.html/readme.md)
remains a separate hosted control.

### Smallest useful contract

1. The host supplies a panel identity unique to this mount, viewport
   width and height, scale, scroll offset and a layout revision. Use the
   same coordinate transform for painting, clipping and hit testing.
   A scroll, resize or scale change invalidates the previous hit regions
   and pending activations until the new revision is presented.
2. Accept one bounded frame of checked solid rectangles, literal UTF-8
   runs with x, baseline, font size, bold and colour, and enabled controls
   with local IDs and bounds. Validate the complete frame before replacing
   the displayed revision and its hit regions together. Reject malformed
   text, overflowing geometry or excess work without a partial update.
3. The host owns keyboard focus, scrolling and input provenance. Activate
   on release over the same visible, enabled control that received the
   press, or by keyboard on the focused control. Deliver one activation
   for the mounted panel, presented revision and control ID. Consume it
   once. A page message or caller-supplied coordinates cannot mint it.
   Check any resulting privileged action separately.

### Evidence needed before exposing the API

Exercise a Ny guest with a local page, multibyte text, an overlapping
button and a scrolled viewport at two scales. Verify the displayed
pixels and the activated control agree. A rejected frame must preserve
the last good frame and hit map. Test pointer cancellation, focus loss,
disabled controls, replay and a queued activation after scrolling,
resizing, relayout or remounting. None may activate a stale target.
Page rendering and local controls must be testable entirely offline.
