# Consolidated Review: editor.md

*   **Target:** [editor.md](../../editor.md) (935 lines)
*   **Mode:** consolidated. All five stages ran with no checkpoints and no
    fixes applied in between.
*   **Date:** 2026-12-02
*   **Stage reports:**
    *   [zoom_out_report.md](./zoom_out_report.md) (Stage 5)
    *   [comprehension_report.md](./comprehension_report.md) (Stage 6)
    *   [critic_report.md](./critic_report.md) (Stage 7)
    *   [intermediate_zoom_out_report.md](./intermediate_zoom_out_report.md) (Stage 8)
    *   [implementation_readiness_report.md](./implementation_readiness_report.md) (Stage 9)
*   **Reviewers:** 12 dispatched, 12 completed, none failed.

## Verdict

*   **The design is sound and the right size.** No reviewer wants to change
    the approach:
    *   a native TextKit 2 view
    *   markdown as the only stored form
    *   attribute-only styling
    *   rules in RememberKit with tests
    *   five kinds of markdown
*   **The kit rules are close to ready.** Every expected value in the tests
    was hand-checked by two reviewers and is correct.
*   **The plan isn't ready to build**, because of 2 Blockers and about 15
    real Majors, nearly all in the text view and its hookup.

Many findings are the same problem seen from different stages. Stage 8 audited
the proposed fixes: the most useful ones **delete** parts of the design rather
than add to it.

## Prioritized tasks

### 🔴 Blocker

| # | Task | Traces to |
| --- | --- | --- |
| T1 | **Delete `CaretRules`, `hiddenRanges`, and the `hidden` state, plus their tests.** With "show at cursor" they can never fire correctly, and as written they skip a visible letter. Add one sentence instead: with a selection, every span it touches shows its symbols. | S5 ZO1 · S6 #3, #7 · K6 · S8 A1 · S9 X1, S17 |
| T2 | **Give each entry its own editor:** `.id(entry.id)` on `EntryEditor`, with the text set once in `makeNSView`. That stops undo leaking between entries and removes the `tv.string != text` branch. If ⌘Z still reaches old edits, the view gets its own `UndoManager`. Add a manual check: edit A, switch to B, ⌘Z, and B is unchanged. | S5 Catalyst 2 · K8 · S8 A4, B3 · S9 X2 |

### 🟡 Major

| # | Task | Traces to |
| --- | --- | --- |
| T3 | **Delete the per-paragraph cache and rescan on demand.** Keep only the previous caret location (clamped). Delete Risks row 1. | S5 ZO2, Catalyst 1, ZO4 · S6 #5, nit 14 · K4, K5 · S8 A2 · S9 S3 |
| T4 | **Paragraph styles and order.** Paragraph-level attributes go on the whole `paragraphRange(for:)` including the line break. Name each one: quote indent 20/20, list `headIndent` 24, blank lines min/max 6. The empty last line uses `typingAttributes`. Apply base, then block, then inline from the outermost in, then markers, converting fonts per run. Say whether heading markers take the heading size. | S6 nit 13 · K14 · S8 B1 · S9 S1, S2 |
| T5 | **Narrow the prompts:** show only when the caret is on an empty **last** line and the line before it is empty or there isn't one. Fix CUJ 1 and check 1 to match. | S5 ZO3 · S6 #4 · K7 · S8 A3 |
| T6 | **`MarkdownTextView` setup and safety:**<br>• Scroll and resize setup.<br>• Never touch `layoutManager`, and assert TextKit 2 in DEBUG.<br>• Skip work while `hasMarkedText()`.<br>• Guard re-entrant restyles (`editedMask`, or defer).<br>• `@preconcurrency NSTextStorageDelegate`.<br>• `breakUndoCoalescing()` around Tab and ⌘B.<br>• Explicit off for autocorrect, smart insert/delete, link detection, and data detection.<br>• Make the editor first responder when an entry opens. | K10 · S8 R8 · S9 S4, S5, S6, S9, S12, S14, S15 |
| T7 | **One owner for show markdown:** the state lives in `EntryDetailView`, the menu goes through `focusedSceneValue` (which also disables menu items with no editor), and `EntryEditor` takes a plain `Bool`. Drop the callback, the write-back, and the reset-on-switch. Keep Show Fonts in the menu, or change check 10. | S5 ZO6 · Catalyst aside · S8 A5 · S9 S7, S13 |
| T8 | **⌘B/⌘I:**<br>• First matching row wins.<br>• Unwrap when the selection **or caret** is inside a span of that kind, so bold-italic counts as bold.<br>• A selection that includes the symbols counts as inside.<br>• A selection ending in a trailing `\n` is trimmed.<br>• Add a test in a second paragraph. No other cases. | K9 · S8 R6 · S9 S16 |
| T9 | **Literata and styles:**<br>• Give the exact font name or descriptor, with a fallback.<br>• Check the bold and italic instances resolve.<br>• Use `lineHeightMultiple = 1.2`.<br>• Use the app's generated `NSColor` symbols and `AccentColor`, not `controlAccentColor`.<br>• Say Literata is bundled by v1-core entry 29. | S6 #6 · S9 S10, nits |
| T10 | **Prompt label:**<br>• `textContainerOrigin`, `.selection` with `.rangeNotRequired` after `ensureLayout`.<br>• Handle the extra line fragment.<br>• Give the font and baseline.<br>• `hitTest` → nil.<br>• Set it at the start and on frame changes. | S5 ZO5 · S9 S11 |
| T11 | **v1-core alignment:** list every v1-core entry touched (26, 36, 41, 47), and have entry 13 also amend v1-core's entry 47 README text, Non-Goals, Future Improvements, boundary text, and entry 36. Replace "Nothing else in v1-core changes". | S6 #8 · K12 · S8 A6 · S9 S8 |
| T12 | **One performance target.** User-facing: typing feels immediate on the 36,000-character sample. Internal: every restyle from a single typed character is under 2 ms in a Debug build. Delete "at any entry size", and narrow check 6 to match. | K1 · S8 A7 · S9 S17 |
| T13 | **Contradictions in the wording:**<br>• **Links:** remove "or link" and the "clickable links" non-goal, and merge the Future Improvements bullets.<br>• **Phantom styles:** delete "always hidden" and "default".<br>• **Overview and CUJ 3:** "shows every symbol in place".<br>• **Alternatives:** C's "its own rules", and the E/F/H reasons should name the trade-off.<br>• **Claims:** state the TextKit `processEditing` claims as expected and checked in E2, and give the TextKit 1 fallback a trigger. | K2, K3, K13, K15 · S5 ZO8 · S6 #1, #2 · S8 A6 |

### 🟢 Nit (one batch)

| # | Task | Traces to |
| --- | --- | --- |
| T14 | **References:**<br>• "Open Question 7".<br>• "file" vs. "entry" 41.<br>• `entry.kindValue`.<br>• Define the workflow terms once (decisions "Command bar first").<br>• Link the spike README with its branch.<br>• "self-test" vs. "kit speed test".<br>• Delete the blank-caret Open Question, which is already in Risks. | S6 #8-#12 · S7 nits · S8 A6, B4 |
| T15 | **Test text:**<br>• Match the test signatures to `next(in:kind:)` and `insertion(for:)`.<br>• Define range notation and use the token names.<br>• Add the missing scanner and visibility cases (bullets, indents, headings with nothing after them, `>`, emphasis in a heading, `.unknown`, `.blank`, `.quote`, bold-italic). | S9 nits |
| T16 | **Wording:**<br>• Character classes and paragraph separators.<br>• "kind isn't an NSRange", no `content` field, UTF-16 counts, the Unicode minus.<br>• The property names for line height and substitutions.<br>• One "faded" opacity, and one color spelling.<br>• "Lower contrast" in dark mode.<br>• Check 1's Return wording, check 2 and the sheet, the ⌘Z wording.<br>• `textContainerInset` adds to the bottom too.<br>• The `os_log` subsystem and level.<br>• Can E3 finish with placeholder prompts?<br>• Return in a list doesn't continue the marker (a Non-Goal line). | S7 nits · S9 nits · S8 R9 |
| T17 | **Collapse the duplicated signatures** in the Technical Plan to behaviour only, pointing to entries 1-6. | S5 ZO7 · S8 B2 |

### Considered and not adopted (Stage 8 audit)

*   **R1:** a custom `.rememberMarker` text attribute. It's a second cache;
    T3 removes the problem instead.
*   **R2:** writing to SwiftData on idle, with a flush path. Premature, and
    a new data-loss path.
*   **R3:** evaluating `NSTextContentStorageDelegate` or TextKit 1 null
    glyphs (K11). The spike proved the approach, and a delegate means an
    offset map. At most one line in Alternatives.
*   **R4:** an accessibility offset map. It's accepted in the NFR.
*   **R5:** multi-paragraph ⌘B. The beep is the author's call.
*   **R7:** a custom blank-line caret.
*   **R8:** new risk rows for TextKit quirks. They're setup lines in T6
    instead.
*   **R9:** the 120 Hz, Find, prompt rename, `10.` indent, and duplicate ⌘B
    nits.

## Traceability matrix

| Raw finding | → Task |
| --- | --- |
| S5 ZO1, S6 #3, #7, K6, S8 A1, S9 X1, S17 (CaretRules) | T1 |
| S5 Catalyst 2, K8, S8 A4/B3, S9 X2 | T2 |
| S5 ZO2/ZO4/Catalyst 1, S6 #5/n14, K4, K5, S8 A2, S9 S3 | T3 |
| S6 n13, K14, S8 B1, S9 S1, S2 | T4 |
| S5 ZO3, S6 #4, K7, S8 A3 | T5 |
| K10, S8 R8, S9 S4, S5, S6, S9, S12, S14, S15 | T6 |
| S5 ZO6, Catalyst aside, S8 A5, S9 S7, S13 | T7 |
| K9, S5 Catalyst n5 (rejected), S8 R6, S9 S16 | T8 |
| S6 #6, S9 S10 + color nits | T9 |
| S5 ZO5, S9 S11 | T10 |
| S6 #8, K12, S9 S8 | T11 |
| K1, S8 A7, S9 S17 | T12 |
| K2, K3, K13, K15, S5 ZO8, S6 #1, #2 | T13 |
| S6 #9-#12, S7 nits, S8 B4 | T14 |
| S9 test nits | T15 |
| S7, S9 wording nits, S8 R9 | T16 |
| S5 ZO7, S8 B2 | T17 |
| S5 Catalyst n3 (accessibility), K11, Catalyst 2 (idle write), Catalyst n4 (caret), Catalyst n5 (multi-paragraph ⌘B) | not adopted (R1-R9) |

## Resolution (2026-12-02)

**Status:** applied. `editor.md` was rewritten with all 17 tasks.

*   **Pedro's calls:**
    *   **1A:** prompts only show on an empty last line when the line above
        is empty, or the entry is empty.
    *   **2A:** "show markdown" stays on across entries. It's stored in
        `@AppStorage`, which also keeps it across relaunches (my call).
*   **T1:** `CaretRules`, `hiddenRanges`, and `hidden` are gone. The
    visibility table now uses the current selection, so symbols are faded
    before the caret reaches them.
*   **T2:** `.id(entry.id)` on `EntryEditor`. The text is set once, in
    `makeNSView`. There's a new CUJ 5 and manual check 12 for undo staying
    with its entry.
*   **T3:** no cache. Restyling is triggered after an edit, in
    `didChangeText`, on selection changes, and when composing text ends.
*   **T4-T13:** applied as listed.
*   **T14-T17:** applied, and the Technical Plan describes behaviour while
    entries 1-5 hold the signatures.
*   **Not adopted:** R1-R9, as recorded above. Alternative I adds one line
    on the content-storage delegate.

**Next:** re-run Stage 9 on the rewritten plan.
