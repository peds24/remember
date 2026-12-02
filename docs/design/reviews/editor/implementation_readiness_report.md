# Stage 9: Implementation Readiness Test (editor, round 2 re-audit)

*   **Target:** [editor.md](../../editor.md), DetailedRange lines 553-1107
*   **Context:**
    *   decisions.md, brainstorm.md, v1-core.md
    *   [the round 1 report](./implementation_readiness_report.round1.md)
    *   [the consolidated report](./consolidated_review_report.md)
*   **Reviewers:**
    *   egm-implementation-readiness: completed
    *   egm-codebase-details: completed
    *   egm-style: completed
*   **Date:** 2026-12-02
*   **Verdict:** **Close, not ready.**
    *   1 Blocker (X2 was fixed badly).
    *   17 raw Majors, which merge to 11 (V1-V11).
    *   About 30 Nits.
    *   Every expected test value in entry 6 was hand-checked by two
        reviewers again, and all are correct.
    *   Every v1-core reference and every API name the plan uses exists with
        the signature given.
*   This was Stage 9's one re-audit.

## Round 1 status

| Round 1 | Status |
| --- | --- |
| X1 caret skips a letter | **Fixed.** A trace of `a **why** b` moves one visible character per press. |
| X2 undo leaks between entries | **Fixed badly**, see V1. |
| S1, S2, S3, S5, S6, S8, S9, S10, S12, S13, S14, S15, S16, S17 | Fixed. A few small gaps are listed as Nits. |
| S4 re-entrancy | Partly fixed, see V2 and V3. |
| S7 Format menu / Show Fonts | Fixed badly, see V6 and V7. |
| S11 prompt label | Mostly fixed, see V4. |

## 🔴 Blocker

| # | Finding | Raised by | Lines |
| --- | --- | --- | --- |
| V1 | **A new view per entry doesn't give a new undo history.**<br>• An `NSTextView` gets its `undoManager` from the window unless its delegate's `undoManager(for:)` supplies one.<br>• With `.id`, B's view registers on the same window manager, which still holds A's actions pointing at A's text storage.<br>• So ⌘Z in B can edit A's detached storage and write into A's `entry.body`, the only copy, without the user seeing it.<br>• Check 12 only looks at B, so it passes anyway.<br>• The consolidated task T2 had the fallback, and the rewrite dropped it.<br>**Fix:** the coordinator implements `undoManager(for:)` and returns its own `UndoManager()`. A fresh coordinator per entry, through `.id`, gives each entry its own history. Extend check 12: reopen A after ⌘Z in B and A is unchanged, and Edit → Undo in B is disabled until B is edited. | codebase B1, readiness N3 | 970-971, 984, 1098-1099 |

## 🟡 Major (merged)

| # | Finding | Raised by | Lines |
| --- | --- | --- | --- |
| V2 | **A nested edit inside `didProcessEditing`.** `restyle` always wraps itself in `beginEditing`/`endEditing`. Called from `didProcessEditing`, the inner `endEditing` runs `processEditing` again while `editedMask` still shows `.editedCharacters`, so it recurses, probably until the stack overflows. **Fix:** on that path, set attributes directly with no begin/end. Only the selection path and the full restyle wrap. | both | 888-902 |
| V3 | **The deferred selection restyle loses the old selection.** Step 4 overwrites `lastSelection` before the async closure runs, so the paragraph the caret left keeps faded symbols. That path fires on normal typing. **Fix:** capture `old = lastSelection` before `super`, pass it into the closure, and use `[weak self]`. | both | 911-914 |
| V4 | **`updatePrompt` forces whole-document layout during an edit or a layout pass.** `ensureLayout(for: documentRange)` runs from `setSelectedRanges` mid-edit and from `setFrameSize`, which TextKit 2 calls during viewport layout. That's layout started from inside layout, and it defeats viewport layout on 36,000 characters. **Fix:** use the same deferral (coalesced async). Lay out only from the end: `enumerateTextLayoutFragments(from: end, options: [.reverse, .ensuresLayout])` and the last `NSTextLineFragment`'s bounds. That also covers the extra line fragment sitting inside the last layout fragment. In `toShow`, check the cheap conditions before scanning for `next`. | codebase M3, N5; readiness nit 12 | 916-943 |
| V5 | **How a caret or selection is clipped into a paragraph isn't defined, and the obvious version is wrong at the edges.**<br>• A caret at the start of the next line equals the previous paragraph's end, which fades `##` on the wrong line and fails check 4.<br>• A caret at the end of text with no final break gets nil, which hides the symbols of the span it's in.<br>• A triple-click ending at the next paragraph's start makes a zero-length "caret" there.<br>**Fix:**<br>• A caret `c` belongs to `p` when `p.start ≤ c ≤ p.start + contentLength`, excluding the break.<br>• A non-empty selection belongs to `p` only when it intersects `p`'s content or covers its break. An empty intersection is nil.<br>• The empty last line belongs to no paragraph.<br>• Add a case for a caret at the end of the text. | both, style N2 | 662-663, 681, 890-893 |
| V6 | **Menus.** SwiftUI apps don't get a Format menu unless one is created, so `CommandGroup(replacing: .textFormatting)` alone may produce nothing, leaving ⌘B, ⌘I, and ⌘⇧M dead. ⌘F needs a Find menu item that sends `performTextFinderAction:`, which comes from `TextEditingCommands()`. **Fix:** use `CommandMenu("Format")`, add `TextEditingCommands()`, and confirm in check 11 that `focusedSceneValue` survives an AppKit first responder. | codebase M5 | 999-1010, 1107 |
| V7 | **Checks that can't pass as written.**<br>• Check 10 reads "the Debug log of the caret's font name", but nothing logs a font name.<br>• Check 7's "⌘B and ⌘Z" is part of E2's gate, but ⌘B only exists in E3.<br>• `.info` logs don't show in Console.app by default.<br>**Fix:** add a Debug log of the caret's font to entry 8. Move the ⌘B bullet to check 8 or to E3. Use `.notice`. | all three | 585, 955-957, 1078, 1091 |
| V8 | **Not every automatic text change is off.** On macOS 14+, inline predictions (`inlinePredictionType`) can insert text, are accepted with **Tab** (which clashes with Tab-to-keep), and show as marked text. On macOS 15, math results (`mathExpressionCompletionType`) do too. **Fix:** set both to `.no`. Writing Tools (`writingToolsBehavior`) only acts when the user asks, which is **a decision** (E2). | codebase M7 | 858-866 |
| V9 | **The speed test's sample has no place in the file list.** "The spike's short sample" only exists on `spike/editor`. **Fix:** inline it as a string literal in `ParagraphScannerTests.swift`, or add `Fixtures/editor-short-sample.txt`. | readiness N6, style N9 | 816-818 |
| V10 | **Subjective pass conditions in checks 3, 6, and 13:** "feels immediate", "scrolling doesn't jump", and "flicker". **Fix:** drop "feels immediate" (the 2 ms bound covers it). Say "the line under the caret doesn't move after a keystroke". Define flicker as "no symbol switching between hidden and faded while the caret stays in the span". | style M1 | 1066, 1073-1074, 1102 |
| V11 | **The README line claims "Markdown formats as you type"**, but only five kinds of markdown format. **Fix:** "Headings, bold, italic, quotes, and lists format as you type…" | style M4 | 1026-1028, 1034 |

## Decisions needed

| # | Question | Raised by |
| --- | --- | --- |
| E1 | **Writing Tools** (macOS 15.1+ rewrite/proofread on a selection). Allow it as normal, or turn it off so nothing outside the app rewrites entry text? | codebase M7 |
| E2 | **Where an opened entry starts.** The caret goes to the end, but should the view scroll to the end (good for adding to it) or stay at the top (good for catching up)? | readiness nit 14, codebase N6 |

## 🟢 Nits (grouped)

*   **Types and Swift:**
    *   Defaults for stored properties, so `init(usingTextLayoutManager:)` is
        inherited (`kind = .unknown("")`).
    *   `EntryKind: Equatable` (v1-core entry 4 doesn't state it).
    *   `StyledRun` should be a struct, and the kit types `Equatable`, so
        tests can compare them.
    *   The `@Entry` types `Binding<Bool>?` and `Bool?`.
    *   `EditorStyleSheet` should be a `@MainActor enum`, and say how heading
        fonts are made.
    *   `@Bindable var entry` for `$entry.body`.
    *   Check the `shouldChangeText` return value.
*   **Behaviour:**
    *   ⌘B with the caret at a span's edge: inclusive, like visibility.
    *   `toShow` for `"\n"` and `\r\n` endings: state what's intended.
    *   The `didChangeText` restyle also covers a composition committed
        without `unmarkText`.
    *   The `New York` fallback returns nil. Use a serif system-font
        descriptor.
    *   `minSize.height` should be the content height, so a click below a
        short entry focuses it.
    *   `documentView` and the starting frame.
    *   `makeFirstResponder` may need to be async after a sidebar click.
    *   `setAttributes` vs. `addAttributes` for base.
    *   Use `textStorage.string as NSString`.
*   **Tests and checks:**
    *   The `toShow` tests should say `.session`.
    *   The "crossing a break" test should say bold or italic.
    *   Check 9 can't fail, so move it to "record in DEVLOG".
    *   "No ⌘Z ever" should name a testable condition.
    *   The `a...b` notation is now unused.
    *   Give the paragraph-break characters in the Characters notes.
*   **Wording:**
    *   "Openers dropped" should say "can no longer open".
    *   The undo claim in `processEditing` should point to check 7.
    *   Give a baseline formula for the prompt label.
    *   "Placeholder prompts are fine".
    *   E3's done-when should list decisions.md.
    *   "the Prompts lists".
*   **v1-core:** entry 12 should also amend v1-core manual check 13 (the
    font panel).
*   **Look:** the list `headIndent` of 24 doesn't line up with the text
    after `- `. Confirm that's intended.

## Round status

*   Not clean: 1 Blocker, 11 merged Majors, and 2 decisions.
*   Stage 9's one re-audit is used up.
*   Failed reviewers: none.

## Resolution (2026-12-02)

**Status:** applied. The review is concluded, and Stage 9's re-audit is used
up.

*   **Pedro's calls:**
    *   **E1A:** Writing Tools stay available. Inline predictions and math
        results are off.
    *   **E2A:** an opened entry scrolls to the end.
*   **V1 (Blocker):** the coordinator returns its own `UndoManager` from
    `undoManager(for:)`, and with `.id` each entry gets a fresh one. Check 12
    now also reopens A, and checks that Undo is disabled in B before any
    edit.
*   **V2-V11:** applied.
    *   **Restyling:** `wrapInEditing: false` on the `didProcessEditing`
        path, the old selection is captured before the async restyle, and
        the prompt update is coalesced, laying out from the end only.
    *   **Selections:** the rule for which paragraph a caret or selection
        belongs to is written down, with a check for a caret at the end of
        the text.
    *   **Menus:** `CommandMenu("Format")` plus `TextEditingCommands()`.
    *   **Logging:** a Debug log of the caret's font at `.notice`.
    *   **Checks:** the ⌘B undo check moved to check 8, and the checks now
        have observable pass conditions.
    *   **Samples and README:** an inline speed-test sample, and a README
        line about the five kinds of markdown.
*   **Nits:** applied, except the 24 pt list indent, which is kept and noted
    as intended.

The tests and manual checks in the build steps are now the safety net for
anything this round didn't catch.
