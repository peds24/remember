# Stage 6: Comprehension Test

*   **Target:** [v1-core.md](../../v1-core.md)
*   **FeatureRange:** lines 1-632 · **DetailedRange:** lines 633-1326
*   **Reviewer:** egm-comprehension (no document standard, no background
    files)
*   **Date:** 2026-12-01

## What this proposes (FeatureRange, lines 1-632)

Remember is a personal macOS app for keeping private notes on books while you
read them. You add a book from a command bar (`add <title or ISBN>`). The app
searches Open Library first and falls back to Google Books. You can also add a
book by hand, and you choose whether to track it by pages or by chapters. You
then write session entries tied to that book, and each one records where you
stopped. `remember <book>` opens the newest entry, and `finish <book>` closes
the current reading and opens a review entry with a 1-5 rating. "Read again"
starts a new Reading with fresh stats.

The data model is Book → Reading → Entry. It's stored in a local SwiftData
store with no sync, but it follows CloudKit's rules so iCloud can be turned on
later without a migration. Progress is stored as a unit string plus a number,
which leaves room for comics. Stats are worked out per reading and never
stored: percent done, pages or chapters left, days since start, and an
estimated reading time based on a fixed pace. The main window has a sidebar and
binder tabs. Leaving a session entry that has text but no stopping point is
blocked by a sheet, and an empty one is deleted silently. The markdown editor
is out of scope: a plain `EntryEditor(text:prompt:)` view marks the boundary.
Nothing exists yet. The only existing material is the repo docs
(brainstorm.md, decisions.md, README, CONTRIBUTING, DEVLOG).

## How it will be built, per this document (DetailedRange, lines 633-1326)

The plan builds things in this order: a `RememberKit` Swift package
(Foundation and SwiftData only, also built for iOS to catch macOS-only APIs),
then the macOS app target, then docs.

RememberKit holds:
*   the three `@Model` types and string-backed enums with an `unknown` case
*   a versioned schema (`RememberSchemaV1`)
*   a container factory
*   a `@MainActor` `Library` service that owns all data changes
*   pure functions for progress validation, the exit guard, stats, command
    parsing, book matching, and ISBN checks
*   an `HTTPClient` protocol with Open Library and Google Books clients behind
    a `BookLookupService` that never throws

The app target holds:
*   `RememberApp` (main window not opened at launch, a menu bar icon,
    Settings)
*   an `AppDelegate` that keeps the app alive and handles quit, reopen, and
    the hotkey
*   an `@Observable` `AppRouter` that every navigation passes through, so the
    exit guard runs first
*   a non-activating `NSPanel` command bar with an add flow and a manual add
    form
*   the main window views
*   a placeholder `EntryEditor` set in Literata
*   the theme asset catalog, the bundled font, Info.plist, and sandbox plus
    network-client entitlements

Verification:
*   an xcodebuild build with no warnings
*   `swift test` against saved API fixtures
*   an iOS build of the package
*   the Xcode analyzer
*   at least one test per public function
*   13 manual checks mapped to the CUJs

## Findings

No Blockers. Both ranges were easy to paraphrase, and almost every
project-specific term is defined where it's used.

### 1. Major: the quit and leave flow uses router API and types the doc never defines

*   **Affected Scope:** DetailedRange, files 25 (`AppDelegate`), 26
    (`AppRouter`), 34 (`MainView`), 40 (`StoppedAtSheet`). Lines 985-1007,
    1090-1091, 1149-1150.
*   **Discrepancy:**
    *   `PendingExit` and `Destination` are named, but their cases and
        contents are never listed. Only `.book(id)` appears (line 1112). A
        reader has to guess whether `.entry`, `.newEntry`, `.windowClose`,
        and `.quit` exist.
    *   `router.resolvePendingExit(.saved(value))` / `(.deleted)` is called
        from file 40 but isn't in file 26's API list.
    *   The handoff isn't described. The doc says `applicationShouldTerminate`
        "asks the router for the exit guard ... then calls
        `reply(toApplicationShouldTerminate:)`", but not how the delegate
        learns the sheet was resolved: a callback, a continuation, or
        watching `pendingExit`.
    *   It doesn't say what happens once leaving is allowed after the sheet.
        In particular, does a pending command-bar command still run?

    This is the most stateful part of the design, and a new implementer would
    have to invent the contract.

### 2. Nit: the empty-match message is wrong for `remember`

*   **Affected Scope:** "Empty or missing" (lines 326-328), file 29 (line
    1040).
*   **Discrepancy:** "No current read matches '…'" is described for `write`,
    `remember`, and `finish`. But line 303 and the command table say
    `remember` matches all books, finished ones included. Either `remember`
    needs its own wording ("No book matches"), or the line should leave
    `remember` out.

### 3. Nit: Literata is both out of scope and specified

*   **Affected Scope:** Non-Goals (lines 84-86) vs. Editor boundary (line
    462), files 43, 47, 48.
*   **Discrepancy:** Non-Goals puts "Literata typography" in the separate
    editor design. The core then sets the plain editor in Literata, bundles
    the font, and specifies 17 pt, 1.5 line spacing, and a 680 pt width. It's
    unclear which typography belongs to which doc. Literata is also first
    mentioned at line 84 but not explained until line 649.

### 4. Nit: "Tab-to-keep" and "the editor spike" are used before they're explained

*   **Affected Scope:** Overview (line 20, "the editor spike"), Non-Goals
    (line 85, "faded prompts, and Tab-to-keep"), Future Improvements (lines
    621-622).
*   **Discrepancy:** "Tab-to-keep" is never explained. "The editor spike" only
    becomes clear at lines 587 and 637 ("a throwaway test" of hiding markdown
    while typing). A short definition where each first appears would fix it.

### 5. Nit: the stats bar's position depends on knowing Ulysses

*   **Affected Scope:** Stats bar (line 419, "Sits where Ulysses shows word
    count").
*   **Discrepancy:** Ulysses isn't introduced, and the placement is only given
    by comparison. Something like "at the bottom of the entry view, below the
    footer" is enough. File 37 suggests it sits under the footer.

### 6. Nit: which reading's stats show on an old entry?

*   **Affected Scope:** Stats bar (lines 419-420) vs. file 39 (line 1138).
*   **Discrepancy:** The FeatureRange says the stats are for the selected book
    (its open or newest reading). File 39 says "for the shown reading". These
    differ when you step back to a 1st-read entry while a 2nd read is open.

### 7. Nit: the stats signatures don't match

*   **Affected Scope:** Stats (lines 371-372) vs. file 11 (line 806).
*   **Discrepancy:** `(Book, Reading, [Entry], pace, today)` vs.
    `make(book:reading:pace:today:calendar:)`. The second has no entries and
    adds a calendar. A reader checking one against the other will stop and
    wonder which is meant.

### 8. Nit: the manual add form fields differ

*   **Affected Scope:** Book lookup "Add by hand" (lines 356-360) vs. command
    table (line 316) and file 31.
*   **Discrepancy:** The Book lookup list leaves out the chapter count field,
    but the command table and file 31 include it.

### 9. Nit: when the book leaves the tabs after `finish`

*   **Affected Scope:** CUJ 4 (lines 151-153).
*   **Discrepancy:** "When I'm done, the book leaves the current-reads tabs"
    suggests it happens after the review is written. The command table and
    `Library.finish` set `finishedAt` right away, so it leaves the tabs as
    soon as `finish` runs.

### 10. Nit: "day 12" vs. days since start

*   **Affected Scope:** Stats "Days since started" (line 383) vs. the file 39
    example "day 12".
*   **Discrepancy:** "Day N" counts from 1, but "calendar days from
    `startedAt`" gives 0 on the start date. Pick one.

### 11. Nit: doc changes depend on files the doc doesn't quote

*   **Affected Scope:** Files 50-52 (README, CONTRIBUTING, DEVLOG).
*   **Discrepancy:** These depend on the current contents of those files: the
    "Building from source" placeholder, "Pull requests" step 3, and "Code
    style". "In Pedro's voice" names a person the doc elsewhere calls
    "pedrosh". This is fine for an internal plan, but a fresh reader can't
    check it without opening the files.
