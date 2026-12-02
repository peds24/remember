# Stage 5: Initial Zoom Out Review

*   **Target:** [v1-core.md](../../v1-core.md) (full file, 1326 lines)
*   **Context given to reviewers:** [brainstorm.md](../../brainstorm.md), [decisions.md](../../decisions.md)
*   **Reviewers:** egm-zoom-out (zoom-out standard), egm-inventive-catalyst (REVIEW mode)
*   **Date:** 2026-12-01

## Where the two reviewers overlap

Both reviewers flagged the same two areas separately, so these carry the most
weight:

1.  **Required progress blocks too many ways of leaving.** Zoom Out Finding 1
    and Catalyst Finding 2. Both suggest blocking only when navigating
    inside the app. Quit, logout, and window close would fall back to the
    crash path the design already has: the entry is marked and you're asked
    on the next visit.
2.  **The `add` flow doesn't fit in a panel that hides when it loses
    focus.** Zoom Out Finding 2 and Catalyst Finding 5. Zoom Out says to move
    `add` into the main window. Catalyst says to keep it in the panel but
    save the flow's state so it survives the panel hiding.

Both also flagged the "No current read matches" message being wrong for
`remember`.

---

## Zoom Out Review

**Files read:** the persona, the zoom-out standard, the target, `brainstorm.md`,
`decisions.md`. There's no Swift code in the repo yet, so reuse findings are
about platform and framework features only.

**Overall:** The doc gives enough context. The objective, problem, and scope
are clear and line up with the brainstorm and decision log. The structure is
lean for what was decided: one Kit package, one app target, one `Library` that
owns every data change, and stats calculated instead of stored. There are no
blockers.

### Finding 1: The "Required progress" guard covers every way of leaving, including quit and window close

*   **Severity:** Major
*   **Affected scope:** "Required progress" (lines 422-452), file 25
    `AppDelegate` (`applicationShouldTerminate` / `.terminateLater`), file 26
    `AppRouter.navigate`, file 34 (window close through the guard).
*   **Simplicity rationale:** The guard covers six ways of leaving:
    navigation, back/forward, new entry, window close, panel commands, and
    app quit. Two of them are expensive:
    *   Quit needs an async `.terminateLater` handshake tied to sheet state.
    *   Window close needs an `NSWindowDelegate.windowShouldClose` hook on a
        SwiftUI `Window` scene, and the doc doesn't say how that hook gets
        installed.

    It's the most complex interaction rule in v1, and it touches the app
    delegate, the router, the panel, and the window.

    The design already has a soft fallback for the same situation. After a
    crash, an entry without progress shows a highlighted field, the guard
    runs again on the next leave, and stats skip the entry. Quit and window
    close could use that same path. Blocking would then apply only to
    in-app navigation and panel commands. That still meets the decision,
    because you can't move to another entry without answering. It removes
    `terminateLater`, the window-close hook, and manual checks 6 and part
    of 10.

    If you want quit to stay blocked, the doc at least needs to say how
    window close gets intercepted on a SwiftUI `Window`. Right now it's
    stated as a fact without a way to do it.

### Finding 2: The whole add flow lives inside a non-activating panel that hides when it loses key status

*   **Severity:** Major
*   **Affected scope:** "Running commands" `add <q>` row (line 316), files 27
    (`resignKey` hides the panel), 30 `AddBookFlowView`, 31 `ManualAddForm`.
*   **Simplicity rationale:** The panel is built for one line of input. It's
    non-activating, it floats, and it hides when it loses focus. Inside it,
    `add` runs:
    *   a lookup with a spinner
    *   a results list with covers
    *   a duplicate prompt
    *   a pages/chapters picker
    *   a chapter count field
    *   "Write an entry now?"
    *   a full manual form with validation

    Any focus loss during that sequence closes the panel and loses the flow.
    That includes clicking away during a slow lookup, or a popover taking
    focus. The panel also has to grow to fit the forms.

    Every other command already ends in the main window. The simpler split
    is for the panel to parse and route, and for `add <q>` to open the main
    window on an add screen that runs the lookup there. The panel stays a
    text field plus a short suggestion list. Multi-step UI moves to the
    window, which has normal focus, sheets, and resizing. Adding a book
    happens much less often than writing, so "from anywhere" loses nothing
    that matters.

### Finding 3: The same rules are written down two or three times, and the copies already disagree

*   **Severity:** Major
*   **Affected scope:** Goals vs. Technical Plan vs. Detailed Implementation
    Plan.
*   **Simplicity rationale:** The command bar panel, required progress, book
    overview, stats, and themes are each fully written out two or three
    times. The copies have already drifted:
    *   **Theme:** "A `Theme` struct" with 6 colors (line 488) vs. "`enum
        Theme`" with 7 colors including `tabSelected` (file 45).
    *   **Stats signature:** `(Book, Reading, [Entry], pace, today)` (line
        372) vs. `make(book:reading:pace:today:calendar:)` (file 11).
    *   **Duplicate key:** "same `isbn` or `sourceID`" (line 347) vs. "`isbn`
        or `(source, sourceID)`" (file 8). The second is right, because a
        `sourceID` alone can collide across APIs.
    *   **Result year:** `BookCandidate` gets `year` in file 16 but not in the
        lookup section (line 333).
    *   **Empty-match message:** "No current read matches" also applies to
        `remember` (line 326), but `remember` searches all books.

    Fix: keep the Technical Plan at contract level (models, responsibilities,
    data flow, rules), and have the file list point to those sections ("per
    Stats") instead of repeating them. One source per rule prevents drift.

### Finding 4: Low-level details in the architecture sections

*   **Severity:** Nit
*   **Affected scope:** "Command bar → Panel/Parsing" (lines 273-309), lookup
    URLs (337-344), file 27 (`NSPanel` style masks, 600 pt, top third),
    file 33 (literal Swift for the shortcut), file 43 (17 pt, 1.5 spacing,
    680 pt), file 29.
*   **Simplicity rationale:** Pixel sizes, style-mask arrays, endpoint query
    strings, and Swift literals are implementation choices. They make the
    doc longer to review, and they go out of date whenever the code changes.
    Keep the behaviour ("floating, appears on every Space, hides on Esc") and
    leave the values to the code.

### Finding 5: Forward-compatibility code for sync that doesn't exist yet

*   **Severity:** Nit
*   **Affected scope:** `Entry.progressUnit` (line 251), "Current position"
    rule (line 378), file 5 (`unknown(String)` on `EntryKind` and
    `BookSource`), `Entry.updatedAt` (line 248).
*   **Simplicity rationale:**
    *   **`Entry.progressUnit`:** the unit is fixed per book and v1 has no way
        to change it, so this field is a copy that can never differ from
        `Book.progressUnit`. Stats still pays for it with an extra "matches
        the book's unit" filter. The stated reason ("old entries stay readable
        if comics add new units") doesn't hold, because comics add a new unit
        to new books, not to existing ones.
    *   **`unknown(String)`:** only matters when an older app version reads
        records from a newer one, which needs sync. Keeping it on
        `ProgressUnit` matches the decision log. Adding it to `EntryKind` and
        `BookSource` is speculative.
    *   **`updatedAt`:** written but never read by any feature in the doc.

    None of these costs much. If you keep the per-entry unit so the design
    stays literal to the "two plain fields" decision, say that's the reason.

### Finding 6: Use Xcode's generated asset symbols instead of a hand-written `Theme`

*   **Severity:** Nit
*   **Affected scope:** "Themes" (lines 488-491), file 45.
*   **Simplicity rationale:** Since Xcode 15, color sets in the asset catalog
    generate typed accessors (`Color.background`, `Color.tabSelected`). A
    hand-written `Theme` enum is a second list to keep in sync with the
    catalog. Use the generated symbols and keep only `Font.literata(size:)`.

### Finding 7: Editor styling has leaked into the core

*   **Severity:** Nit
*   **Affected scope:** Non-Goals (lines 84-87, "Literata typography ...
    belong to the separate editor design") vs. "Editor boundary" (line 462)
    and file 43 (Literata 17 pt, 1.5 spacing, 680 pt, prompt overlay and
    text).
*   **Simplicity rationale:** The doc says typography and prompts belong to
    the editor design, then sets both for the placeholder. Either the
    placeholder is a plain `TextEditor`, as in the diagram, or the non-goal
    is wrong. The cheap fix is a plain `TextEditor` with a basic font, so the
    editor spike owns those choices. `prompt:` can stay in the boundary.

### Finding 8: Launch at login pops the command bar onto the screen

*   **Severity:** Nit
*   **Affected scope:** "At launch" (line 285, "Opening Remember (Dock,
    Finder, or login) shows the command bar"), file 25
    `applicationDidFinishLaunching`.
*   **Simplicity rationale:** With launch at login on, the bar shows up at
    every boot. The point of starting at login is to have the hotkey ready,
    not to show UI. A login launch should start hidden. The doc should say
    so, so it isn't left to whoever builds it.

### Checked and not flagged

*   **`Reading` model for rereads:** adding it later would need a custom
    migration to move entries onto it. Adding it now avoids that and
    matches the decision log.
*   **CloudKit-compatible rules and `RememberSchemaV1` from day one:** cheap,
    and they serve Goal 8.
*   **`KeyboardShortcuts`, `SMAppService`, `MenuBarExtra`, SwiftData
    autosave:** good use of existing packages and platform APIs.
*   **`HTTPClient` protocol for test stubbing:** fine. `URLProtocol` stubbing
    is the standard alternative, but the protocol is small.
*   **Open Library with Google Books fallback, ISBN checksum:** small, and
    they follow the decisions.
*   **`Library` as the only place data changes, stats calculated on the fly:**
    the right simple choices, with no early caching.

---

## Inventive Catalyst Review (REVIEW mode)

Most of the core trade-offs are real limits:
*   No paid account means no CloudKit.
*   A manual book has no ISBN or sourceID, so duplicates can't be detected.
*   A book with no chapter count gets no percent done.

Five places accept a cost the design doesn't have to pay.

### 1. Major: the "one copy" data risk is accepted because two separate needs are treated as one

*   **Affected Scope:** Storage ("The risk: one copy"), Alternative C,
    Non-Functional Requirements (Data safety).
*   **False Compromise:** The doc treats "the Mac is the only copy" as the
    price of skipping iCloud and file sync. Alternative C (`.md` copies) was
    rejected because edits to the copies would be overwritten. That only
    applies to copies you're meant to edit. A one-way backup the app never
    reads back has no overwrite trap. Losing your notes when the Mac dies
    isn't required by anything else in the design.
*   **Proposed Resolution:** Preliminary Action plus Beforehand Cushioning.
    Write a dated, read-only snapshot of all books, readings, and entries (JSON,
    or markdown with a "generated, do not edit" header) to a folder you pick
    once, for example in iCloud Drive. Do it on quit, or at most once a day.
    The app never reads it back, so there are no conflicts, no file watching,
    and no paid account. It's also a first version of the planned export.
*   **Secondary Liabilities:**
    *   It needs the `com.apple.security.files.user-selected.read-write`
        entitlement and a security-scoped bookmark that survives relaunch.
    *   Old snapshots need pruning.
    *   Some people will edit the snapshot files anyway.
    *   It adds a little to v1.

### 2. Major: required progress is enforced in two contradictory ways

*   **Affected Scope:** Required progress (`EntryExitGuard`, the quit path with
    `.terminateLater`), `AppRouter.navigate`, and panel commands.
*   **False Compromise:** The doc enforces required progress with a blocking
    sheet. That sheet also blocks quit, logout and restart, and commands run
    from the floating panel while another app is in front. But the same
    section admits entries without progress will exist anyway after a crash,
    and `BookStats` already skips them. So the design pays for blocking:
    *   the `terminateLater` handshake
    *   a sheet that may appear in a window behind other apps
    *   macOS possibly cancelling a logout

    And it still has to handle missing progress anyway.
*   **Proposed Resolution:** Blessing in Disguise plus Inversion. Make "needs
    progress" a normal entry state instead of an error.
    *   Keep the sheet when you leave from inside the app.
    *   When the system or another app makes you leave (quit, logout, a
        hotkey command while the window is behind), don't block. Mark the
        entry, and ask "Where did you stop last time?" the next time you
        touch that book.

    The crash path becomes the same code path, and `terminateLater` goes
    away.
*   **Secondary Liabilities:**
    *   Stats can be stale until the deferred prompt is answered.
    *   After a long gap you may not remember the page.
    *   The guard ends up with two policies, and each needs tests.

### 3. Nit: a failed cover download is permanent

*   **Affected Scope:** Book lookup (cover download), `downloadCover`, `Book`
    model.
*   **False Compromise:** If the one cover download fails, the book is saved
    without a cover. `Book` doesn't store the cover URL, so the app can't
    retry. A one-off network problem becomes permanent missing data.
*   **Proposed Resolution:** Self-Service. Add an optional `coverURL: String?`
    to `Book`, which is cheap to add in V1. When the app launches or a
    book's overview opens, quietly retry for books that have a URL but no
    image.
*   **Secondary Liabilities:**
    *   One more field.
    *   Background network calls, which the Privacy section should mention.
    *   It needs a retry limit.

### 4. Nit: chapter-tracked books give up the reading-time estimate without needing to

*   **Affected Scope:** Stats (estimated reading time), Alternative H.
*   **False Compromise:** When a chapter-tracked book has both `pageCount` and
    `chapterCount`, the estimate can be chapters advanced × (pageCount ÷
    chapterCount) × pace. It's already labeled as an estimate, so assuming
    an average chapter length fits.
*   **Proposed Resolution:** Dynamics. Pick the method based on the data
    available:
    *   pages directly
    *   chapters × average pages per chapter when both totals exist
    *   hidden otherwise
*   **Secondary Liabilities:**
    *   Less accurate for books with uneven chapters.
    *   One more branch in `BookStats`, and tests for it.

### 5. Nit: the multi-step lookup flow lives in a panel that resets when it loses focus

*   **Affected Scope:** Panel (hides when it loses focus), `CommandPanel.resignKey`,
    `CommandPanelController` (clears text on open), `AddBookFlowView`.
*   **False Compromise:** The panel is designed to be thrown away, but `add`
    has up to four steps. Checking the chapter count in another app is a
    natural thing to do, and doing it throws the flow away.
*   **Proposed Resolution:** Beforehand Cushioning. Keep the flow's state in
    `CommandPanelController`. Only clear it on reopen if nothing is in
    progress or the flow is stale. Otherwise reopening picks up where you
    left off.
*   **Secondary Liabilities:**
    *   More state in the controller.
    *   You might get an old flow back when you wanted to start fresh, so
        Esc has to clearly start over.

**Text inconsistency (not a false compromise):** "Empty or missing" says
`write`, `remember`, and `finish` show "No current read matches '…'". But
`remember` matches finished books too.

No other false compromises found. These hold up:
*   the SwiftData + CloudKit-ready model
*   the unit stored as a string
*   the per-book unit
*   the editor boundary
*   the router as the single navigation path
