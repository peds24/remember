# Stage 8: Intermediate Zoom Out (editor)

*   **Target:** [editor.md](../../editor.md) (935 lines, unchanged since
    Stage 5)
*   **Context:** brainstorm.md, decisions.md, v1-core.md (the editor-related
    parts), and the Stage 5, 6, and 7 reports
*   **Reviewer:** egm-zoom-out (zoom-out standard)
*   **Mode:** consolidated
*   **Date:** 2026-12-02

**Verdict:** the core design is sound and the right size. Most of the Stage 6
and 7 findings are wording fixes or deletions. About a third of the proposed
remedies would add machinery a one-person reading-notes editor doesn't need.

The recommended set below:
*   **Removes:** one kit type, one cache, one state field, one callback, and
    two risk rows.
*   **Adds:** one rule (`.id`), one setup line, and one guard.

## Part A: The proposed remedies

### Adopt: these make it simpler

| # | Severity | Remedy | Fixes |
| --- | --- | --- | --- |
| A1 | Major | **Delete `CaretRules`, `hiddenRanges`, and `hidden`, plus their tests.** With "show at cursor", the caret can't enter a span without its symbols already faded, because `full` includes both edges. As written, the rule skips a character and test 727 locks that in. Replace it with one sentence: "With a selection, every span that touches it shows its symbols." | S5 ZO1, S6 #3/#7, K6 |
| A2 | Major | **Delete the per-paragraph cache, and rescan on demand** (under 1 ms). The only state needed is the previous caret location. This also deletes Risks row 1. | S5 ZO2/Catalyst 1, K4, K5, S6 #5, nit 14 |
| A3 | Major | **The prompt shows only when the caret is on an empty last line, and the line before it is empty or there isn't one.** That fixes the separator-line flashing, the overlap, the immediate next prompt after Tab, and Tab on separators. The CUJs and checks already assume it. | S5 ZO3, S6 #4, K7 |
| A4 | Major | **`.id(entry.id)` on `EntryEditor`.** I checked v1-core: `MainView` has no `.id` and `EntryDetailView(id:)` is reused, so the undo leak is real. A fresh view per entry sets the text once in `makeNSView`, removes the `tv.string != text` branch, and needs no string comparison in `updateNSView`. Add a per-view `UndoManager` only if ⌘Z still leaks. | K8, S5 Catalyst 2, B3 |
| A5 | Nit | **One owner for `showsAllMarkdown`:** it lives in `EntryDetailView` and is exposed to the menu with `focusedSceneValue` / `@FocusedBinding`. `EntryEditor` takes a plain `Bool`. Drop `toggleShowMarkdown`, the callback, and "reset when the entry changes". | S5 ZO6, Catalyst aside |
| A6 | Nit | **Deletions and wording:**<br>• **Links:** remove "or link" (58) and the "Clickable links" non-goal, and merge 522 and 524.<br>• **Phantom styles:** delete them (220, 290-292).<br>• **Overview and CUJ 3:** "shows every symbol in place".<br>• **v1-core touch list:** entries 26, 36, and 41.<br>• **Visibility table:** "first matching row wins", with the list-marker row first, and no `.boldItalic` token.<br>• **Open Questions:** delete the blank-caret item, which is already in Risks.<br>• **Literata:** bundled by v1-core entry 29.<br>• **Workflow terms:** one sentence pointing to decisions "Command bar first".<br>• **References:** "Open Question 7", file vs. entry 41, `kindValue`. | K2, K3, K12, K13, K14, S6 #6/#8, nits |
| A7 | Nit | **One performance target.** User-facing: "typing feels immediate on the 36,000-character sample". Internal: restyle under 2 ms (the debug log). Delete "at any entry size". No `os_signpost` for the full path unless typing feels slow. | K1 |

### Reject or defer: these would make it heavier

| # | Severity | Remedy | Why not |
| --- | --- | --- | --- |
| R1 | Major | A custom `.rememberMarker` text attribute | It's a second, more durable cache. A2 removes the problem instead. |
| R2 | Major | Writing to SwiftData on idle (~300 ms), with a flush path | It's premature, nothing measured it, and it adds a data-loss path. Revisit only if check 6 feels slow. |
| R3 | Major | Weighing `NSTextContentStorageDelegate` or TextKit 1 null glyphs (K11) | The spike proved the 0.1 pt approach. Hiding with a delegate changes the displayed string, which means an offset map, the exact bug class the design avoids. At most one line in Alternatives. |
| R4 | Nit | An accessibility offset map | It's already accepted in the NFR, and a wrong map is worse than reading the stars. |
| R5 | Nit | ⌘B across paragraphs (`[TextEdit]`) | The beep is the author's stated call. |
| R6 | Major | K9's extra ⌘B/⌘I cases | Adopt only "first matching row wins", and widen unwrap to "the selection **or caret** is inside a span of that kind", which matches the decision. No other cases. |
| R7 | Nit | A custom caret on blank lines | It's already accepted, and the insertion indicator changed in macOS 14. |
| R8 | Major | New risk rows for TextKit quirks (K10) | No new rows. Put three setup facts in entry 9 instead: never touch `layoutManager`, skip the restyle while `hasMarkedText()`, and turn off automatic spelling correction. The `.editedCharacters` filter is already there (787). |
| R9 | Nit | 120 Hz, Find on hidden symbols, renaming a kept prompt heading, the `10.` indent, ⌘B defined twice | Ignore. One exception: add "Return in a list doesn't continue the marker" as a Non-Goal. |
| R10 | Nit | Drawing the prompt in `drawBackground` | Neutral once A3 limits it to the last line. |

## Part B: New findings

*   **B1 (Nit):** `.blank` has no characters to style. Say that the blank
    style goes on the paragraph's line break, and that the empty last line
    uses `typingAttributes`.
*   **B2 (Nit):** the rules are still written twice, and the copies drift
    (Stage 5 ZO7). After A1 and A2, the Technical Plan should describe
    behaviour only and point to entries 1-6 for signatures.
*   **B3 (Nit):** `updateNSView` compares the whole body on every key. A4
    removes that.
*   **B4 (Nit, outside the doc):** `Spikes/EditorSpike/build/` on `main` has
    2,000+ build files. Line 516 points to a README that only exists on
    `spike/editor`, so name the branch. Don't commit `build/`.
*   **B5:** no finding on Goal 9, the scanner, the boundary, the Non-Goals,
    or Alternatives A-H.

## Recommended minimal change set

1.  **Caret rules:** delete `CaretRules`, `hiddenRanges`, `hidden`, and
    their tests. Add the one-sentence selection rule.
2.  **Cache:** delete the format cache and Risks row 1, and keep only the
    previous caret location.
3.  **Prompts:** show them only on an empty last line.
4.  **Entry switching:** `.id(entry.id)` on `EntryEditor`. Set the text once
    in `makeNSView` and simplify `updateNSView`. Add a per-view
    `UndoManager` only if it's needed.
5.  **Show markdown:** one owner for `showsAllMarkdown`, through
    `focusedSceneValue`.
6.  **⌘B/⌘I:** first matching row wins, and unwrap when the selection or
    caret is inside a span.
7.  **Entry 9 setup:** automatic spelling correction off, never touch
    `layoutManager`, and skip the restyle during marked text.
8.  **Wording and deletions:**
    *   links
    *   phantom styles
    *   the Overview and CUJ 3
    *   the v1-core touch list
    *   the duplicate Open Question
    *   the Literata source
    *   workflow terms
    *   one performance target
    *   Return in a list as a Non-Goal
    *   the `.blank` sentence
9.  **Optional:** collapse the duplicated signatures in the Technical Plan.

**Not adopted:**
*   the custom marker attribute
*   idle-write coalescing
*   the full-path signpost
*   the content-storage delegate alternative
*   the accessibility offset map
*   multi-paragraph emphasis
*   a custom blank-line caret
*   new risk rows
