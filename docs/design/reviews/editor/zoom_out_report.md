# Stage 5: Initial Zoom Out Review (editor)

*   **Target:** [editor.md](../../editor.md) (full file, 935 lines)
*   **Context:** [brainstorm.md](../../brainstorm.md), [decisions.md](../../decisions.md),
    [v1-core.md](../../v1-core.md)
*   **Reviewers:** egm-zoom-out (zoom-out standard), egm-inventive-catalyst
    (REVIEW mode)
*   **Mode:** consolidated (no checkpoint)
*   **Date:** 2026-12-02

## Where they overlap

*   **The per-paragraph cache should go.** Both reviewers flagged it (Zoom
    Out 2, Catalyst 1).
    *   It's offset-keyed and shifted by hand on every key, which works
        against "cost depends on the paragraph, not the entry."
    *   Its "full restyle on doubt" fallback fires on routine keys (Return,
        Backspace at a line start, Tab-prompt), so those keys pay the full
        27 ms.
    *   The fixes differ:
        *   Zoom Out: no cache at all; rescan the affected paragraphs on
            demand.
        *   Catalyst: store marker state as a custom text attribute, so
            `NSTextStorage` keeps it in place.
*   **The Risks row contradicts entry 10** (Zoom Out 4, Catalyst 1): "full
    restyle on `updateNSView`" vs. "only when `tv.string != text`".
*   **`showsAllMarkdown` has two owners** (Zoom Out 6, Catalyst aside). Use
    `focusedSceneValue` and a plain `Bool`.

---

## Zoom Out

**Reuse search:** there's no Swift source in the repo yet. **Verdict:** no
blockers, 4 Majors (three of them remove complexity), 4 Nits.

### 1. Major: `CaretRules` is a spike leftover, and as written it skips a character

*   **Scope:** lines 279-292, 643-659, 725-732, 786-797.
*   **Why it's mostly unneeded:** with "show at cursor", a caret inside a span
    already makes its symbols faded and full size. The rule only mattered for
    always-hidden symbols, which was rejected (Alternative D).
*   **Why it's harmful:** `hidden` is rebuilt in `didProcessEditing` with
    `caret: nil`, so it lists the span being edited as hidden.
    *   Arrowing right from 0 in `**why**`: proposed 1, inside hidden
        `0..<2`, with the previous caret at the edge → moves to 3, skipping
        the `w`.
    *   Test line 727 (`3, prev 2 → 5`) bakes this in.
    *   It breaks CUJ 4.
*   **Fix:** drop `CaretRules`, `hiddenRanges`, and `hidden`. Check in the
    build whether clicks on 0.1 pt symbols are a real problem.

### 2. Major: The per-paragraph format cache is an unneeded optimization and the top risk

*   **Scope:** lines 330-331, 784-792, Risks row 1.
*   Scanning a paragraph is under 1 ms. Shifting the cache keys is work that
    grows with the paragraphs after the edit, which works against line 333.
*   **Fix:** rescan on demand with no cached state. That deletes Risks row 1.

### 3. Major: Prompts show on every blank line of every entry, which is wider than decided

*   **Scope:** Goal 5, Prompts (349-358), `insertTab` (809-811).
*   Blank paragraphs are normal separators, so moving through an old entry in
    CUJ 2 would keep flashing "Who showed up? ⇥ to keep", and Tab behaves
    differently on those lines.
*   **Fix:** only show a prompt on a blank **last** paragraph. Manual check 2
    already assumes that.

### 4. Major: The Risks row says "full restyle on `updateNSView`", which contradicts entry 10 and would break Goal 8

*   **Scope:** line 506 vs. 831-834.
*   `updateNSView` runs on every binding write, so read literally that's a
    full restyle on every key.
*   **Fix:** "when the text comes from outside", or delete the row together
    with finding 2.

### 5. Nit: The prompt as a floating `NSTextField` has to be kept in sync

*   It has to be repositioned on every selection, frame, and scroll change.
*   **Fix:** draw it in `drawBackground(in:)` at the last line fragment.

### 6. Nit: Show Markdown takes a round trip through AppKit

*   There are two sources of truth, kept in step by a callback.
*   **Fix:** keep the state only in SwiftUI, and expose it to the menu with
    `@FocusedBinding` / `focusedSceneValue`. `EntryEditor` then takes a plain
    `Bool`.

### 7. Nit: The rules are written twice, and the copies already drift

*   `CaretRules.adjust -> Int` (281) vs. `-> NSRange` (650).
*   `blockContent` is missing at 246.
*   `.blank` is missing at 260.
*   **Fix:** keep the Technical Plan at the level of behaviour, and put
    signatures only in the entries.

### 8. Nit: Stale references

*   Line 220 mentions the "always hidden" style, which was rejected.
*   Line 310 cites "Open Question 7", but there are only two.

### No finding

*   Goal 9 (the kit split) isn't YAGNI: it costs nothing beyond what unit
    tests already need.
*   The own markdown rules and no dependencies match decisions.
*   Non-Goals are tight.

---

## Inventive Catalyst (REVIEW mode)

The core design holds up. 2 Majors, 3 Nits.

### 1. Major: A side cache of offsets that drifts, with a fallback that brings back the 27 ms path

*   **Scope:** 328-331, 784-792, Risks row 1.
*   The "full restyle when an edit spans more than one paragraph" fallback
    fires on Return, Backspace at a line start, and the Tab-prompt insert.
*   The Risks row contradicts entry 10.
*   **Resolution (single source of truth):**
    *   Write marker state into the text storage as a custom attribute
        (`.rememberMarker`), which `NSTextStorage` shifts on every edit.
    *   Read it within the proposed caret's paragraph only.
    *   Rescan the old and new paragraphs on a caret move.
    *   Always restyle the paragraph range around `editedRange`, whatever its
        size.
*   **Liabilities:**
    *   Caret moves cost a little more.
    *   The custom attribute has to stay off the pasteboard (`isRichText =
        false` covers that).
    *   Edge-of-document tests are needed.

### 2. Major: Writing the whole body to SwiftData on every key isn't measured against Goal 8

*   **Scope:** boundary (190-204), entry 10, Goal 8, check 6.
*   Each key copies the text out and writes it to the model.
    *   That wakes `@Query` views.
    *   `updateNSView` then compares two full strings.
    *   Only the restyle is timed.
*   Using string inequality to mean "a different entry was loaded" can't tell
    an entry switch from a stale value.
*   **Resolution:**
    *   `.id(entry.id)` on `EntryEditor`, so switching entries rebuilds the
        view and `updateNSView` never replaces text mid-typing.
    *   Time the whole key-to-frame path in check 6 (`os_signpost`).
    *   Only if that's over budget, write on idle (~300 ms), with a flush
        that the exit guard and quit call first.
*   **Liabilities:**
    *   Rebuilding per entry means undo history is per entry, which is fine.
    *   Idle writes add a flush path.

### 3. Nit: VoiceOver reading "star star" is fixable, not inevitable

*   Override the accessibility value to remove hidden ranges, with an offset
    map.
*   Keep it as a Future Improvement, but listed as fixable.
*   **Liability:** a wrong map is worse than stars.

### 4. Nit: The short caret on blank lines isn't forced

*   Set the insertion indicator's frame yourself on blank paragraphs.
*   Or keep blank lines full height and use zero or negative spacing on the
    paragraph above.
*   Try one before accepting.
*   **Liability:** insertion-indicator behaviour changed in macOS 14.

### 5. Nit: The ⌘B beep across lines is a scope call, not a format limit

*   Split at line breaks, wrap each paragraph's selected part after its block
    marker, and make it one undo group (`[TextEdit]`).
*   Or state that it's a scope call.

**Aside:** `showsAllMarkdown` has two places that write it, and ⌘⇧M is
disabled when the text view isn't first responder while the toolbar button
still works. Use one owner via `focusedSceneValue`.
