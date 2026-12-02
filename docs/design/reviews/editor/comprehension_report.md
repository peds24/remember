# Stage 6: Comprehension Test (editor)

*   **Target:** [editor.md](../../editor.md)
*   **FeatureRange:** lines 1-527 · **DetailedRange:** lines 528-935
*   **Reviewer:** egm-comprehension (no standard, no background files)
*   **Mode:** consolidated (no checkpoint)
*   **Date:** 2026-12-02

## What this proposes (FeatureRange, lines 1-527)

The doc replaces the plain `TextEditor` placeholder in the v1 core (a Mac-first
SwiftUI reading-journal app) with a markdown editor that formats as you type.
It's a TextKit 2 `NSTextView` subclass wrapped for SwiftUI. The stored text is
always exactly the markdown that was typed. Only attributes change: markdown
symbols are hidden, and show faded when the caret is inside the span (or the
heading or quote line) they belong to. With the "show markdown" toggle on
(⌘⇧M or a toolbar button), they all show faded.

Five kinds of markdown are formatted: headings 1-3, bold, italic, quotes, and
bulleted and numbered lists. List markers stay visible and tinted. The text is
Literata 15 pt, and blank lines are drawn 6 pt tall. On a blank line in a
session or review entry, the editor shows the next unused prompt as a faded
label, and Tab inserts it as a `###` heading. ⌘B and ⌘I insert or remove `**`
and `*`.

The rules (scanner, visibility, caret rules, prompts, emphasis toggle) live in
the AppKit-free RememberKit package, so iOS can reuse them. Restyling is done
per paragraph to stay under 2 ms per key. The v1-core boundary changes from
`prompt: String?` to `kind: EntryKind` plus a `showsAllMarkdown` binding.

## How the existing system works, and how the plan builds it (DetailedRange, lines 528-935)

The existing system is the v1 core: a RememberKit package (with `EntryKind`)
and an app target with `EntryDetailView`, `RememberApp`, color sets, and a
placeholder `EntryEditor` (v1-core entry 41). Entries are opened from a command
bar.

The plan runs after v1-core step 6, in three steps:
*   **E1** adds the kit value types, `ParagraphScanner` (regex blocks plus a
    simplified CommonMark delimiter algorithm), `MarkerVisibility`,
    `CaretRules`, `EntryPrompts`, and `EmphasisToggle`, each with
    input → output tests and a speed test.
*   **E2** adds `EditorStyleSheet` and `MarkdownTextView`.
    *   The text view restyles edited paragraphs in `didProcessEditing`, and
        the old and new caret paragraphs in `setSelectedRanges`.
    *   It places the prompt label and handles Tab, ⌘B, ⌘I, and show
        markdown.
    *   `EntryEditor` is rewritten as an `NSViewRepresentable`, and
        `EntryDetailView` gets a toolbar button.
*   **E3** adds a Format menu and updates the docs.

Verification is a build with no warnings, unit tests, an iOS build of the kit,
and 11 manual checks.

## Findings

No Blockers. Findings 1-5 are where a new implementer would have to guess.

### 1. Major: Links contradict each other

*   **Lines:** Goal 2 (58), Goal 3 (61-64), Non-Goals (91-92), Future
    Improvements (522, 524).
*   Goal 3 says links are plain text.
*   Goal 2 mentions a "link they belong to".
*   Non-Goals says "A link is formatted, but clicking it doesn't open a
    browser".
*   The scanner has no link rule.

### 2. Major: Phantom "styles"

*   **Lines:** 220 ("even in 'always hidden' style"), 290 ("the default 'show
    at cursor' style").
*   Both imply a user-selectable setting. Alternative D rejected that, and
    the plan builds no setting.
*   Line 290 uses the "default" to explain why `CaretRules` rarely fires.

### 3. Major: Whether `hidden` is refreshed when the caret moves

*   **Lines:** 786-800 vs. 284-292.
*   `hidden` is only updated in `didProcessEditing`, using `caret: nil`, so
    every marker in the edited paragraph counts as hidden.
*   `CaretRules` runs before the restyle in `setSelectedRanges`.
*   Example: moving right from 5 → 6 in `"**why** x"` would jump past the
    closing `**`, which are visibly faded at that point. That breaks CUJ 4.
*   It's also unsaid whether the edited paragraph briefly hides its markers
    while you type.

### 4. Major: The prompt right after Tab

*   **Lines:** 349-358, CUJ 1 (110-119), check 1 (889-895).
*   Tab inserts `### <prompt>\n`, which leaves the caret on an empty
    paragraph. So "Who showed up?" would appear right away, and a second Tab
    would accept it.
*   The CUJ and check describe pressing Return twice first. Is the immediate
    second prompt intended?

### 5. Major: The Risks row doesn't match the plan

*   **Lines:** 506 vs. 787-792 and 831-834.
*   The row says "full restyle when an edit spans more than one paragraph,
    and on `updateNSView`".
*   Entry 9 restyles per paragraph, and entry 10 only does a full restyle
    when `tv.string != text`.

### 6. Major: Literata is an unstated prerequisite

*   **Lines:** Goal 4, Styles (298-307), entry 8, check 10.
*   It doesn't say whether Literata is bundled, or which v1-core entry
    provides it.

### 7. Major: `CaretRules` signature and the "length" test

*   **Lines:** 281 vs. 649-650, and 732.
*   One signature returns `Int` and the other `NSRange`.
*   Test 732, "proposed `3` with length 2", uses "length" to mean selection
    length, under a header that fixes the text length at 10.

### 8. Major: Workflow terms in the CUJs are undefined here

*   **Lines:** 112, 124, 532, 890, 896.
*   `write hail`, `remember hail`, "the command bar", and session vs.
    finish/review entries aren't defined in this doc. One sentence each would
    do.

### Nits

| # | Finding |
| --- | --- |
| 9 | "Open Question 7" (310), but there are only two bullets. |
| 10 | "the self-test" (334) is undefined. It's two different measurements (a 1 ms scan and a 2 ms restyle). |
| 11 | `entry.kind` (171) vs. `entry.kindValue` (842). `.unknown` (666) isn't explained. |
| 12 | "file 41" (203) vs. "entry 41" (822). |
| 13 | The `.blank` token range: a zero-length range can't hold attributes. Which characters carry the 6 pt style? |
| 14 | The cache is "keyed by range" (330) vs. "by paragraph start" (784), and it's never read. |
| 15 | "The responder chain disables them" (859) is claimed with no mechanism. |
| 16 | `onShowsAllMarkdownChange` (818) isn't in the State block. |
| 17 | "stats of a book instead of a word count" (46-47) isn't explained. Does the editor show stats? |
| 18 | "20 pt indent on both lines" (303): quotes can have more than two lines. |
| 19 | CUJ 2 says "no markdown symbols showing", but list markers are always visible. |
