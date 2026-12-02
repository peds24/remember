# Remember Editor

*   **Author:** pedrosh
*   **Status:** Revised after review, including two Stage 9 rounds (see
    [reviews/editor/](./reviews/editor/consolidated_review_report.md))
*   **Date:** 2026-12-02

--------------------------------------------------------------------------------

## Overview

This is the design for the writing editor in Remember: the view where I
type an entry after a reading session. It replaces the plain `TextEditor`
placeholder that the v1 core uses (see [v1-core.md, Editor
boundary](./v1-core.md#editor-boundary)).

The editor shows markdown already formatted as I type. The symbols (`**`,
`#`, `>`) stay hidden, and show up faded only while my cursor is inside the
thing they format. It's set in Literata. When I'm at the end of an entry on
an empty line, a faded prompt suggests what to write, and Tab keeps it as a
heading. A "show markdown" button makes every symbol show, faded, in place.

The approach was tried first in a throwaway spike: a native `NSTextView`
using TextKit 2, inside SwiftUI. The spike is on branch `spike/editor`, in
`Spikes/EditorSpike/README.md`. The text in the view is always the plain
markdown that gets saved. Only how it looks changes. The spike worked
([decisions, 2026-12-02](./decisions.md#editor-test-it-works-show-symbols-at-the-cursor)),
and this doc specifies the real editor based on it.

**Terms from the v1 core**
([v1-core.md](./v1-core.md), [decisions: Command bar first](./decisions.md#command-bar-first)):
*   `write <book>` and `remember <book>` are commands typed in the command
    bar. `hail` in the examples is short for *Project Hail Mary*.
*   A **session entry** is the note written after a reading session, and it's
    made by `write`.
*   A **review entry** is the one `finish` makes when a book is done.

## The Problem

The whole point of Remember is writing a few notes right after reading, fast
enough that I actually do it. The writing space decides whether that happens.

*   **Plain text with visible markdown** (what the v1 core ships with) works,
    but it looks like code. `**Rocky**` reads worse than **Rocky** when I come
    back a week later to catch up, and catching up is the main use.
*   **A rich-text editor** (bold buttons, hidden formatting) would make the
    notes harder to get out later. Entries are stored as markdown, and export
    is planned.
*   **Bear and Ulysses** show markdown formatted while keeping it markdown.
    That's the feel I want.

The other half of the problem is a blank page. After a session I don't always
know what to write. Faded prompts ("What happened?") give me a starting point
without making me fill in a form.

## Goals

1.  **Formatted as I type, stored as markdown.** The saved entry is always
    plain markdown text. Styling never changes characters.
2.  **Symbols out of the way.** Markdown symbols are hidden, except while my
    cursor (or selection) is in the bold word, italic word, heading, or quote
    they belong to. Then they show faded.
3.  **Five kinds of markdown.** Headings, bold, italic, quotes, and lists
    (bulleted and numbered). Anything else, like links, code, and
    strikethrough, shows as plain text with its symbols
    ([decisions](./decisions.md#the-editor-only-formats-five-things)).
4.  **Literata, tight.** 15 pt Literata body text, 1.2 line height, smaller
    headings, and blank lines between paragraphs drawn short
    ([decisions](./decisions.md#tighter-text)).
5.  **Prompts at the end of an entry.** When the caret is on the empty last
    line and the line above it is empty (or the entry is empty), the next
    unused prompt shows faded there. Tab keeps it as a heading. Session and
    review entries have different prompts
    ([decisions](./decisions.md#prompts-only-show-at-the-end)).
6.  **See the markdown.** A "show markdown" button makes every symbol show,
    faded, in place. The text stays formatted and editable, the caret stays
    put, and the setting stays on across entries
    ([decisions](./decisions.md#show-markdown-shows-every-symbol-in-place),
    [decisions](./decisions.md#show-markdown-stays-on)).
7.  **Feels like a Mac text view.** Arrow keys, word jumps, selection,
    double-click, undo and redo, spell check, accented-character input, copy
    and paste, and Find all work as they do in any Mac app.
8.  **No lag.** Typing in a 36,000-character entry (about 6,000 words, the
    spike's long sample) feels immediate. Every restyle caused by one typed
    character takes under 2 ms in a Debug build (it's logged). The spike's
    whole-entry restyle took 27 ms at that size.
9.  **Ready for iOS.** The formatting rules live in RememberKit with no
    AppKit. Only the text view itself is per platform.
10. **Drops into the v1 core.** It changes v1-core entries 26, 36, 41, and 47
    (listed under The boundary). The data and every other screen stay the
    same.

## Non-Goals

*   **A rich-text toolbar.** No bold or italic buttons. Markdown is typed,
    and ⌘B / ⌘I add or remove the symbols
    ([decisions](./decisions.md#b-and-i-work)).
*   **Links, code, strikethrough, images, tables, footnotes, or embeds.**
    They show as plain text.
*   **Checklists** (`- [ ]`). This isn't a to-do app.
*   **Continuing lists.** Return after a list item doesn't add the next `-`
    or `2.`, since the editor never types characters on its own.
*   **Custom themes or fonts.** One light and one dark theme from the core,
    and Literata.
*   **VoiceOver hiding the symbols.** VoiceOver reads hidden symbols aloud
    ("star star why star star"). That's accepted for v1.
*   **Syncing or merging edits.** Entries are local (v1 core).
*   **The iOS editor.** It's only kept possible (Goal 9).

## Open Questions

*   **Prompt text.** The real wording for session and review entries is
    still open in decisions.md. The plan uses placeholders, and step E3 can
    finish with them.

## Critical User Journeys (CUJs)

### CUJ 1: Write after a session

*   **Given**: I ran `write hail`, and a new, empty session entry is open with
    the caret in it.
*   **When**: I see "What happened?    ⇥ to keep" faded, press Tab, type a
    paragraph that names **Rocky** in bold, then press Return twice.
*   **Then**:
    *   After Tab, "What happened?" is a bold heading. The caret is on the
        next line, and no prompt shows there, because the line above is the
        heading.
    *   The name shows bold, with no `**` visible unless my caret is in it.
    *   After the two Returns, "Who showed up?    ⇥ to keep" shows faded.
    *   The saved entry is `### What happened?\n…**Rocky**…\n\n`.

### CUJ 2: Catch up later

*   **Given**: An entry with headings, a list of characters, and a quote.
*   **When**: I open it with `remember hail` and click around in it.
*   **Then**:
    *   It reads like a formatted page. List dashes are tinted, and no other
        symbols show until the caret is in a formatted part.
    *   No prompts appear between paragraphs.

### CUJ 3: Check what's really there

*   **Given**: A formatted entry.
*   **When**: I press the show-markdown button (or ⌘⇧M).
*   **Then**:
    *   Every symbol shows, faded, in place. The text stays formatted and
        editable, and the caret doesn't move.
    *   Opening another entry keeps it on. Pressing it again hides the
        symbols.

### CUJ 4: Fix a typo in a bold word

*   **Given**: A bold word in the middle of a line.
*   **When**: I move into it with the arrow keys, fix a letter, and type after
    it.
*   **Then**:
    *   The `**` show faded while the caret is in the word, and hide when it
        leaves.
    *   Every arrow press moves exactly one visible character.
    *   Text typed after the closing `**` comes out plain.

### CUJ 5: Undo stays with its entry

*   **Given**: I edited entry A, then opened entry B.
*   **When**: I press ⌘Z in B.
*   **Then**: Only edits made in B are undone. Entry A's edits never touch B.

## Technical Plan (Architecture)

### Shape

*   **RememberKit, `Editor/` folder (no AppKit or SwiftUI).** This half holds
    the rules:
    *   finding markdown in a paragraph
    *   which symbols are hidden or faded
    *   which prompt shows, and when
    *   what ⌘B / ⌘I change

    It's plain Swift on `String` and `NSRange`, unit tested, and reusable by
    the iOS editor later (Goal 9).
*   **The app target, `Remember/Editor/`.** This half holds the macOS view:
    *   an `NSTextView` subclass (TextKit 2)
    *   the mapping from the kit's style tokens to Literata fonts and colors
    *   the faded prompt label
    *   the SwiftUI wrapper `EntryEditor`

```text
 EntryDetailView (v1-core entry 36)
   │  EntryEditor(text: $body, kind: kind, showsAllMarkdown: flag).id(entry.id)
   ▼
 MarkdownTextView : NSTextView (TextKit 2)                    [app target]
   │ after an edit: restyle the edited paragraphs
   │ on a caret move: restyle the paragraphs the selection left and entered
   │ Tab / ⌘B / ⌘I: ask the kit for an edit, apply it as one undo step
   ├──► EditorStyleSheet: tokens → Literata fonts, colors, paragraph styles
   ▼
 ┌──────────────────────────── RememberKit/Editor ─────────────────────┐
 │ ParagraphScanner  paragraph text → ParagraphFormat                  │
 │ MarkerVisibility  format + selection + showAll → StyledParagraph    │
 │ EntryPrompts      kind + text + selection → prompt to show (or nil) │
 │ EmphasisToggle    text + selection + bold/italic → TextEdit (or nil)│
 └─────────────────────────────────────────────────────────────────────┘
```

Exact signatures are in the Detailed Implementation Plan (entries 1-5). This
section describes the behaviour.

### The boundary (changes v1-core)

```text
EntryEditor(text: Binding<String>, kind: EntryKind, showsAllMarkdown: Bool)
```

*   **`text`** is the entry's markdown. Only typing, Tab, ⌘B, and ⌘I change
    it, and each is a normal undoable edit.
*   **`kind`** replaces v1-core's `prompt: String?`. The editor picks its own
    prompts ([decisions](./decisions.md#the-editor-owns-its-prompts)).
*   **`showsAllMarkdown`** is a plain value. Its single owner is
    `EntryDetailView`, which stores it in `@AppStorage` (so it stays on
    across entries, and also across relaunches, which is my call) and hands
    it to the Format menu through `focusedSceneValue`.
*   **One view and one undo history per entry.** `EntryDetailView` puts
    `.id(entry.id)` on `EntryEditor`, so each entry gets a fresh text view and
    a fresh coordinator. The text is loaded once, when the view is made.
    *   A text view normally shares the window's undo history.
    *   So the coordinator supplies the view's own `UndoManager` (through
        `undoManager(for:)`), and each entry's undo stays with that entry.
    *   That's what keeps CUJ 5 true.

**v1-core entries this changes:**

| v1-core entry | Change |
| --- | --- |
| 41 `Remember/Editor/EntryEditor.swift` | Replaced by this design (entry 9) |
| 36 `EntryDetailView` | Passes `kind` and `showsAllMarkdown`, adds `.id(entry.id)`, a toolbar button, and the focused scene values (entry 10) |
| 26 `RememberApp` | Gets the Format menu (entry 11) |
| 47 `README.md` | Its editor wording is replaced (entry 12) |
| 4 `Values.swift` | `EntryKind` is declared `Equatable` (entry 12) |
| Manual check 13 | Its font-panel step is replaced (entry 12) |

v1-core.md itself is updated to match (entry 12).

### Finding the markdown (`ParagraphScanner`)

The scanner looks at one paragraph at a time
([decisions](./decisions.md#the-editor-uses-its-own-simple-markdown-rules)).

*   **A paragraph** is the text between paragraph breaks (or the start or end
    of the entry), without the break itself. Breaks are what
    `NSString.paragraphRange(for:)` uses: `\n`, `\r`, `\r\n`, U+2028, and
    U+2029.

**Blocks**, checked at the start of the paragraph, first match wins:

| Block | Starts with | Symbol |
| --- | --- | --- |
| Heading | 1-3 `#` then whitespace (`####` or more stays plain) | the `#`s and the whitespace |
| Quote | `>`, then optional whitespace | the `>` and the whitespace |
| List item | optional indent, then `-`, `*`, `+`, or digits and `.`, then whitespace | the marker only, which stays visible and tinted ([decisions](./decisions.md#list-dashes-stay-as-dashes)) |
| Blank | nothing (an empty paragraph) | none |
| Plain | anything else | none |

**Bold and italic**, in the text after the block symbol. These are GitHub's
rules in simplified form ([decisions](./decisions.md#stars-work-like-github)):

*   `*` can open emphasis when the next character isn't whitespace, and close
    it when the previous character isn't whitespace. It works inside words,
    so `2*3*4` shows the 3 in italics.
*   `_` works the same way, but only at word edges, so `snake_case_name`
    stays plain.
*   `***x***` is bold and italic, `**x**` is bold, and `*x*` is italic.
    Bold can contain italic and the other way around.
*   Anything that doesn't pair stays plain (`unclosed **bold`, `a * b`).
*   Emphasis never crosses a paragraph break.

### Showing and hiding symbols (`MarkerVisibility`)

The kit takes a paragraph's format, the part of the current selection that
belongs to that paragraph (nil if none does), and `showsAllMarkdown`.

**Which paragraph a selection belongs to.** A paragraph's content runs from
its start to just before its break.
*   A caret belongs to the paragraph whose content contains it, including the
    position right after the content's last character.
    *   So a caret at the start of a line belongs to that line, not to the
        line above.
    *   A caret at the end of the text with no final break belongs to the
        last paragraph.
*   A non-empty selection belongs to a paragraph when it overlaps that
    paragraph's content, or covers its break. Just touching the edge doesn't
    count.
*   The empty last line after a final break belongs to no paragraph.

The kit returns:

*   **The paragraph's style:** body, heading level, quote, list item, or
    blank. It applies to the **whole paragraph, including its line break**.
*   **Inline runs:** bold and italic content, the list marker, and each
    symbol as hidden or faded.

Each symbol's visibility comes from this table. The first matching row wins:

| Symbol | Condition | Shown as |
| --- | --- | --- |
| A list marker | always | tinted, never hidden |
| Any other symbol | `showsAllMarkdown` is on | faded |
| A heading or quote symbol | the selection touches this paragraph | faded |
| A bold or italic symbol | the selection touches the span, including both edges | faded |
| Any other symbol | otherwise | hidden |

*   A caret with no selection touches a span when it sits anywhere from the
    span's first symbol to just after its last.
*   A selection touches a span when they overlap.

So arrowing into a bold word shows its `**` before the caret passes them, and
every arrow press moves one visible character (CUJ 4). The view needs no
special caret rule.

### Styles (`EditorStyleSheet`, app target)

| Token | Look |
| --- | --- |
| Body paragraph | Literata 15 pt, `lineHeightMultiple` 1.2, `paragraphSpacing` 4, color `RememberText` |
| Heading 1 / 2 / 3 paragraph | the whole paragraph, symbols included, in Literata bold 21 / 18 / 16 pt |
| Quote paragraph | italic, `RememberSecondaryText`, `firstLineHeadIndent` and `headIndent` 20 |
| List item paragraph | `headIndent` 24, so wrapped lines indent a fixed 24 pt (intended; they don't line up exactly with the text after `- `) |
| Blank paragraph | its line break gets `minimumLineHeight` and `maximumLineHeight` 6, and keeps the body font |
| Bold / italic run | Literata's bold or italic of the size underneath |
| List marker | `AccentColor` (the app's color set, not the system accent) |
| Faded symbol | `RememberSecondaryText` |
| Hidden symbol | system font at 0.1 pt, clear color |

**Order of application** for each paragraph:
1.  Body attributes over the whole paragraph, including its break.
2.  The paragraph style.
3.  Bold and italic runs, from the outermost span inward. Each one converts
    the font of every run underneath it, so a bold word in a heading stays
    heading-sized.
4.  Symbols, which come last so they win.

**Empty last line.** It has no characters to style, so it takes the body
attributes from `typingAttributes`.

**Literata** is bundled and registered by v1-core entries 28 and 29. The
spike showed `NSFont(name: "Literata", size:)` loads it, and
`NSFontManager.convert(_:toHaveTrait:)` finds its bold and italic. Headings
are Literata at their size, converted to bold the same way.

### Restyling (and keeping it fast)

There's no cache. Scanning a paragraph is fast enough (under 1 ms, kit speed
test) to redo whenever it's needed:

*   **After characters change** (`NSTextStorageDelegate.didProcessEditing`
    with `.editedCharacters`): restyle every paragraph in the paragraph range
    around the edited range, with no selection.
    *   The storage is already inside its own edit, so attributes are set
        directly, with no extra `beginEditing`/`endEditing`. A nested edit
        there would run `didProcessEditing` again.
*   **After the edit finishes** (`didChangeText`): restyle the paragraph the
    caret is in, with the selection. That makes its symbols faded again
    before anything is drawn.
*   **On a selection change:** restyle the paragraphs the old selection
    touched (clamped to the current text) and the ones the new selection
    touches.
    *   If the text storage is still in the middle of an edit (its
        `editedMask` isn't empty), the restyle waits until the edit ends
        (`DispatchQueue.main.async`) instead of starting a nested edit.
    *   The old selection is captured before anything changes, so the
        delayed restyle still knows which paragraph the caret left.
*   **While text is being composed** (an accent with ⌥E, or an input method:
    `hasMarkedText()`), nothing is restyled. The caret paragraph is restyled
    once composition ends (`unmarkText`).
*   **When `showsAllMarkdown` actually changes, and when a view is made:** a
    full restyle.

The cost per key depends on the length of one paragraph, not the whole entry.
The one exception is a single paragraph that's thousands of words long.

### Prompts (`EntryPrompts`)

*   **The lists.** These are placeholders until the wording is decided:
    *   **session:** "What happened?", "Who showed up?", "Anything to
        remember for next time?"
    *   **review:** "How was it overall?", "What will you remember about
        it?", "Would you read it again?"
    *   **An unknown kind:** none.
*   **Which one is next.** The next prompt is the first one that isn't
    already a `### <prompt>` line in the entry. So reopening an entry carries
    on where it left off, and renaming a kept heading brings its prompt back,
    which is accepted.
*   **When one shows.** All of these have to be true:
    *   nothing is selected
    *   the caret is at the very end of the entry
    *   the last line is empty, and it's either the only line or the line
        above it is also empty
    *   there's a next prompt

    The cheap checks run first. Searching the text for used prompts only
    happens when the caret is on such a line.
*   **Tab** while a prompt shows inserts `### <prompt>` and a line break, as
    one undo step. Tab anywhere else inserts a tab as normal.
*   **The label** is a separate faded label drawn at the end-of-text caret
    position, not text. It reads "<prompt>    ⇥ to keep", and it ignores
    clicks.
    *   Its position is worked out from the last line only, never by laying
        out the whole entry.
    *   It's updated once per pass of the run loop, after any edit or layout
        in progress has finished.

### ⌘B / ⌘I (`EmphasisToggle`)

The input is the whole text, the selection, and bold or italic. The output is
one edit or a beep. The steps, in order:

1.  If the selection ends with a line break, drop the break from it.
2.  If the selection crosses a line break → beep, and nothing changes.
3.  If the selection (or the caret) is inside a span that has the requested
    style, edges included (bold counts for bold-italic too) → remove that
    style's symbols.
    *   `**x**` → `x`.
    *   `***x***` with ⌘B → `*x*`.
    *   The selection keeps covering the same words.
4.  If the selection isn't empty → wrap it in `**` or `*`.
5.  Otherwise → insert `****` or `**`, with the caret in the middle.

Each press is its own undo step, so it never merges with typing before or
after it. The commands sit in the Format menu (entry 11).

### Text view setup

*   **Plain text only:** `isRichText = false`, so pasting rich text from
    Safari pastes plain text.
*   **Spell check is on (the red underline). Everything that could change
    characters on its own is off:**
    *   automatic spelling correction
    *   smart quotes and dashes
    *   text replacement
    *   smart insert and delete
    *   link and data detection
    *   text completion
    *   inline predictions, which Tab would otherwise accept
    *   math results
*   **Writing Tools stay available.** They only act when I pick them
    ([decisions](./decisions.md#writing-tools-stay-on)).
*   **Find bar is on.** Matches inside hidden symbols highlight at zero width,
    which is accepted.
*   **TextKit 2 stays TextKit 2.** Nothing touches `layoutManager`, because
    any access silently switches the view to the older TextKit 1. Debug
    builds assert it.
*   **Focus.** When an entry opens, the editor takes keyboard focus with the
    caret at the end, scrolled so the end is visible
    ([decisions](./decisions.md#entries-open-at-the-end)).
*   **Size.** The text column is 680 pt wide (including line padding),
    centered, with 48 pt above and below.

## Alternatives Considered

From the spike, `decisions.md`, and the review.

### Alternative A: A web editor (CodeMirror 6) in a web view

*   **Pros**: CodeMirror 6 supports hiding markdown while you type, and
    Obsidian's live preview is built on it.
*   **Cons**: a JavaScript bundle, a Swift-to-JS bridge, and web-view text
    input and spell check instead of the Mac's own. It's a second tech stack.
*   **Reason for Rejection**: Rejected by author. The native `NSTextView`
    did it in the spike with no second stack
    ([decisions](./decisions.md#editor-test-it-works-show-symbols-at-the-cursor)).

### Alternative B: SwiftUI `TextEditor` with styled text

*   **Pros**: the least code, all SwiftUI.
*   **Cons**: rich-text `TextEditor` needs macOS 26, and the app targets
    macOS 15.
*   **Reason for Rejection**: it conflicts with the macOS 15 target
    ([decisions](./decisions.md#mac-first-built-in-swiftui)).

### Alternative C: Apple's swift-markdown parser

*   **Pros**: it follows CommonMark and GitHub exactly.
*   **Cons**:
    *   It would be RememberKit's first dependency.
    *   It reports positions as line and column, which have to be converted
        to text offsets.
    *   It parses the whole document, which makes restyling one paragraph
        at a time harder.
*   **Reason for Rejection**: Rejected by author. The editor's own
    per-paragraph rules cover five kinds of markdown with no dependency
    ([decisions](./decisions.md#the-editor-uses-its-own-simple-markdown-rules)).

### Alternative D: Symbols always hidden

*   **Pros**: the cleanest page.
*   **Cons**: you can't see what you're editing inside a bold word or a
    heading.
*   **Reason for Rejection**: Rejected by author after trying both in the
    spike ([decisions](./decisions.md#editor-test-it-works-show-symbols-at-the-cursor)).

### Alternative E: A raw side pane, or a plain-text mode, for "show markdown"

*   **Pros**: a side pane shows both views at once, and a plain-text mode
    shows the text truly raw.
*   **Cons**:
    *   A side pane takes width from the writing column and is a second view
        to keep in sync.
    *   A plain-text mode drops headings and styling, so the page looks
        completely different.
*   **Reason for Rejection**: Rejected by author. Showing symbols in place
    keeps the page recognizable and reuses the same restyle
    ([decisions](./decisions.md#show-markdown-shows-every-symbol-in-place)).

### Alternative F: The core passes prompts, or only one prompt

*   **Pros**: passing a list keeps the editor unaware of entry kinds, and a
    single prompt needs no v1-core change.
*   **Cons**: one prompt leaves a blank page after the first heading, and a
    list splits the prompt wording away from the editor.
*   **Reason for Rejection**: Rejected by author. Keeping the wording with
    the editor was worth the editor knowing the entry kind
    ([decisions](./decisions.md#the-editor-owns-its-prompts)).

### Alternative G: Restyle the whole entry on every key (the spike's way)

*   **Pros**: the simplest code.
*   **Cons**: 27 ms per key on a 36,000-character entry in the spike.
*   **Reason for Rejection**: it misses Goal 8.

### Alternative H: Drawn bullets, and stars only at word edges

*   **Pros**: a drawn • looks finished, and edge-only stars keep `2*3*4` as
    typed.
*   **Cons**: drawn bullets need a separate layer kept lined up with the
    text, and edge-only stars disagree with GitHub.
*   **Reason for Rejection**: Rejected by author. That's not worth a drawing
    layer, and matching GitHub mattered more
    ([decisions: dashes](./decisions.md#list-dashes-stay-as-dashes),
    [decisions: stars](./decisions.md#stars-work-like-github)).

### Alternative I: Hide symbols through TextKit 2's content-storage delegate

*   **Pros**: the displayed paragraph can leave the symbols out entirely,
    with no 0.1 pt trick.
*   **Cons**: the displayed text then differs from the stored text, so every
    caret position, selection, and edit needs a map between the two. That's
    the class of bug this design avoids.
*   **Reason for Rejection**: the spike showed the 0.1 pt clear-font approach
    works, with no position mapping.

--------------------------------------------------------------------------------

## Non-Functional Requirements

*   **Performance.** See Goal 8.
*   **Data safety.**
    *   Styling (the scanner, visibility, and style sheet) only sets
        attributes, so it can't change stored text.
    *   Tab, ⌘B, and ⌘I come from tested kit functions, and each is one undo
        step.
    *   Every automatic text change is off (Text view setup). Writing Tools
        only act when the user asks.
    *   Each entry's own `UndoManager` keeps undo inside that entry (CUJ 5).
*   **Accessibility.** VoiceOver reads hidden symbols aloud, which is
    accepted (Non-Goals).

## Risks & Mitigations

| Risk | Impact | Mitigation or accepted limit |
| --- | --- | --- |
| TextKit 2 quirks on long entries (scroll jumps, caret drawing) | Rough feel on long entries | Manual check 6 on the 36,000-character sample. If it shows scroll jumps, a misdrawn caret, or restyles over 2 ms, switch that view to TextKit 1 and rewrite the prompt label's positioning. |
| The caret is short on 6 pt blank lines | It looks odd for a moment | Accepted. Blank lines keep the body font to help. Manual check 9 records what happens. |
| Simplified emphasis rules differ from GitHub in odd cases | It renders differently from GitHub | Accepted. The stored text is unchanged. |
| The prompt label sits in the wrong spot | The faded text is misplaced | It's repositioned after every edit, selection change, and resize. Manual check 1. |
| Restyle behaviour inside `processEditing` (no flicker, not recorded in undo) is expected, not yet proven | Flicker, or styling steps in undo | Manual checks 3 and 7 in step E2. |
| `focusedSceneValue` may not reach the menu while an AppKit text view is first responder | ⌘B, ⌘I, and ⌘⇧M stay disabled | Manual check 11 confirms they're enabled with the editor focused. If they aren't, publish the values from the `NSViewRepresentable` itself. |

## Additional Resources

*   [v1-core.md](./v1-core.md): the app this editor plugs into.
*   [decisions.md](./decisions.md): the 2026-12-02 editor calls.
*   The spike: branch `spike/editor`, file `Spikes/EditorSpike/README.md`.
*   The review: [reviews/editor/](./reviews/editor/consolidated_review_report.md).

## Future Improvements

*   **iOS editor:** a `UITextView` version that uses the same kit rules.
*   **More markdown:** links (formatted, then clickable), code, and
    strikethrough, if notes need them.
*   **Drawn bullets**, if the tinted dash starts to feel unfinished.

--------------------------------------------------------------------------------

## Detailed Implementation Plan

### Before starting

*   **When:** build this after v1-core step 6 (the command bar) and before
    v1-core step 7 (docs). It needs:
    *   RememberKit's `EntryKind` (v1-core entry 4)
    *   `EntryDetailView` (36)
    *   `RememberApp` (26)
    *   the fonts and color sets (28, 29)
*   **The spike** is reference only. Its rules are rewritten into the kit
    types below, with tests.
*   **Notation:**
    *   Ranges are UTF-16 offsets (`NSRange`), written `start..<end`.
    *   In tests, a range after "bold" or "italic" with no field name means
        `full`.
    *   Kit ranges are relative to the paragraph, and the view adds the
        paragraph's start.
*   **Characters:**
    *   Paragraph breaks are `\n`, `\r`, `\r\n`, U+2028, and U+2029. These
        are the ones `NSString.paragraphRange(for:)` and
        `enumerateSubstrings(options: .byParagraphs)` use.
    *   "Whitespace" means `CharacterSet.whitespacesAndNewlines`.
    *   "Letter or digit" means `CharacterSet.alphanumerics`.
    *   Both are checked on the Unicode scalar next to a symbol.
    *   "Previous character" stops at the start of the text after the block
        symbol. Before that there is none.
*   **No new dependencies.**

### Build order

| Step | Entries | Done when |
| --- | --- | --- |
| E1. Kit rules | 1-6 | `swift test --package-path Packages/RememberKit` passes every case in entry 6, and the RememberKit iOS build check still passes. |
| E2. The view | 7-10 | The macOS build has no warnings. Manual checks 1-7, 10, 12, and 13 pass, and check 9's result is recorded in DEVLOG. |
| E3. Menu and docs | 11-13 | Manual checks 8 and 11 pass. v1-core.md, the README, DEVLOG, and decisions.md are updated. E3 can finish with the prompt wording still a placeholder (decisions.md, "Still open"). |

### Target Files to Create/Modify

#### Step E1: Kit rules (`Packages/RememberKit/Sources/RememberKit/Editor/`)

##### 1. `EditorTypes.swift` (Create)

*   **Type / Scope**: Value types, all `public`, `Sendable`, and
    `Equatable`, so the tests can compare them.
*   **Proposed Changes**:
    *   `enum ParagraphBlock`:
        *   `.plain`
        *   `.blank`
        *   `.heading(level: Int, marker: NSRange)`
        *   `.quote(marker: NSRange)`
        *   `.listItem(marker: NSRange, ordered: Bool)`
    *   `enum InlineKind`: `.bold`, `.italic`, `.boldItalic`.
    *   `struct InlineSpan`: `kind: InlineKind`, and `full`, `open`, `close`
        as `NSRange`. Its content is `open.upperBound..<close.location`.
    *   `struct ParagraphFormat`: `block`, `inlines: [InlineSpan]`, and
        `blockContent: NSRange` (the text after the block symbol).
    *   `enum ParagraphStyleToken`: `.body`, `.heading(Int)`, `.quote`,
        `.listItem`, `.blank`.
    *   `enum RunToken`: `.bold`, `.italic`, `.listMarker`, `.fadedMarker`,
        `.hiddenMarker`.
    *   `struct StyledRun`: `range: NSRange`, `token: RunToken`.
    *   `struct StyledParagraph`: `paragraph: ParagraphStyleToken` and
        `runs: [StyledRun]`, with runs in application order.
    *   `enum EmphasisKind`: `.bold`, `.italic`.
    *   `struct TextEdit`: `range: NSRange`, `replacement: String`,
        `selection: NSRange`, all in whole-text offsets.

##### 2. `ParagraphScanner.swift` (Create)

*   **Type / Scope**: Pure function.
*   **Proposed Changes**: `ParagraphScanner.scan(_ paragraph: String) ->
    ParagraphFormat`.
    *   **Blocks** (`NSRegularExpression`, anchored, first match wins):

        | Block | Pattern | Symbol range |
        | --- | --- | --- |
        | Blank | empty string | — |
        | Heading | `^(#{1,3})[ \t]+` | the whole match |
        | Quote | `^>[ \t]?` | the whole match |
        | Bullet | `^[ \t]*([-*+])[ \t]+` | capture 1 |
        | Numbered | `^[ \t]*(\d+\.)[ \t]+` | capture 1 |
        | Plain | — | — |

        `blockContent` runs from the end of the whole match to the end of the
        paragraph. For `.plain` and `.blank` it's the whole paragraph.
    *   **Emphasis inside `blockContent`** is a simplified version of
        CommonMark's delimiter stack:
        1.  **Collect runs** of the same character, `*` or `_`.
            *   For `*`: it can open if the next character exists and isn't
                whitespace. It can close if the previous character exists
                and isn't whitespace.
            *   For `_`: the same, and it can also open only if the previous
                character is missing or isn't a letter or digit, and close
                only if the next one is missing or isn't a letter or digit.
        2.  **Pair them.** Walk the runs left to right. For each run that can
            close, find the nearest unused earlier run of the same character
            that can open.
            *   If both have 3 or more left → `.boldItalic`, using 3.
            *   Else if both have 2 or more → `.bold`, using 2.
            *   Else → `.italic`, using 1.

            The used characters come off the inner ends of both runs. Runs
            between the pair can no longer open. Repeat while both the closer
            and an opener still have characters left.
        3.  **Leftovers** are plain.
    *   `inlines` are sorted by `full.location`, then by length, longest
        first, so outer spans come first.

##### 3. `MarkerVisibility.swift` (Create)

*   **Type / Scope**: Pure function.
*   **Proposed Changes**: `MarkerVisibility.style(_ f: ParagraphFormat,
    selection: NSRange?, showAll: Bool) -> StyledParagraph`. `selection` is
    relative to the paragraph, and nil when the selection doesn't belong to
    this paragraph. The view decides that, using the rule in "Which paragraph
    a selection belongs to".
    *   **`paragraph`:**
        *   `.blank` → `.blank`
        *   `.heading(level)` → `.heading(level)`
        *   `.quote` → `.quote`
        *   `.listItem` → `.listItem`
        *   otherwise `.body`
    *   **`runs`, in this order:**
        1.  For each inline span (outermost first): `.bold` and/or
            `.italic` over its content (`.boldItalic` gives both).
        2.  `.listMarker` over a list marker.
        3.  Each heading or quote symbol and each span's `open` and `close`
            → `.fadedMarker` or `.hiddenMarker`, by the visibility table.
    *   **"Touches":**
        *   A caret (`length == 0`) touches a span when `full.location <=
            caret <= NSMaxRange(full)`.
        *   A selection touches a span when `NSIntersectionRange(sel,
            full).length > 0`.
        *   A block symbol is touched when `selection != nil`.

##### 4. `EntryPrompts.swift` (Create)

*   **Type / Scope**: Prompt lists and the rule for when one shows.
*   **Proposed Changes**:
    *   `list(for: EntryKind) -> [String]` returns the Prompts lists, and
        `[]` for `.unknown`.
    *   `next(in text: String, kind: EntryKind) -> String?` returns the first
        prompt `p` for which no paragraph of `text` equals `"### " + p`.
    *   `toShow(text: String, selection: NSRange, kind: EntryKind) ->
        String?` checks, in this order, and returns nil as soon as one fails:
        1.  `selection.length == 0`
        2.  `selection.location == text.utf16.count`
        3.  The caret is on an empty last line: `text` is empty, or ends with
            a paragraph break.
        4.  The line above it is empty or missing: `text` is empty, or the
            last paragraph that `enumerateSubstrings(options: .byParagraphs)`
            finds (the one ending in that final break) is empty. Only the
            text's last few hundred characters are looked at.

        If all of them pass, it returns `next(in:kind:)`.
    *   `insertion(for prompt: String) -> String` returns `"### \(prompt)\n"`.

##### 5. `EmphasisToggle.swift` (Create)

*   **Type / Scope**: Pure function.
*   **Proposed Changes**: `EmphasisToggle.apply(_ kind: EmphasisKind, text:
    String, selection: NSRange) -> TextEdit?`. The symbol is `**` or `*`,
    and `n` is its UTF-16 length.
    1.  If the selection ends with a paragraph break, shorten it to exclude
        that break.
    2.  If the selection crosses a paragraph break → nil.
    3.  Scan the selection's paragraph. If a span with the requested style
        (`.bold` or `.boldItalic` for bold, `.italic` or `.boldItalic` for
        italic) has a `full` range that contains the selection (a caret at
        either edge of `full` counts), **unwrap**:
        *   `range = full`.
        *   The replacement is the span's text with the requested style's
            `n` characters removed from the inner ends of `open` and
            `close`, so `**x**` → `x`, and `***x***` with bold → `*x*`.
        *   `selection` keeps covering the same content characters, clamped
            into the new content.
    4.  Else, if `selection.length > 0`, **wrap**: `range = selection`,
        `replacement = sym + selected + sym`, and `selection` shifted by `n`.
    5.  Else, **insert** `sym + sym` at the caret, with the caret at `+n`.

##### 6. `Packages/RememberKit/Tests/RememberKitTests/Editor/` (Create): `ParagraphScannerTests.swift`, `MarkerVisibilityTests.swift`, `EntryPromptsTests.swift`, `EmphasisToggleTests.swift`

*   **Type / Scope**: Swift Testing. Each case is input → expected result.
*   **Proposed Changes**:
    *   **`ParagraphScannerTests`:**
        *   **Blocks:**
            *   `"## Who's who"` → `.heading(2, 0..<3)`, no inlines
            *   `"# "` → `.heading(1, 0..<2)`, empty `blockContent`
            *   `"#"` → `.plain`
            *   `"#### x"` → `.plain`
            *   `"#x"` → `.plain`
            *   `"> quote"` → `.quote(0..<2)`
            *   `">x"` → `.quote(0..<1)`
            *   `"- **Rocky**: x"` → `.listItem(0..<1, ordered: false)`, bold
                with full `2..<11`, open `2..<4`, close `9..<11`
            *   `"+ x"` → `.listItem(0..<1, ordered: false)`
            *   `"  - x"` → `.listItem(2..<3, ordered: false)`
            *   `"12. item"` → `.listItem(0..<3, ordered: true)`
            *   `""` → `.blank`
        *   **Emphasis:**
            *   `"**why** the"` → bold `0..<7`
            *   `"*Taumoeba*,"` → italic `0..<10`
            *   `"***x***"` → boldItalic, full `0..<7`, open `0..<3`, close
                `4..<7`
            *   `"**a *b* c**"` → bold `0..<11`, then italic `4..<7`, in
                that order
            *   `"2*3*4"` → italic, full `1..<4`, open `1..<2`, close `3..<4`
            *   `"snake_case_name"` → none
            *   `"_hi_ there"` → italic `0..<4`
            *   `"unclosed **bold"` → none
            *   `"a * b"` → none
            *   `"** x**"` → none
            *   `"> **q**"` → `.quote(0..<2)`, bold `2..<7`
            *   `"## **a**"` → `.heading(2, 0..<3)`, bold `3..<8`
    *   **`MarkerVisibilityTests`** (with `"**why** x"` unless stated):
        *   **Hidden and faded:**
            *   selection nil → runs: `.bold` `2..<5`, `.hiddenMarker`
                `0..<2`, `.hiddenMarker` `5..<7`, paragraph `.body`
            *   caret 0, 3, or 7 → both markers `.fadedMarker`
            *   caret 8 → both `.hiddenMarker`
            *   selection `6..<9` → both `.fadedMarker`
            *   `showAll`, selection nil → both `.fadedMarker`
        *   **Blocks:**
            *   `"## Hi"`, caret 4 → paragraph `.heading(2)`, `0..<3`
                `.fadedMarker`. With selection nil → `.hiddenMarker`.
            *   `"- x"`, selection nil → `0..<1` `.listMarker`, paragraph
                `.listItem`
            *   `"- x"` with `showAll` → `0..<1` still `.listMarker`
            *   `"> q"`, selection nil → paragraph `.quote`, `0..<2`
                `.hiddenMarker`
            *   `""` → paragraph `.blank`, no runs
        *   **Bold-italic:** `"***x***"`, selection nil → `.bold` and
            `.italic` both over `3..<4`
    *   **`EntryPromptsTests`:**
        *   **`next(in:kind:)`:**
            *   `""`, `.session` → "What happened?"
            *   `"### What happened?\nfoo\n"`, `.session` → "Who showed up?"
            *   `"### What happened?\n### Who showed up?\n### Anything to
                remember for next time?\n"`, `.session` → nil
            *   `"## What happened?"`, `.session` → "What happened?"
            *   `""`, `.review` → "How was it overall?"
            *   `""`, `.unknown("x")` → nil
        *   **`toShow`** (kind `.session`):
            *   `""`, `0..<0` → "What happened?"
            *   `"### What happened?\n"`, at its end → nil (the line above
                is the heading)
            *   `"### What happened?\nfoo\n\n"`, at its end → "Who showed
                up?"
            *   `"\n"`, at its end → "What happened?" (an empty line above an
                empty last line)
            *   the same text with the caret at 3 → nil
            *   the same text with selection `0..<3` → nil
        *   **`insertion(for:)`:** "Who showed up?" → `"### Who showed up?\n"`
    *   **`EmphasisToggleTests`:**
        *   **Wrap:**
            *   `"a why b"`, `2..<5`, bold → range `2..<5`, `"**why**"`,
                selection `4..<7`
            *   the same with italic → `"*why*"`, selection `3..<6`
            *   second paragraph: `"x\na why b"`, `4..<7`, bold → range
                `4..<7`, `"**why**"`, selection `6..<9`
            *   trailing break: `"why\n"`, `0..<4`, bold → range `0..<3`,
                `"**why**"`, selection `2..<5`
        *   **Unwrap:**
            *   `"a **why** b"`, `4..<7`, bold → range `2..<9`, `"why"`,
                selection `2..<5`
            *   `"a **why** b"`, caret 5, bold → range `2..<9`, `"why"`,
                caret 3
            *   `"a **why** b"`, `2..<9` (symbols included), bold → range
                `2..<9`, `"why"`, selection `2..<5`
            *   `"***x***"`, `3..<4`, bold → range `0..<7`, `"*x*"`,
                selection `1..<2`
            *   `"***x***"`, `3..<4`, italic → range `0..<7`, `"**x**"`,
                selection `2..<3`
        *   **Insert:** `"ab"`, caret 2, bold → range `2..<2`, `"****"`,
            caret 4
        *   **Edge:** `"a **why** b"`, caret 9 (just after the closing
            `**`), bold → range `2..<9`, `"why"`, caret 5
        *   **Crossing a break:** `"a\nb"`, `0..<3`, bold → nil
    *   **Speed:** scanning and styling a 2,000-character paragraph 1,000
        times takes under 1 second in `swift test`.
        *   The paragraph is a string literal in `ParagraphScannerTests.swift`:
            the sentence `"Ryland finally figured out **why** the Astrophage
            stopped breeding. It's the *Taumoeba*. "` repeated until it's at
            least 2,000 characters.

#### Step E2: The view (`Remember/Editor/`)

##### 7. `EditorStyleSheet.swift` (Create)

*   **Type / Scope**: `@MainActor enum EditorStyleSheet` with static
    members. It maps tokens to AppKit attributes.
*   **Proposed Changes**:
    *   **Fonts:**
        *   `bodyFont` = `NSFont(name: "Literata", size: 15)`.
        *   If that's nil, fall back to the serif system font
            (`NSFont.systemFont(ofSize: 15).fontDescriptor.withDesign(.serif)`)
            and fail an assertion in Debug.
        *   Heading fonts are `NSFont(name: "Literata", size: 21 / 18 / 16)`,
            converted with `.boldFontMask`.
    *   **Colors:** the generated `NSColor.rememberText` and
        `NSColor.rememberSecondaryText` (v1-core entry 29), and
        `NSColor(named: "AccentColor")!`.
    *   **Paragraph styles:**
        *   `base()` gives the body font, `RememberText`, and an
            `NSMutableParagraphStyle` with `lineHeightMultiple` 1.2 and
            `paragraphSpacing` 4.
        *   `paragraphAttributes(_ token: ParagraphStyleToken)` follows the
            Styles table.
    *   **Runs:** `apply(_ run: RunToken, to storage: NSTextStorage, range:
        NSRange)`. Bold and italic convert each font run inside `range` with
        `NSFontManager.shared.convert(_:toHaveTrait:)`, found with
        `enumerateAttribute(.font, in:)`.
    *   **Applying a paragraph:** `applyParagraph(_ styled: StyledParagraph,
        to storage:, paragraphRange:)` does it in the order from Styles:
        1.  base over `paragraphRange` (including its break), with
            `setAttributes` so earlier styling is cleared
        2.  the paragraph attributes over the same range
        3.  `runs` in order, offset by the paragraph's start

##### 8. `MarkdownTextView.swift` (Create)

*   **Type / Scope**: `final class MarkdownTextView: NSTextView`, made with
    `init(usingTextLayoutManager: true)`, plus `extension MarkdownTextView:
    @preconcurrency NSTextStorageDelegate`.
*   **Proposed Changes**:
    *   **Setup (`configure()`):**
        *   `isRichText = false`, `allowsUndo = true`.
        *   `isContinuousSpellCheckingEnabled = true`.
        *   Every one of these is `false`:
            *   `isAutomaticSpellingCorrectionEnabled`
            *   `isAutomaticQuoteSubstitutionEnabled`
            *   `isAutomaticDashSubstitutionEnabled`
            *   `isAutomaticTextReplacementEnabled`
            *   `smartInsertDeleteEnabled`
            *   `isAutomaticLinkDetectionEnabled`
            *   `isAutomaticDataDetectionEnabled`
            *   `isAutomaticTextCompletionEnabled`
        *   On macOS 14+ also `inlinePredictionType = .no`, and on macOS 15+
            `mathExpressionCompletionType = .no`.
        *   `writingToolsBehavior` is left at its default (Writing Tools
            stay available).
        *   `usesFindBar = true`.
        *   `drawsBackground = false`.
        *   `textStorage?.delegate = self`.
        *   `typingAttributes = EditorStyleSheet.base()`.
        *   **Layout:**
            *   `isVerticallyResizable = true`,
                `isHorizontallyResizable = false`
            *   `autoresizingMask = [.width]`
            *   `minSize` = width 0 and the scroll view's content height, so a
            click below a short entry still focuses it. `maxSize` = the
            largest finite size.
            *   `textContainer?.widthTracksTextView = true`
        *   **Debug only:**
            *   `assert(textLayoutManager != nil)`
            *   an observer of `NSTextView.willSwitchToNSLayoutManagerNotification`
                that fails an assertion
    *   **Rule:** nothing in this file reads `layoutManager`.
    *   **State** (with defaults, so the subclass inherits
        `init(usingTextLayoutManager:)`):
        *   `kind: EntryKind = .unknown("")`
        *   `showsAllMarkdown: Bool = false`. Its `didSet` does a full
            restyle only when the value changed.
        *   `lastSelection = NSRange(location: 0, length: 0)`, used to know
            which paragraphs to restyle on a selection change
        *   `promptUpdateQueued = false`
    *   **`restyle(paragraphsIn range: NSRange, selection: NSRange?,
        wrapInEditing: Bool)`:**
        *   Clamp `range` to the current length.
        *   For each paragraph in `(textStorage.string as
            NSString).paragraphRange(for:)`, scan its text without the
            break.
        *   Work out the selection for that paragraph with the rule in
            "Which paragraph a selection belongs to" (or nil).
        *   Build the `StyledParagraph` and apply it.
        *   With `wrapInEditing: true`, all of it happens inside one
            `beginEditing`/`endEditing`. With `false`, attributes are set
            directly.
        *   `restyleAll()` calls it over the whole text with the current
            selection and `wrapInEditing: true`.
    *   **`textStorage(_:didProcessEditing:range:changeInLength:)`:** if the
        mask contains `.editedCharacters` and `!hasMarkedText()`, restyle the
        paragraphs in `editedRange` with `selection: nil` and `wrapInEditing:
        false`. Attribute changes made here aren't registered with the undo
        manager, which manual check 7 verifies.
    *   **`didChangeText()`:**
        1.  `super`.
        2.  If `!hasMarkedText()`, restyle the caret paragraph with the
            selection (`wrapInEditing: true`). This also covers a composition
            that AppKit commits without calling `unmarkText()`.
        3.  `schedulePromptUpdate()`.
    *   **`setSelectedRanges(_:affinity:stillSelecting:)`:**
        1.  `let old = lastSelection`, then `super`.
        2.  `lastSelection = selectedRange()`, then `typingAttributes =
            EditorStyleSheet.base()`.
        3.  If `hasMarkedText()`, stop.
        4.  Restyle the paragraphs touched by `old` and by the new selection
            (`wrapInEditing: true`). If `textStorage.editedMask` isn't empty,
            do this in `DispatchQueue.main.async { [weak self] in … }`
            instead, passing `old` in and reading the current selection when
            it runs.
        5.  `schedulePromptUpdate()`.
    *   **`unmarkText()`:** `super`, then restyle the caret paragraph.
    *   **`viewDidMoveToWindow()`:** the first time there's a window:
        1.  `restyleAll()`.
        2.  Put the caret at the end and `scrollRangeToVisible(selectedRange())`
            ([decisions](./decisions.md#entries-open-at-the-end)).
        3.  In `DispatchQueue.main.async`, `window?.makeFirstResponder(self)`,
            so SwiftUI's own focus handling after a sidebar click doesn't
            undo it.
        4.  `schedulePromptUpdate()`.
    *   **`setFrameSize(_:)`:**
        *   `super`.
        *   `side = max(32, (width - 680) / 2)`.
        *   Set `textContainerInset = NSSize(width: side, height: 48)` only
            if it changed. That's 48 pt above and below.
        *   `schedulePromptUpdate()`.
    *   **The prompt label** is a `PromptLabel: NSTextField` (label style,
        `hitTest` returns nil), in `bodyFont` and `RememberSecondaryText`.
        It's added with `addSubview` in `configure()`.
        *   **`schedulePromptUpdate()`:** if `promptUpdateQueued` is false,
            set it and call `DispatchQueue.main.async { [weak self] in
            self?.updatePrompt() }`. So the label is updated at most once per
            pass of the run loop, never in the middle of an edit or a layout
            pass.
        *   **`updatePrompt()`:**
            1.  Clear `promptUpdateQueued`.
            2.  Call `EntryPrompts.toShow(text:selection:kind:)`. If nil,
                hide the label.
            3.  Otherwise take the last line's rect, from the end only:
                `enumerateTextLayoutFragments(from: documentRange.endLocation,
                options: [.reverse, .ensuresLayout])`, stopping at the first
                fragment.
                *   Use its last `NSTextLineFragment` (that's the extra empty
                    line after a final break, when there is one), and its
                    typographic bounds offset by the fragment's frame origin.
                *   With empty text, the rect is at y 0, one body line high.
            4.  Place the label at x = `textContainerOrigin.x` + the line
                padding. Set its baseline to the rect's `minY` +
                `bodyFont.ascender` + `textContainerOrigin.y`, measured to the
                label text's baseline.
            5.  Set the text to `"\(prompt)    ⇥ to keep"` and show it.
    *   **`insertTab(_:)`:** if `EntryPrompts.toShow(...)` isn't nil, then
        `breakUndoCoalescing()`, then `insertText(EntryPrompts.insertion(for:),
        replacementRange: selectedRange())`, then `breakUndoCoalescing()`.
        Otherwise call `super`.
    *   **`@objc toggleMarkdownBold(_:)` / `toggleMarkdownItalic(_:)`:**
        *   Call `EmphasisToggle.apply`. Nil → `NSSound.beep()`.
        *   Otherwise: `breakUndoCoalescing()`, then
            `shouldChangeText(in:replacementString:)`. If that returns false,
            stop. Otherwise `textStorage?.replaceCharacters(in:with:)`, then
            `didChangeText()`, then `setSelectedRange(edit.selection)`, then
            `breakUndoCoalescing()`.
    *   **Debug logging** (inside `#if DEBUG`), with
        `Logger(subsystem: "com.peds24.remember", category: "editor")` at
        `.notice`, which Console.app and Xcode both show by default:
        *   for each restyle: the paragraph count and the time it took
        *   in `didChangeText`: the name of the font at the caret

##### 9. `Remember/Editor/EntryEditor.swift` (Modify; replaces v1-core entry 41)

*   **Type / Scope**: `NSViewRepresentable` around an `NSScrollView`.
*   **Proposed Changes**:
    *   `EntryEditor(text: Binding<String>, kind: EntryKind,
        showsAllMarkdown: Bool)`.
    *   **`makeNSView`:**
        *   Scroll view: `hasVerticalScroller = true`, `drawsBackground =
            false`, and `documentView` = the text view, starting with the
            scroll view's `contentSize` as its frame.
        *   Text view: `MarkdownTextView`, `configure()`, `string = text`,
            `kind`, `showsAllMarkdown`, `delegate = coordinator`.
        *   The text is never set again after this (`.id` gives a new view
            per entry).
    *   **The coordinator** is the `NSTextViewDelegate`:
        *   `textDidChange` writes `text`.
        *   It holds `let undo = UndoManager()` and returns it from
            `undoManager(for:)`. Each entry's view (through `.id`) gets a
            fresh coordinator, so undo history never crosses entries.
    *   **`updateNSView`:** if `tv.kind != kind`, set it and call
        `updatePrompt()`. Set `tv.showsAllMarkdown` (the property's own
        guard skips it when unchanged). Never read or set `string`.

##### 10. `Remember/MainWindow/EntryDetailView.swift` (Modify; v1-core entry 36)

*   **Type / Scope**: Hooking the editor into the entry screen.
*   **Proposed Changes**:
    *   `@AppStorage("showsAllMarkdown") var showsAllMarkdown = false`.
    *   The entry from the view's `@Query` is used through `@Bindable`, so
        `$entry.body` is a binding.
    *   `EntryEditor(text: $entry.body, kind: entry.kindValue,
        showsAllMarkdown: showsAllMarkdown).id(entry.id)`.
    *   **Toolbar button:** SF Symbol `number`, help text "Show Markdown
        (⌘⇧M)", toggling `showsAllMarkdown`.
    *   **Focused scene values:**
        *   `.focusedSceneValue(\.showsAllMarkdown, $showsAllMarkdown)`
        *   `.focusedSceneValue(\.entryEditorShown, true)`
        *   Both keys are declared in this file on `FocusedValues`:
            `@Entry var showsAllMarkdown: Binding<Bool>?` and `@Entry var
            entryEditorShown: Bool?`.

#### Step E3: Menu and docs

##### 11. `Remember/App/RememberApp.swift` (Modify; v1-core entry 26)

*   **Type / Scope**: The Format menu, added with `.commands` on the
    `Window("Remember", id: "main")` scene.
*   **Proposed Changes**:
    *   Add `TextEditingCommands()`, which gives the standard Find items, so
        ⌘F reaches the text view.
    *   Add a `FormatCommands: Commands` that reads
        `@FocusedValue(\.entryEditorShown)` and
        `@FocusedBinding(\.showsAllMarkdown)`. It uses
        `CommandMenu("Format")`, which always creates the menu, with:
    *   "Bold" ⌘B →
        `NSApp.sendAction(#selector(MarkdownTextView.toggleMarkdownBold(_:)),
        to: nil, from: nil)`
    *   "Italic" ⌘I, the same way
    *   "Show Markdown" ⌘⇧M → toggles the binding

    All three are `.disabled` when no entry is open. If the editor isn't
    first responder, ⌘B and ⌘I do nothing, which is accepted.

    SwiftUI adds no default text-formatting commands here, so ⌘B and ⌘I
    aren't defined twice.

##### 12. `docs/design/v1-core.md` (Modify)

*   **Type / Scope**: Design doc update.
*   **Proposed Changes**:
    *   **Editor boundary:** the new signature, `.id(entry.id)`, and a link to
        `editor.md`.
    *   **Non-Goals ("The editor's rendering")** and **Future Improvements
        ("Editor design")**: point to `editor.md` as done.
    *   **Entry 26:** add the Format menu.
    *   **Entry 36:** the new `EntryEditor` call, the toolbar button, and the
        focused values.
    *   **Entry 41:** "replaced by editor.md entry 9", with its placeholder
        prompts removed.
    *   **Entry 47:** the README editor line becomes "Headings, bold,
        italic, quotes, and lists format as you type, and their symbols only
        show where your cursor is (list dashes stay visible). ⌘B and ⌘I add
        or remove bold and italic. A button shows all the markdown."
    *   **Entry 4:** `EntryKind` is declared `Equatable`. The view compares
        kinds.
    *   **Manual check 13:** "the font panel shows Literata in the editor"
        becomes "the Debug log's font name at the caret is Literata".

##### 13. `README.md`, `DEVLOG.md`, `docs/design/decisions.md` (Modify)

*   **Type / Scope**: Docs.
*   **Proposed Changes**:
    *   **README "What it does":** the same editor line as entry 12, so the
        README and v1-core entry 47 agree.
    *   **DEVLOG:** a session entry.
    *   **decisions.md:** the prompt wording, if it's decided by then.

### Verification Plan

*   **Build:** `xcodegen generate && xcodebuild -project Remember.xcodeproj
    -scheme Remember -destination 'platform=macOS' build`, with no warnings.
*   **Unit tests:** `swift test --package-path Packages/RememberKit`. Every
    case in entry 6 passes.
*   **iOS check:** `cd Packages/RememberKit && xcodebuild -scheme
    RememberKit -destination 'generic/platform=iOS' build`. This shows the
    editor rules use no AppKit.
*   **Manual checks** (Debug build, results recorded in DEVLOG):
    1.  **Prompts:**
        *   `write <book>` opens a session entry with the caret in it and
            "What happened?    ⇥ to keep" faded on the first line.
        *   Tab → the line becomes a bold heading, the caret is on the next
            line, and no prompt shows there.
        *   Type a sentence, then Return twice → "Who showed up?    ⇥ to
            keep" shows faded on the empty line.
        *   Resize the window → it stays on that line.
    2.  **Reopening and old entries:**
        *   Enter a stopping point, open another book, then `remember` the
            first book.
        *   Put the caret at the very end (⌘↓). The next unused prompt
            shows.
        *   Click on any blank line between paragraphs. No prompt shows.
    3.  **Inline symbols:**
        *   Type `**why**`, then click elsewhere → no stars.
        *   Arrow into the word → the stars show faded before the caret
            passes them, and each arrow press moves one visible character.
        *   Arrow out → hidden.
        *   While typing inside the word, its stars never switch to hidden
            (that's what "flicker" means here).
    4.  **Headings:**
        *   With the caret anywhere on a `## Heading` line, the `##` shows
            faded, at heading size.
        *   With the caret at the start of the next line, it's hidden.
        *   With the caret at the very end of an entry whose last line is
            `**why**` (no final break), the stars show faded.
    5.  **Typing after bold:** type "x" after the closing `**`. It isn't
        bold.
    6.  **Speed:**
        *   Paste about 36,000 characters of mixed markdown into one entry
            (for example, the spike's long sample from `spike/editor`).
        *   Type in the middle.
        *   Every restyle logged from a single typed character is under
            2 ms.
        *   The line under the caret doesn't move up or down after a
            keystroke.
    7.  **Undo:**
        *   Type a word and ⌘Z → the word is gone.
        *   Tab-keep a prompt and ⌘Z → only the heading is removed.
        *   During these steps, every ⌘Z press changes the text. None of them
            only changes styling.
    8.  **⌘B and ⌘I:**
        *   Select "why", ⌘B → bold. ⌘B again → plain.
        *   ⌘B on a word, then ⌘Z → only the stars are removed.
        *   With the caret inside a bold word, ⌘B → plain.
        *   With nothing selected, ⌘I → the caret is between two stars.
        *   A selection across two lines → a beep.
    9.  **Blank lines (recorded, not pass/fail):** on a blank line between
        paragraphs, write in DEVLOG whether the caret is full height or
        short. Short is accepted.
    10. **Appearance:** in light and in dark mode:
        *   body text is `RememberText`
        *   faded symbols and the prompt have lower contrast than body text
        *   list dashes are the app's accent color
        *   the Debug log of the caret's font name shows `Literata`
    11. **Show markdown:**
        *   ⌘⇧M (or the toolbar button) shows every symbol faded, and the
            caret doesn't move.
        *   Open another entry → it's still on.
        *   ⌘⇧M → hidden again.
        *   With no entry open, the menu items are disabled.
        *   With an entry open and the editor focused, Format → Bold is
            enabled.
    12. **Undo stays with its entry (CUJ 5):**
        *   Edit entry A, then open entry B.
        *   Edit → Undo is disabled until B is edited.
        *   Press ⌘Z in B. B doesn't change.
        *   Reopen A. It still has the edit.
    13. **Typing and pasting:**
        *   Type `Ryland's é` with ⌥E then E. The accent composes normally,
            and its underline stays until the letter is finished.
        *   Inline predictions don't appear, and Tab on an empty last line
            keeps a prompt.
        *   A misspelled word gets the red underline, and is never
            auto-corrected.
        *   Typing `"` gives a straight quote.
        *   Pasting rich text from Safari pastes plain text.
        *   ⌘F finds text.
