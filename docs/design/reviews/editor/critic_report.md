# Stage 7: Critic Review (editor, single pass)

*   **Target:** [editor.md](../../editor.md), FeatureRange lines 1-527
*   **Context:** [brainstorm.md](../../brainstorm.md), [decisions.md](../../decisions.md),
    [v1-core.md](../../v1-core.md)
*   **Reviewers:**
    *   egm-design (feature-spec-standard): completed
    *   egm-structural (feature-spec-standard): completed
    *   egm-style: completed
*   **Mode:** consolidated, single pass (no resolve step)
*   **Date:** 2026-12-02
*   **Totals:** 0 Blockers, 24 raw Majors (15 after merging), about 30 Nits

The structural reviewer confirmed that the heading hierarchy, section order,
required sections, and every in-doc anchor are correct.

## 🟡 Major (merged)

| # | Finding | Raised by | Lines |
| --- | --- | --- | --- |
| K1 | **Two performance targets.** Goal 8 says "within one frame (16 ms)", but Keeping it fast and the NFR say "under 2 ms per key at any entry size" and cite Goal 8. "Any entry size" is also false for a paste, a show-markdown toggle, an entry switch, or a single 6,000-word paragraph. Only restyle time is measured. The full keystroke path (writing the binding to SwiftData, `@Query` redraws, comparing strings in `updateNSView`) isn't. | style, structural, design | 78, 333-334, 474-475, 493-494 |
| K2 | **Links are both formatted and not formatted.** Goal 3 and decisions say links are plain text. Goal 2 lists "link". The Non-Goals say "A link is formatted, but clicking it doesn't". Future Improvements lists links twice. | style, structural (+ Stage 6 #1) | 58-64, 91-92, 522-524 |
| K3 | **Phantom "always hidden" and "default" styles.** There's no setting, and Alternative D rejected always-hidden. | all three (+ Stage 5, Stage 6) | 220, 290 |
| K4 | **The Risks row contradicts Keeping it fast and entry 10.** "Full restyle on multi-paragraph edits and on `updateNSView`" would mean a full restyle on every key, because each key writes the binding. | all three (+ Stage 5, Stage 6) | 506 vs. 319-334 |
| K5 | **The per-paragraph cache.** It's keyed by a range that shifts on every edit, which is the drift risk itself, and it saves almost nothing (under 1 ms scans). A stale range past the end of the text raises `NSRangeException` (a crash) inside `processEditing`, so the impact is understated. **Drop it, and rescan on demand.** | design (+ Stage 5 both) | 330-331, 506 |
| K6 | **Caret and visibility are circular.** The doc doesn't say which caret computes the hidden ranges. With "show at cursor", `CaretRules` can never fire, or it skips a character (Stage 5). It also doesn't say which end of a selection counts as the caret, and Shift+Arrow takes invisible steps across `**`. | design (+ Stage 5 ZO1, Stage 6 #3) | 256-292 |
| K7 | **Prompts show on every blank line**, including the 6 pt separator lines in old entries. A full-size label on a 6 pt line overlaps the next paragraph. Right after Tab, the next prompt shows at once. **Narrow it: only on the last blank paragraph, or right after a prompt heading.** | design (+ Stage 5 ZO3, Stage 6 #4) | 68-70, 349-357 |
| K8 | **Undo can leak between entries.** The window's undo manager is shared, and the same `NSTextView` may be reused when switching entries, so ⌘Z after a switch could replay the old entry's edits onto the new body. **Use `.id(entry.id)` or a per-view undo manager cleared on switch, and loading text from outside must never be an undo step.** | design (+ Stage 5 Catalyst 2) | 328-329, 495-498 |
| K9 | **⌘B/⌘I misses common cases:** the caret inside a bold word with no selection (decisions say it should unwrap), a selection that includes the symbols (gives `****x****`), `***x***`, and partial selections. The table's rows also overlap with no precedence rule. | design, structural | 362-376 |
| K10 | **Unlisted TextKit and AppKit risks:**<br>• Any `layoutManager` access silently and permanently switches the view to TextKit 1.<br>• Restyling during marked text (⌥E accents, CJK input) can break it.<br>• Setting attributes on a caret move triggers `processEditing` again, so the delegate has to filter on `.editedCharacters`.<br>• Autocorrect and text replacement still change characters, which contradicts "never changes characters on its own" (also style #5). | design, style | 319-327, 378-386, 495-498, 507 |
| K11 | **Alternatives skip the core mechanism.** Hiding symbols with a 0.1 pt clear font was never weighed against TextKit 2's `NSTextContentStorageDelegate` (display-only paragraph attributes) or TextKit 1 null glyphs. | design | 397-487, 305-306 |
| K12 | **The v1-core change is understated.** "Nothing else changes" isn't true: entry 36 (`EntryDetailView` gets a toolbar, `kind`, and state), entry 26 (`RememberApp` gets a Format menu), and entry 41 all change. Prompts for `EntryKind.unknown` aren't defined. | design, structural | 82-83, 199-204 |
| K13 | **The Overview and CUJ 3 describe the rejected raw mode.** "Switches to the plain markdown" vs. the chosen "every symbol faded in place". | structural | 20, 132 |
| K14 | **The `MarkerVisibility` table and tokens are inconsistent.** The rows overlap with no precedence (a list marker with show-all on). `.listMarker` is listed under content tokens. `.boldItalic` has no token. Several Styles rows aren't tokens. | structural | 256-307 |
| K15 | **Overstated claims.**<br>• TextKit behaviour in `processEditing` ("nothing flickers", "not recorded in undo") is stated as fact but wasn't tested by the spike.<br>• The TextKit 1 fallback has no trigger.<br>• The Alternatives E, F, and H rejections restate the decision, not the trade-off.<br>• Alternative C's "Its own rules" reads backwards. | style, structural | 322-324, 507, 432-434, 453-487 |

## 🟢 Nits (grouped)

*   **References:**
    *   "Open Question 7" doesn't exist (all three reviewers).
    *   "self-test", "kit speed test", "build step 1", and "manual check N"
        point into the plan.
    *   "file 41" vs. "entry 41".
    *   `entry.kind` vs. `kindValue`.
    *   The spike README isn't a link, and its branch isn't stated.
*   **Wording:**
    *   "20 pt indent on both lines".
    *   "a paragraph is text between two line breaks" (the first and last
        paragraphs aren't).
    *   "isn't a space" should say whitespace.
    *   "tiny and invisible".
    *   "mostly".
    *   "turns it into the real thing".
    *   Subjective verdicts ("felt right", "a solved problem").
    *   "may not allow hiding" is speculation.
    *   Inline code broken across lines, which makes invalid selectors.
    *   16 ms assumes a 60 Hz display (120 Hz is 8.3 ms).
*   **Open Questions:** "The caret on blank lines" is already settled, so it
    should be a Risks row.
*   **Scope notes:**
    *   A 24 pt list indent won't line up under `10.` or nested lists.
    *   Return in a list doesn't continue the marker. Say so.
    *   Renaming a kept prompt heading brings the prompt back. Say that's
        accepted.
    *   SwiftUI's default ⌘B/⌘I may be defined twice.
    *   Find (⌘F) on hidden symbols isn't covered.
    *   Alternative E's "reflows" applies to the chosen design too.

## Round status

*   Not clean, with 15 merged Majors. This was a single pass in consolidated
    mode, so nothing was resolved here.
*   Failed reviewers: none.
