# Stage 9: Implementation Readiness Test (editor, single pass)

*   **Target:** [editor.md](../../editor.md), DetailedRange lines 528-935
*   **Context:** brainstorm.md, decisions.md, v1-core.md
*   **Reviewers:**
    *   egm-implementation-readiness: completed
    *   egm-codebase-details: completed
    *   egm-style: completed
*   **Mode:** consolidated, single pass
*   **Date:** 2026-12-02
*   **Verdict:** **Not ready.**
    *   2 Blockers.
    *   32 raw Majors, which merge to 17 (S1-S17).
    *   About 35 Nits.
    *   The kit rules (entries 1-7) are close, and **every expected test value
        was hand-checked by two reviewers and is correct.** The gaps are in
        the view (entries 9-12).

The codebase reviewer confirmed that every v1-core reference (entries 3, 4,
26, 29, 36, 41) and every named API exists with the given signature. The
problems are with how they behave.

## 🔴 Blockers

| # | Finding | Raised by | Lines |
| --- | --- | --- | --- |
| X1 | **The caret skips a visible letter.** `hidden` is only rebuilt in `didProcessEditing` with `caret: nil`, and never on a caret move. In `a **why** b`: right arrow to 2 shows the stars faded, and right arrow again proposes 3, which is inside the stale hidden `2..<4`, so the caret jumps to 5 and skips the `w`. Once `hidden` is accurate, the "+1" branch can never be reached. This repeats Stage 5 ZO1, Stage 6 #3, K6, and Stage 8 A1 (**delete `CaretRules`**). | codebase B1, readiness M3 | 649-659, 786-799 |
| X2 | **Undo leaks between entries.** `updateNSView` reuses one text view, and the window's undo manager keeps the old entry's actions, so ⌘Z after a switch replays them onto the new entry's body (the only copy of the notes). This repeats K8 and Stage 8 A4 (**`.id(entry.id)`**), or remove the undo actions when the string is replaced. Add a manual check: edit A, switch to B, ⌘Z, and B is unchanged. | readiness B1, codebase M1 | 776, 831-834 |

## 🟡 Major (merged)

| # | Finding | Raised by | Lines |
| --- | --- | --- | --- |
| S1 | **Paragraph styles have no workable range.** `NSParagraphStyle` comes from a paragraph's first character.<br>• The quote's indent sits on `blockContent` while the `>` marker gets marker attributes.<br>• No token covers list content, so there's nowhere for the 24 pt indent.<br>• `.blank` is zero characters long, so the real target is its line break, and the empty last line only has `typingAttributes`.<br>• A heading's faded `#` gets the body font.<br>**Fix:** paragraph styles go on the whole `paragraphRange(for:)` including the line break, with explicit attributes. | codebase B2, readiness M1, style N1 (+ Stage 8 B1) | 569-575, 628-634, 763-768 |
| S2 | **The order tokens are applied in isn't stated.** Innermost-first output means italic is applied before bold, and the font conversion then goes wrong. **Fix:** base, then block, then inline from the outermost in, then markers, converting per font run. | readiness M2, codebase B2 | 625, 763-766 |
| S3 | **The cache and drift rules aren't in entry 9.** Merging paragraphs moves stale keys into the merged paragraph. The Risks row and the plan disagree. The cache is never read. This repeats K4, K5, and Stage 8 A2 (**delete the cache**). | readiness M4, codebase M14, style M6/M7 | 784-792, 506 |
| S4 | **Re-entrancy and stale positions in `setSelectedRanges`.** The "paragraph the caret left" may be past the end of the text after a delete, which crashes. It can also be called mid-`processEditing` (undo, `string =`), where a nested `beginEditing` is unsafe. **Fix:** clamp to the current length, guard on an empty `editedMask` or defer, and say that `previous` is read before `super`. | codebase M10, readiness M3 | 793-798 |
| S5 | **Marked text (⌥E accents, input methods) has no rule.** Skip the restyle, the `typingAttributes` reset, and caret changes while `hasMarkedText()`. Add a manual check with an accented name. | codebase M11 (+ K10) | 787-800 |
| S6 | **Swift 6: `NSTextStorageDelegate` on a main-actor class won't compile cleanly.** Use `@preconcurrency` conformance or `nonisolated` plus `MainActor.assumeIsolated`. Also `textStorage?.delegate`. | codebase M2, readiness nit 12 | 780, 787 |
| S7 | **The Format menu isn't disabled by the responder chain.** SwiftUI `Commands` buttons stay enabled. Use `focusedSceneValue` / `@FocusedValue`, or accept enabled items that do nothing. Replacing `.textFormatting` also removes Show Fonts (⌘T), which breaks check 10's font-panel step. | all three (+ Stage 8 A5) | 853-859, 927 |
| S8 | **The README gets overwritten by v1-core step 7.** v1-core entry 47 runs after this plan and writes "comes with the editor work". Entry 13 should also amend v1-core entry 47, its Non-Goals, its Future Improvements, its boundary text, and entry 36. | readiness M8, codebase M4 | 532-533, 861-875 |
| S9 | **Scroll and text view setup is missing:** `isVerticallyResizable`, `widthTracksTextView`, `autoresizingMask`, `maxSize`, and the scroll view's `drawsBackground`. **Forbid** `layoutManager` access (it silently switches to TextKit 1). In DEBUG, assert `textLayoutManager != nil`. | codebase M5, readiness nit 10 (+ K10) | 772-773, 801-802, 824-826 |
| S10 | **How to make the Literata font isn't stated.** It's a variable font, so `NSFont(name:)` needs the right name, and there's no fallback if it's nil. Check that `convert(_:toHaveTrait:)` resolves the bold and italic instances, since it fails without any error. Name `lineHeightMultiple = 1.2`; a fixed 18 pt would clip headings. | codebase M6, readiness nit 11, style N8 | 760-768 |
| S11 | **The prompt label's position:**<br>• Add `textContainerOrigin`.<br>• Use `.selection` with `.rangeNotRequired`, after `ensureLayout`.<br>• The empty last line after `\n` is TextKit 2's extra line fragment, which can return no rect. That's the main case.<br>• Give the font and baseline.<br>• `hitTest` returns nil so the label doesn't swallow clicks.<br>• Repositioning on a frame change isn't in `setFrameSize`. | codebase M7, readiness nit 7 | 803-808 |
| S12 | **Nothing gives the editor focus** when an entry opens, but CUJ 1 and check 1 assume typing starts right away. Call `makeFirstResponder` when an entry loads. Also set the label's position at the start, not only on a selection change. | readiness M6, codebase M8 | 822-836 |
| S13 | **Pushing the toggle on every key.** `updateNSView` runs on every key and pushes `showsAllMarkdown` and `kind`. Without an equality guard that's a full restyle on every key, and `didSet` must not write back during a view update. This repeats Stage 8 A5 (one owner, a plain `Bool`). | codebase M9, readiness nit 10 | 783, 835 |
| S14 | **Undo coalescing.** Tab and ⌘B can merge into the typing before them, so they don't fit "one undo step per press". Call `breakUndoCoalescing()` before and after. | codebase M12 | 809-816, 912-914 |
| S15 | **Unset substitutions:** autocorrect, smart insert/delete, link detection, and data detection can all change characters. Set each one explicitly. This repeats K10, style M5, and Stage 8 R8. | codebase M13 | 776-779 |
| S16 | **⌘B/⌘I cases:**<br>• bold-italic content (wraps again)<br>• a selection including the symbols<br>• the caret inside a span (inserts `****`, but decisions say it should unwrap)<br>• a triple-click that ends in `\n`<br>• no case in a second paragraph, so the whole-text offset conversion isn't tested<br>• what `.boldItalic` input does<br>This repeats Stage 8 R6 (first matching row wins, and unwrap when the selection **or caret** is inside a span). | readiness M7, codebase M15/nit, style M8 | 675-687, 741-750 |
| S17 | **Check 6 can't pass as written.** Pasting 36,000 characters is a multi-paragraph full restyle (~27 ms), and "typing feels immediate" can't be measured. Narrow it to "every restyle from a single typed character", and say the timing is from a Debug build. Also fix "length 2" in the `CaretRules` test and the `-> Int` vs. `-> NSRange` signature (moot if `CaretRules` is deleted). | style M1/M4/M5, readiness nit 6 | 649, 732, 907-911 |

## 🟢 Nits (grouped)

*   **Tests:**
    *   Signatures in the test text (`next("", .session)` vs.
        `next(in:kind:)`).
    *   Missing cases:
        *   `*` and `+` bullets
        *   an indented list item
        *   `#` / `###` with nothing after
        *   `>` with no space
        *   emphasis inside a heading
        *   `.unknown` → `[]`
        *   `.blank` / `.quote` tokens
        *   bold-italic producing both tokens
        *   an explicit "all three prompts present" input
    *   Range notation (`...` isn't defined, and a bare range should mean
        `full`).
    *   The token names (`.hiddenMarker`) should be used in assertions.
*   **Character definitions:**
    *   Say what counts as whitespace and as a letter or digit.
    *   Does "previous character" look back into the block marker?
    *   What happens at the start of the text for `_`?
    *   Which paragraph separators count (`\r\n`, U+2028/2029)?
*   **Wording:**
    *   `kind` isn't an `NSRange`.
    *   There's no `content` field.
    *   `sym.count` vs. UTF-16 counts.
    *   A Unicode minus in code.
    *   Name the `isAutomatic…Enabled` properties.
    *   50% vs. 60% opacity for "faded".
    *   Three spellings of the color names.
    *   "lighter than body text" is wrong in dark mode (say lower contrast).
    *   "behaviour".
    *   README wording.
    *   Return-twice vs. the one-Return rule in check 1.
    *   Check 2 leaves out the "where did you stop" sheet.
    *   "⌘Z undoes each step once".
*   **Small gaps:**
    *   `onShowsAllMarkdownChange` isn't in State.
    *   Changing `kind` should refresh the label.
    *   680 pt vs. `lineFragmentPadding`.
    *   `textContainerInset` also adds 48 pt at the bottom.
    *   The `os_log` subsystem and level.
    *   `.onChange(of: id)` for the reset.
    *   Can E3 finish with placeholder prompts?
    *   Use the generated `NSColor.rememberText` and the app's
        `AccentColor`, not `controlAccentColor`.

## Round status

*   Not clean: 2 Blockers and 17 merged Majors. Single pass, nothing
    resolved.
*   Failed reviewers: none.
