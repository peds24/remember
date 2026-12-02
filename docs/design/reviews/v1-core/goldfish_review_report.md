# Goldfish Annotated Review Report

**Status: resolved** (2026-12-01)

*   Decisions: **E1 → B** (default ⌃⌥R), **E2 → B** (an alert with Show in
    Finder), **E3 → B** (the sheet has Cancel).
*   Every PROPOSE FIX item was applied ("auto accept"), including the
    one-line Nits.
*   Four compile-level Nits were declined, to be checked while building:
    the `CFURL` cast, Return vs. `.onKeyPress`, `@FocusState`, and the
    by-ID `@Query` in `init`. The `CFURL` cast and the by-ID `@Query` ended
    up written into the plan anyway.

**Target:** `docs/design/v1-core.md` (lines 911-2134, DetailedRange)
**Source:** [implementation_readiness_report.md](./implementation_readiness_report.md) (Stage 9, round 2)
**Earlier resolution:** [goldfish_review_report.stage7.md](./goldfish_review_report.stage7.md)

Summary:
*   **Need your call:** E1, E2, E3.
*   **PROPOSE FIX:** N1-N19, plus the Nits that cost one line.
*   **DECLINE (verify while building):** the compile-level Nits the compiler
    or step 1's tests will catch at once.
*   **CONTEST / ESCALATE:** none.

## Prioritized Findings & AI Suggestions

### [E1] [`egm-codebase-details`] - Severity: Major · needs your call
*   **Affected Scope:** file 27 (Shortcuts), checks 1 and 12, and
    [decisions: The hotkey can be changed](../../decisions.md#the-hotkey-can-be-changed)
*   **Discrepancy Description:** ⌃⌥Space is also macOS's "Select next source
    in Input menu" shortcut. It's often enabled on Macs with more than one
    keyboard input.
*   ***AI Suggestion:*** PROPOSE FIX (needs a decision)
*   ***Options:***
    *   **A. Keep ⌃⌥Space.** The README and the empty state say to turn off
        System Settings → Keyboard → Keyboard Shortcuts → Input Sources if
        it clashes.
    *   **B. Change the default to ⌃⌥R** ("R" for Remember). It's rarely
        bound, and it's one hand.
    *   **C. Change the default to ⌘⇧Space.** It's unbound on a stock Mac,
        but some apps use it.
*   ***Proposed Edit:*** Update file 27, the README, the empty-state example,
    checks 1 and 12, and the decisions entry.

### [E2] [`egm-implementation-readiness`, `egm-codebase-details`] - Severity: Major · needs your call
*   **Affected Scope:** file 5 (ModelContainerFactory), file 24
    (AppServices), and the Risks table
*   **Discrepancy Description:** The plan doesn't say what happens when the
    store fails to open.
*   ***AI Suggestion:*** PROPOSE FIX (needs a decision)
*   ***Options:***
    *   **A. Alert and quit.** "Remember couldn't open your notes" with the
        store path, and a Quit button. The file is left untouched.
    *   **B. Alert with Show in Finder.** Same as A, plus "Show in Finder",
        which reveals the store so you can restore it from Time Machine.

    Either way, the app never deletes the store or creates a new empty one.
*   ***Proposed Edit:*** `AppServices` builds the container in a
    `static func load() -> Result`. `AppDelegate` shows the `NSAlert` before
    any scene opens, then calls `NSApp.terminate`. The Risks row and the
    decisions entry are updated to match.

### [E3] [`egm-implementation-readiness`, `egm-codebase-details`] - Severity: Major · needs your call
*   **Affected Scope:** file 19 (Navigator), file 31 (MainView), file 39
    (StoppedAtSheet)
*   **Discrepancy Description:** The sheet has no cancel path. Dismissing it
    some other way leaves a pending quit unanswered.
*   ***AI Suggestion:*** PROPOSE FIX (needs a decision)
*   ***Options:***
    *   **A. Not dismissable.** `.interactiveDismissDisabled()`, and Esc does
        nothing. Save or Delete are the only ways out.
    *   **B. Add Cancel.**
        *   You stay on the entry with no change.
        *   A pending command is dropped.
        *   A pending quit is cancelled (`replyToTerminate(false)`).
        *   This is closest to normal Mac behaviour, where ⌘Q → Cancel keeps
            the app open.
*   ***Proposed Edit:*** For A, `.interactiveDismissDisabled()` plus a note.
    For B, add `cancelPendingExit()`, change `replyToTerminate(_ ok: Bool)`,
    add a Cancel button, and add `NavigatorTests` cases. Either way, the
    sheet binds through a read-only
    `Binding(get: { navigator.pendingExit }, set: { _ in })`, and
    `PendingExit` gets a stored `id: UUID` and `Identifiable`.

### [N1, N2, N16] Build steps - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:*** Restructure the steps around what each one can
    actually run:
    *   **Step 4 (shell):**
        *   `AppServices` holds only `container`, `library`, `navigator`,
            and `lookup`.
        *   `MainView` is created here as file 31, showing only the empty
            state and the sheet.
        *   Done when: builds with no warnings, plus check 16 (relaunch keeps
            data, using a book inserted through a step 4 "Debug → Add Sample
            Book" menu command).
    *   **Step 5 (main window):**
        *   Adds a `CommandMenu("Debug")` to `RememberApp` (file 26, Modify
            in step 5), compiled only `#if DEBUG`.
        *   Its items: "Add Book…" (`select(.add(query: "project hail
            mary"))`), "Write in Selected Book", "Finish Selected Book".
        *   The overview also gets a "Finish" button for current reads,
            which is a real feature, not debug.
        *   Done when: checks 3, 4, 5, 13, 14, and 15, rewritten to use the
            Debug menu or the overview.
    *   **Step 6 (command bar):**
        *   Adds `commandRunner` and `panelController` to `AppServices`
            (file 24, Modify).
        *   Removes the Debug menu from `RememberApp`.
        *   Done when: checks 1, 2, 6, 7, 8, 9, 10, 11, 12, and 17.
    *   **Test files:** file 21 stops being a separate "Create". The cases
        move into the files that create each test file (12, 17, 19, and
        20).

### [N3] Navigator host - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:*** File 24 sets `navigator.host = self` as the last
    line of `AppServices.init`.

### [N4] Environment injection - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   Inject only `navigator` (already `@Observable`) through
        `.environment`.
    *   Pass `services` itself through a custom `EnvironmentKey` (`\.services`),
        and views read `services.library` and `services.lookup`.
    *   `CommandPanelController(services:)` creates `CommandBarView` with
        `.environment(\.services, services)` and
        `.environment(services.navigator)`, and creates the panel lazily on
        the first `show()`.
    *   `CommandRunner(services:)` holds `unowned let services`.

### [N5] Sheet binding - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX. This one is covered under E3.

### [N6] A second exit while pending - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   If `pendingExit` is already set, `requestExit` returns `.blocked`
        and keeps the existing reason, so the new request is dropped.
    *   A second `.quit` while a `.quit` is pending also returns `.blocked`.
        `AppDelegate` returns `.terminateLater`, and the single reply comes
        later.
    *   Add a `NavigatorTests` case for this.

### [N7] Login launch timing - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   Read the Apple event at the top of `applicationDidFinishLaunching`.
    *   Step 6 logs the value with `os_log` once, as part of check 17.
    *   If it's still nil on the target macOS, the accepted fallback stays
        (the bar shows at login).

### [N8] Settings menu item - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:*** `Button("Settings…") { NSApp.activate();
    openSettings() }` with `@Environment(\.openSettings)` inside the
    `MenuBarExtra` content.

### [N9] Duplicate normalization - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   Normalize in this order: lowercase, then `folding(options:
        .diacriticInsensitive, locale: nil)`, then replace each character
        that isn't a letter or number with a space, then collapse runs of
        whitespace, then trim.
    *   The test vector stays the same, and it now passes.

### [N10, N11, N12] Test hooks, stub, and fixtures - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   **Stub:**
        *   `StubHTTPClient` moves to
            `Tests/RememberKitTests/Support/StubHTTPClient.swift`.
        *   It's an `actor` that conforms to `HTTPClient`.
        *   It matches on host + path + the set of decoded query items, in
            any order.
        *   Each URL maps to one of: `.fixture(name)`,
            `.error(LookupError)`, or `.delay(Duration, then:)`.
        *   An unknown URL throws `LookupError.network`.
        *   It records every call in `calls: [URL]`.
    *   **`LookupError`** is declared in file 13, with these cases:
        *   `.badStatus(Int)`
        *   `.network`
        *   `.decoding`
        *   `.timedOut`
    *   **Deadlines:** `BookLookupService.init(openLibrary:googleBooks:
        providerDeadline: Duration = .seconds(8), coverDeadline: Duration =
        .seconds(5))`. It's a `final class`.
    *   **`BookStats`:** file 18 declares `static func formatEstimate(minutes:
        Int) -> String?`.
    *   **Open Library work fallback:**
        *   Edition `authors` are decoded as `[{key}]`, and work `authors` as
            `[{author: {key}}]`.
        *   Author URLs are `https://openlibrary.org` + key + `.json`.
    *   **New fixtures:**
        *   `ol-work-project-hail-mary.json`
        *   `ol-edition-no-authors.json`, a recorded edition with no
            `authors`, for the work fallback test
        *   The author fixture is named `ol-author-andy-weir.json`.
    *   `gb-empty.json` is re-recorded with `&maxResults=10`.

### [N13] AddBookFlow transitions - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   `AddBookFlow` stores `results`, `previous: Destination` (passed in
        by the view from `navigator.selection` before it switches to
        `.add`), and `manualDraft`.
    *   `cancel()` → `.done(previous)`. Esc on the add screen calls it.
    *   `back()` targets:

        | From | Goes to |
        | --- | --- |
        | `.duplicate` from results | `.results` |
        | `.duplicate` from the manual form | `.manualForm` |
        | `.chooseUnit` from a result | `.results` |
        | `.chooseUnit` from the manual form | `.manualForm` |
        | `.manualForm` | `.results` |

    *   `submitManual(title:author:pageCount:)` → duplicate check →
        `.chooseUnit`, so the manual path asks for the unit in the same step
        as results do. The "pages or chapters" field comes out of the manual
        form in the Technical Plan.
    *   `AddBookView` gets `.id(query)` in `MainView`, and builds the flow in
        `.task(id: query)`.

### [N14] Coverage - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   Add cases with literal values for:
        *   `allBooks`, `book(id:)`, `entry(id:)`, and `save`
        *   `displayParts`
        *   `back`, `openManualForm`, and `cancel`
        *   the `undoFinish` happy path, and `stopReading` with no open
            reading
        *   the `BookLookupService` ISBN path
        *   a Google result that only has an ISBN-10
    *   Fill in the missing values:
        *   "day 12" for the fixed dates
        *   the covers URL prefix
        *   the Google field values from the fixture
        *   the reread numbers (a 2nd reading with entries 0 → 50 gives
            page 50, 15%, 75 min)
    *   The coverage rule is narrowed to "every public method", with
        computed properties exempt.

### [N15] Asset symbol clashes - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:*** Rename the sets so they can't collide:
    *   `AccentColor` is the only accent (`Color.accentColor` / `.tint`).
    *   The others get a `Remember` prefix: `RememberBackground`,
        `RememberText`, `RememberSecondaryText`, `RememberSidebar`,
        `RememberTab`, and `RememberTabSelected`.

    The Themes section is updated to match.

### [N17, N18] Self-contradicting rules - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   **`select`:** "`select` skips the guard. It may only be called when
        the current selection isn't an entry, or right after the selected
        entry was deleted."
    *   **`Library`:** "`Library` makes every change except typing in an
        entry's body. The editor binds `entry.body` directly, and
        `Library.save()` runs on leave and on quit." Same in CONTRIBUTING.

### [N19] Manual check preconditions - Severity: Major
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   **Setup:** checks 4 and 14 start with "Edit book → 320 pages". Check
        4 needs two books added.
    *   **Expected strings:** "starts with 'page 142 · 44%'".
    *   **Check 17:** "Settings shows 'Enabled', or the approval note and its
        button."

### Nits
| Suggestion | Items |
| --- | --- |
| PROPOSE FIX (one line each) | **Swift and types:**<br>• computed `static var` in `VersionedSchema`<br>• `public` on the RememberKit API<br>• name the `Observation` import<br>• give each loose type a home file<br>**SwiftUI:**<br>• `navigate(to:)` the current destination does nothing<br>• one `minutesPerPage` key constant, defaulting to `ReadingPace.defaultMinutesPerPage`<br>**API edges:**<br>• Google `items` is optional<br>• skip Open Library cover IDs ≤ 0<br>• singular "1 page"<br>**Logic:**<br>• clamp `remaining` at 0<br>• `finished` tie order: then by title<br>• Enter does nothing for an empty `add` query or with no matches<br>• a cleared footer field clears nothing (the value stays)<br>• `try?` in New entry → show the error in the footer<br>**Repo:**<br>• commit `Package.resolved` via an XcodeGen `options.` setting, or a note<br>• README fixes for the "symbols stay hidden" claim and the badge<br>**Wording:**<br>• the style wording fixes<br>• one placeholder notation (`<n>`, `<unit>`, `<title>`)<br>• mark the `MenuBarLabel` timing and the window-ID prefix as assumptions that checks 1 and 11 confirm |
| DECLINE (verify while building) | • `CFURL` cast<br>• `.onSubmit` vs. `.onKeyPress` for Return<br>• `@FocusState` details<br>• building a by-ID `@Query` in `init`<br><br>The compiler or the first run surfaces these at once. Spelling them out in the doc costs more review rounds than it saves. |
