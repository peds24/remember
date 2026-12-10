# Development Log

A running record of each session and why things were built the way they were. Plain language, oldest first.

---

## How to Read This

- **Sessions** are dated entries: what changed, what got decided, what came up.
- **Design Decisions** cover the trade-offs, meaning what else was on the table and why it lost.
- **Architecture state** is a quick snapshot of where things stand after each session.

The product decisions themselves live in `docs/design/decisions.md`. This log is about the build.

---

## Sessions

### 2026-12-01: Project setup

**What happened:**
- Started the repo. Copied the original brainstorm and its screenshots from my vault into `docs/design/`.
- Wrote down the first round of decisions in `docs/design/decisions.md`.
- Added `CLAUDE.md` with how we work, how decisions get written down, and the stack.
- Picked EGM for design docs and reviews, writing to `docs/design/`.

**Design Decisions:**

*Why SwiftData + iCloud over plain markdown files?*
Files would have let me open my notes in Obsidian, but then I'd have to handle syncing and outside edits myself. I care more about my phone just working later. An export can cover the "get my notes out" part.

*Why no reading timer?*
I'd forget to start it. Entering where I stopped when I finish an entry is enough, and time can be estimated from pages read.

*Why push comics to later?*
Issues and collected editions track progress differently than pages. Getting books right first, and keeping the data setup open to comics, is less work than designing both at once.

**Architecture state after this session:**
```
No code yet.
docs/design/brainstorm.md    original idea + screenshots
docs/design/decisions.md     decisions so far + open questions
Next: EGM design draft -> review -> editor test -> Xcode project
```

### 2026-12-01: Public repo, license, contributor setup

**What happened:**
- Linked the repo to github.com/peds24/remember and pushed.
- Added `LICENSE` (GPL-3.0), a real `README.md`, `CONTRIBUTING.md`, and issue/PR templates in `.github/`.
- Logged the license and Homebrew calls in `docs/design/decisions.md`.

**Design Decisions:**

*Why GPL-3.0 and not MIT?*
The goal is open to contributors, but nobody gets to take it closed. MIT allows exactly that. GPL keeps every distributed fork open. A noncommercial license would be stricter, but it isn't OSI open source and scares off contributors.

*Why say the name and icon aren't covered?*
A license only covers code. The name is what actually tells people which one is the real Remember, so the README asks forks to rename.

*Why blank issues are turned off?*
The two templates (bug, idea) push people to explain the problem and how it fits the app. That makes it easier to say no to out-of-scope stuff without a long back and forth.

**Architecture state after this session:**
```
No code yet.
Repo: LICENSE, README, CONTRIBUTING, .github/ templates, docs/design/, DEVLOG
Distribution plan: Homebrew cask in peds24/tap (needs signing decision)
```

### 2026-12-01: v1 core design doc

**What happened:**
- Wrote the first EGM design doc, `docs/design/v1-core.md`. It covers data, the command bar, book lookup, navigation, stats, storage, and themes. The editor gets its own doc after the throwaway test.
- Made a bunch of calls along the way, all in `docs/design/decisions.md`: command bar works from anywhere, progress is two plain fields, pages vs chapters is per book, no iCloud for now, hotkey can be changed, Dock plus menu bar icon, add by hand, every session entry needs a stopping point, rereads, launch shows the bar, and tabs open a book overview.
- Updated `README.md` and `CLAUDE.md` so they don't say iCloud anymore.

**Design Decisions:**

*Why drop iCloud?*
It needs the $99/yr Apple account just to set up. Local SwiftData keeps the plan the same, and the models still follow CloudKit's rules, so sync is a config switch later. The catch is my Mac is the only copy until export exists.

*Why not plain .md files after all?*
It came back up once iCloud was gone, since a folder in iCloud Drive would sync for free. Still too much: file watching, outside edits, and iCloud's conflict copies, all for something I can get later with export.

*Why a Reading model?*
Rereads need their own start date, stats, and rating without losing the first read's notes. A reading sits between the book and its entries, so each time through starts from zero.

*Why does every data change go through one `Library` type?*
Views stay dumb, the rules (one open reading, progress checks, duplicates) live in one place, and the iOS app can reuse it.

**Architecture state after this session:**
```
No code yet.
docs/design/v1-core.md   v1 core design (status: Proposed), 53 files planned
Planned: Packages/RememberKit (models, Library, lookup, stats, commands)
         Remember.xcodeproj (SwiftUI + NSPanel command bar, KeyboardShortcuts)
Next: /egm:egm-review on v1-core.md -> editor spike -> build steps 1-8
```

### 2026-12-01: EGM review of the v1 core design

**What happened:**
- Ran `/egm:egm-review` on `docs/design/v1-core.md`, all five stages. Reports are in `docs/design/` (zoom out, comprehension, critic, intermediate zoom out, implementation readiness, plus `goldfish_review_report.md` for what got fixed).
- Stage 7 fixes went in: a Risks table, duplicate matching that actually works across lookup paths, a real lookup timeout budget, the exit guard running before commands touch data, consistent sync wording, two new user journeys.
- New calls from the review, all in `decisions.md`: no App Sandbox for now, edit a book's info, undo finish / stop reading / delete, a quiet launch at login, logout isn't blocked.
- Stage 9 says the implementation plan isn't ready to build yet. 22 open findings, and four calls still to make (Xcode project setup, how views refresh, testing the router, where `add` runs).

**Design Decisions:**

*Why drop the sandbox?*
Without the paid Apple account each build is signed with a throwaway identity, and a sandboxed app's data folder is tied to whichever build made it. A brew update could get locked out of the only copy of my notes. The sandbox only matters for the App Store.

*Why stop the review with findings still open?*
The design itself held up. What's left is wiring and test detail in the implementation plan, which is easier to settle together with the four open calls.

- Made the four open calls afterward: XcodeGen for the project, screens use `@Query`, the "where did you stop" logic moves into RememberKit, and adding a book happens in the main window. Then the implementation plan got rewritten to fix the Stage 9 findings.

- Re-ran Stage 9. Round 2 found the build steps still leaned on later steps, a quit that could hang, and tests that didn't match the code they test. Fixed all of it, plus three new calls: default hotkey is now ⌃⌥R (⌃⌥Space is a macOS shortcut), a broken database shows an alert with Show in Finder, and the "where did you stop" sheet has a Cancel.

*Why move the routing logic into RememberKit?*
It's the trickiest state in the app, and in the app target it could only be checked by hand. In the package it gets real tests.

**Architecture state after this session:**
```
No code yet.
docs/design/v1-core.md   two Stage 9 rounds done, all findings applied
Next: editor spike -> build step 1
```

### 2026-12-02: Editor spike

**What happened:**
- Built the throwaway editor test on its own branch (`spike/editor`, never merged). It's a native Mac text view with TextKit 2 inside SwiftUI. The text stays plain markdown, and only the look changes: the symbols get a tiny invisible font, and the rest gets Literata styles.
- It covers headings, bold, italic, code, strikethrough, quotes, lists, links, the faded prompts with Tab to keep, and undo. There's a `--selftest` mode that checks all of it and draws PNGs.
- Tried it. It feels good. Made three calls (in `decisions.md`): symbols show at the cursor, keep a "show markdown" button, and make the text tighter.

**Design Decisions:**

*Why native instead of a web editor?*
Literata, the cursor, and undo all behave like a real Mac app, and there's no second tech stack. The worry was the cursor getting stuck on hidden symbols. A small rule that skips over them handled it, and it felt fine by hand.

*Why do blank lines get drawn tiny?*
In markdown a blank line just means "new paragraph". Drawing it full height is what made the first version feel spread out.

**Notes for the editor design:**
- Restyling the whole entry on every key is fine up to about 1,500 words (7 ms). At 6,000 words it's 27 ms, so the real editor should only restyle the paragraph being edited.
- `2*3*4` italicizes the 3, the same as GitHub. Need to decide if that's OK.
- List markers stay as `-`. Nothing draws bullets yet.

**Architecture state after this session:**
```
No app code yet.
spike/editor branch: Spikes/EditorSpike (throwaway, self-test passes)
Next: editor design doc (EGM) -> build step 1
```

### 2026-12-02: Editor design doc

**What happened:**
- Wrote `docs/design/editor.md` with EGM, using what the spike taught.
- Made seven calls along the way, all in `decisions.md`:
  - only five kinds of markdown
  - our own simple rules instead of a markdown library
  - "show markdown" shows every symbol in place
  - the editor owns its prompts
  - stars work like GitHub
  - list dashes stay as dashes
  - ⌘B and ⌘I work

**Design Decisions:**

*Why split the editor into kit rules and a Mac view?*
All the "what's markdown, what's hidden, where can the caret go" logic is plain Swift in RememberKit with tests. The iPhone editor later only needs its own text view.

- Ran the full EGM review on it (consolidated mode). There were 2 blockers: the caret rule from the spike would skip a letter, and undo could leak between entries. The fix for both was to delete things: the caret rule and the paragraph cache are gone, and each entry gets its own editor view. Two more calls: prompts only show at the end of an entry, and show markdown stays on.

- Re-ran Stage 9. My rewrite had dropped the real undo fix (the view needs its own undo manager, not just its own view), and had a couple of re-entrancy bugs. Fixed those. Also decided: Writing Tools stay on, and entries open scrolled to the end.

*Why only restyle the paragraph being edited?*
The spike restyled the whole entry on every key, which hit 27 ms on long entries. Doing one paragraph keeps it under a couple of ms no matter how long the entry is.

**Architecture state after this session:**
```
No app code yet.
docs/design/v1-core.md   app design (reviewed)
docs/design/editor.md    editor design, reviewed (5 stages + Stage 9 re-run), fixes applied
Next: build v1-core step 1 (editor plan runs after v1-core step 6)
```

### 2026-12-02: Build step 1, RememberKit core

**What happened:**
- Started the code. `Packages/RememberKit` now has the data models (book, reading, entry), the local store, ISBN handling, stopping-point checks, and `Library`, which makes every data change.
- Built test-first: 52 tests, all passing, no warnings. A fresh reviewer read the whole branch and called it ready to merge.
- Branch `build/step1-rememberkit-core`.

**Design Decisions:**

*Why are the models nested in a "V1" schema?*
So when comics (or anything else) change the data later, there's a clean version to migrate from instead of guessing.

*Why does every Library change save right away?*
My Mac is the only copy of my notes. Saving after every change means a crash loses as little as possible.

**Open for later:**
- If I re-add a book I *stopped* (not finished), the duplicate check still calls it "finished". Needs a call before the add screen gets built in step 3.

**Architecture state after this session:**
```
Packages/RememberKit
  Models/      RememberSchemaV1 (Book, Reading, Entry), helpers, stored enums
  Persistence/ ModelContainerFactory (~/Library/Application Support/Remember/Remember.store)
  Lookup/      ISBN, BookCandidate
  Entries/     ProgressValidator
  Library/     Library, LibraryError, LibraryOrdering
Tests: 52 (Values, ISBN, ProgressValidator, LibraryError, Library)
Next: step 2, book lookup (Open Library + Google Books)
```

### 2026-12-04: Build step 2, book lookup

**What happened:**
- Added the lookup side of RememberKit: an HTTP client, an Open Library client, a Google Books client, and `BookLookupService`, which tries Open Library first and falls back to Google.
- Typing an ISBN (10 or 13, hyphens fine) looks up that exact edition. Anything else is a title search.
- Recorded real Open Library responses as test fixtures. Tests went from 52 to 80, all passing.
- A review caught three things I fixed: a "+" in a title (like "C++") was being sent as a space, a provider saying 0 pages would have made saving fail, and a cancelled search would still go on to ask Google.
- Ran it once against the real Open Library: title search, ISBN lookup, and the cover download all worked.

**Design Decisions:**

*Why are the Google Books fixtures hand-written?*
Google's keyless API answered 429 (daily quota used up) to every request today, even plain ones. So I wrote the four Google fixtures by hand in the shape their docs give, and each file says so in a `_note` field. They should get re-recorded once the quota resets. It's also a reminder that the Google fallback won't always be there. Open Library has to carry most lookups.

*Why does every provider get its own deadline?*
If Open Library hangs, I don't want to sit there. It gets 8 seconds, then Google gets its own 8. Covers get 5. Anything that fails or runs out of time just falls through to the next option, and the lookup never throws, so the add screen only has to handle "found" or "nothing".

*Why does a failed author fetch still return the book?*
The ISBN path needs extra requests for author names. If one fails, I'd rather get the book with a blank author and fix it in Edit book than get nothing.

**Architecture state after this session:**
```
Packages/RememberKit
  Models/      RememberSchemaV1 (Book, Reading, Entry), helpers, stored enums
  Persistence/ ModelContainerFactory (~/Library/Application Support/Remember/Remember.store)
  Lookup/      ISBN, BookCandidate, HTTPClient, OpenLibraryClient, GoogleBooksClient, BookLookupService
  Entries/     ProgressValidator
  Library/     Library, LibraryError, LibraryOrdering
Tests: 80 (+ OpenLibraryClient, GoogleBooksClient, BookLookupService, with a stub HTTP client and fixtures)
Next: step 3, logic (stats, command parsing, entry exit guard, navigator, add-book flow)
```

<!-- TEMPLATE: copy this block to start a new session entry

### YYYY-MM-DD: Session Title

**What happened:**
-

**Design Decisions:**

*Decision title?*
Why this choice was made.

**Architecture state after this session:**
```
Snapshot.
```

-->

### 2026-12-04: Comics design, and build step CA (comics data and lookup)

**What happened:**
- Wrote the comics design (`docs/design/comics.md`) and ran it through two EGM reviews. Every call I made is in decisions.md.
- Built step CA, the RememberKit side of comics: the new values (issue unit, mark entries, Metron source, book format), the series fields on `Book`, `IssueList`, UPC checking, the Keychain credential store, the Metron client, and `LookupService`, which replaces `BookLookupService`.
- Tests went from 80 to 127, all passing.
- The final review caught one real problem, which I fixed: the issue list followed Metron's "next page" links anywhere, sending my login along. Now it only follows them on metron.cloud over https, and stops if a page repeats.

**Design Decisions:**

*Why aren't the Metron test files real recordings?*
Metron needs a login for every request, and mine wasn't set up here. So the Metron fixtures are written by hand in the shape Metron's API uses, with made-up IDs and a made-up barcode, and each one says so in a `_note` field. Same as the Google ones. They should get re-recorded with my login, and a new test makes sure no fixture ever has my login or key in it.

*Why work out an issue's place in the series instead of saving it?*
Metron's issue list can change. If entries saved their position, every refresh would have to rewrite my old notes. Saving the issue's label and Metron ID, and looking up its place when it's needed, means a refresh never touches them.

*Why keep dates as plain "2026-12-10" strings?*
So a time zone can't make an issue look like it came out a day early. Today's date is turned into the same kind of string in my time zone, and they're compared as text.

**Architecture state after this session:**
```
Packages/RememberKit
  Models/      RememberSchemaV1 (Book with format/series fields, Reading, Entry with issue label/ID), helpers (currentStop, navigableEntries), stored enums (+ BookFormat)
  Persistence/ ModelContainerFactory
  Lookup/      ISBN, BookCandidate, HTTPClient (headers), OpenLibraryClient, GoogleBooksClient (key), MetronClient, ComicCandidates, LookupService
  Comics/      IssueList, UPC
  Credentials/ CredentialStore (Keychain + in-memory)
  Entries/     ProgressValidator
  Library/     Library, LibraryError, LibraryOrdering
Tests: 127
Next: step CB with v1-core step 3 (Library series/marks, NextIssueCheck, IssueListRefresher, stats, navigation, commands, add flow)
```

### 2026-12-07: Build step 3 with comics step CB (the logic)

**What happened:**
- Merged step 2 (#3) and comics CA (#2) into main.
- Built the RememberKit logic layer with comics in it from the start:
  - `Library` now has series, marks, issues, resume, and series duplicates.
  - `NextIssueCheck` and `IssueListRefresher`.
  - `BookStats` and `ReadingPace`.
  - `EntryExitGuard` and `Navigator`, with "Which issue?" for series.
  - `CommandParser` and `BookMatcher`, with `mark`.
  - `AddBookFlow`, covering books, collected editions, series, and single issues.
- Tests went from 127 to 268, all passing. RememberKit also builds for the iOS Simulator.
- The final review caught five real problems, and each one is fixed with a test:
  - Deleting a blank entry on the way out could leave the window pointing at that deleted entry.
  - A second ⌘Q while the "Where did you stop?" sheet was up couldn't be told apart from the first, so the quit could hang.
  - The add flow could still save after I cancelled, or save a series twice on a double-click.
  - The issue list refresh could write to a series I'd just deleted.
  - A barcode with exactly one issue got added without me picking it.

**Design Decisions:**

*Why doesn't a single-issue barcode go straight to "Write about #N now?"*
I tried that first. It skips the step where I confirm it's the right comic, and the comics design says I confirm. Now a barcode always shows its results, even when there's only one.

*Why does the add flow check its state after every request?*
Cancel and Back happen right away, but a lookup or a cover can still come back later. Each step checks that it's still the step being saved before it writes anything, so a cancelled add never shows up in the library.

**Architecture state after this session:**
```
Packages/RememberKit
  Models/      RememberSchemaV1, helpers (currentStop, navigableEntries), stored enums
  Persistence/ ModelContainerFactory
  Lookup/      ISBN, BookCandidate, HTTPClient, OpenLibraryClient, GoogleBooksClient, MetronClient, ComicCandidates, LookupService
  Comics/      IssueList, UPC, NextIssueCheck, IssueListRefresher
  Credentials/ CredentialStore
  Entries/     ProgressValidator
  Library/     Library (+ series, marks, issues, resume), LibraryError, LibraryOrdering
  Stats/       BookStats, ReadingPace
  Navigation/  EntryExitGuard, Navigator
  Commands/    Command, CommandParser, BookMatcher (+ mark)
  Adding/      AddBookFlow
Tests: 268
Next: v1-core step 4 (app shell) with comics step CC
Open: where a typed issue that isn't in an old saved list goes (Pedro's call)
```

### 2026-12-07: Build step 4 (the app shell) with comics C18-C19

**What happened:**
- Added `project.yml`. XcodeGen makes `Remember.xcodeproj` from it, and the project and the generated Info.plist are gitignored.
- The app lives in the menu bar (book icon), opens an empty main window, and shows "Remember couldn't open your notes" if the store won't open, without touching the file.
- Settings has General (the command bar shortcut, reading pace, open at login) and Accounts (my Google key and Metron login, saved in the Keychain, each with a Check button).
- Literata 3.103 from googlefonts/literata, with its OFL.txt. KeyboardShortcuts 3.1.0. Color sets and a generated app icon (white book on blue).
- Builds with no warnings and passes the analyzer. The review found one real problem: a key still in its field was lost if I quit or closed Settings. Now it saves then too.

**Design Decisions:**

*Why KeyboardShortcuts 3.1.0 and not 2.x like the plan says?*
3.0 fixes a crash in release builds made with Swift 6.3 or newer, and this Mac has Swift 6.4. Going back is a one-line change if it ever matters.

**Architecture state after this session:**
```
Remember/ (app, built from project.yml)
  App/         RememberApp (main window, Settings, menu bar), AppDelegate, AppServices, Shortcuts
  Settings/    SettingsView (General), AccountsSettingsView
  MainWindow/  MainView (empty state for now)
  Theme/       Font+Literata
  Resources/   Assets (colors, icon), Literata fonts, OFL.txt
Packages/RememberKit: unchanged since step 3, 268 tests
Next: step 5 (main window) with comics C20-C24
To check by hand: 16 (no prompt after a rebuild), 18 (broken store alert), M1 (Metron login survives a relaunch)
```

### 2026-12-07: Build step 5 (the main window) with comics C20-C24

**What happened:**
- Built the main window: sidebar (Reading, then a collapsed Finished), binder tabs, book overview, series overview, entry view with its footer and stats bar, the "Where did you stop?" / "Which issue?" sheet, the edit sheet, and the add screen for books, series, and single issues.
- Debug builds get a Debug menu for the manual checks (add a sample book, write in the selected one, add by code, load a stub issue list).
- Small display text (ordinals, "Read #15 · Dec 4", first lines, issue suggestions) went into RememberKit with tests. 277 tests now.
- Builds with no warnings and passes the analyzer. The review found five real problems, all fixed: a false "next issue" banner after cancelling an add, leaving the add screen mid-save still saving, Esc bouncing between two add screens, Esc maybe not reaching the add screen, and the stub list items not disabling.

**Design Decisions:**

*Why does the placeholder editor use 15 pt instead of the plan's 17?*
My editor decisions from the spike (tighter text, 15 pt Literata) came after the plan. Same with prompts: the editor gets the entry's kind and picks its own prompt.

**Architecture state after this session:**
```
Remember/MainWindow/  MainView, SidebarView, BinderTabsView, BookOverviewView, SeriesOverviewView,
                      EntryDetailView, EntryFooterView, StatsBarView, StoppedAtSheet, EditBookSheet,
                      AddBookView, Shared (covers, stars, rating)
Remember/Editor/      EntryEditor (plain text box for now)
Remember/App/         + DebugCommands (debug builds only)
RememberKit: + DisplayText, 277 tests
Next: step 6 (command bar) and comics CD
To check by hand: 3, 4, 5, 13, 14, 15 and comics M2-M7
```

### 2026-12-07: Build step 6 (the command bar) with comics C26

**What happened:**
- Built the command bar: a floating panel that takes typing without pulling me out of the app I'm in, with the field and up to five rows. ⌃⌥R toggles it.
- Opening Remember from Finder or the Dock shows the bar, a launch at login doesn't, and clicking the Dock icon with no window open shows the bar again.
- All five verbs work. `mark` stays in the bar and says what it saved ("Marked #16 · #17 is out", "Marked page 142"), or hints when the page or issue is missing. If the open entry needs a stopping point first, the main window and its sheet come up instead.
- The bar's rows, what Return does, and what each command does are in RememberKit with tests. 308 tests now.
- The review found two real problems, both fixed: the main window could open behind the app I was in, and Esc and the arrow keys could get eaten by the text field.

**Design Decisions:**

*Why does the command logic live in RememberKit and not the app?*
So it's tested. The app's panel just asks the kit which rows to show and hands the chosen one to `CommandRunner`.

*Why is the Debug menu still there?*
The plan removes it in this step, but I haven't run step 5's checks yet and they use it. It's debug builds only, so it comes out once those checks are done.

**Architecture state after this session:**
```
Remember/CommandBar/  CommandPanel (NSPanel), CommandPanelController (+ CommandBarModel), CommandBarView
Remember/App/         AppServices gains panelController and commandRunner; AppDelegate shows the bar at launch
RememberKit/Commands: + CommandSuggestions, CommandRunner, 308 tests
Next: step 7 (docs) with comics C27-C31
To check by hand: 1, 2, 6-12, 17 and comics M8-M10, plus step 5's 3, 4, 5, 13-15 and M2-M7
```

### 2026-12-07: Build step 7 (docs) with comics C27-C30

**What happened:**
- README: how to build from source (xcodegen, then Xcode or xcodebuild), the "Open Anyway" step, the hotkey, where my data lives, the `mark` command, and a Comics section with the Metron setup. The badge says "in development" now.
- CONTRIBUTING: the three commands to run before a PR, that `project.yml` is the file to edit, the `Library` and CloudKit rules, and how to record Metron fixtures without my login landing in shell history or a fixture.
- v1-core: the comics changes C29 asked for. Comics struck from Non-Goals and Future Improvements, the build order shows CA to CD, the privacy and risk sections cover Metron, the lookup names match the code, and entries 19, 37, and 45 point to the C entries that replace parts of them.
- decisions.md "Still open" gets two calls from the build: the "Next" line on a stopped series, and what a Dock click does with the window minimized.
- Cloned the repo fresh and ran the README steps. It builds.

**Architecture state after this session:**
```
No code changes. All seven v1-core steps and comics CA-CD are built.
Left: the manual checks (v1-core 1-18, comics M1-M10), then the editor design and the cask.
```

### 2026-12-07: Manual checks, mostly as UI tests

**What happened:**
- Debug builds now use their own `Remember-Debug.store`, so testing never touches my real notes.
- Round 1 by hand: launching from Finder, `add project hail mary`, the ISBN add, closing and reopening the window, and the bar's arrows and Esc all pass. That round found a real bug: the add screen stayed blank because its body was a `Group` with nothing in it until the search started, so the search never started. It's a `ZStack` now.
- The command word in the bar is now colored, so `add` reads apart from the title.
- Then Claude turned the rest of the checks into XCUITests (`RememberUITests`). They run the debug app with an empty in-memory library and in-memory logins, and only screenshot the Remember window. Automatic screen recordings are off.
- Passing as UI tests: v1-core 3, 4, 5, 6, 7, 8, 9, 13 (light and dark colors match entry 29), 14, 15, 18, and comics M3, M4, M5, M6, M7 (series added by hand), M8, M10.
- Second real bug: the Debug "next out" stub list dated the wrong issue, so M3's banner said "comes out" instead of "is out". Fixed.
- A keychain password prompt from the debug build sat over the window during one run and made tabs look broken. Denied it; UI tests don't read the keychain anymore.

**Design Decisions:**

*Why UI tests instead of clicking through by hand?*
They can be run again after any change. The cost is that they take over the mouse while they run.

**Still to check by hand:**
- M1, M2, M9, and the Metron version of M7: these need my Metron login.
- 12 (change the hotkey and relaunch), 16 (no "access data" prompt after a rebuild), 17 (open at login).

### 2026-12-08: The rest of the manual checks

**What happened:**
- Turned the checks that need my Metron login or touch real settings into UI tests too: `MetronChecks`, `SystemChecks`, and `RebuildChecks`. They skip unless `TEST_RUNNER_REMEMBER_LIVE_CHECKS=1` is set, since they use my keychain, the network, and the Debug store.
- I entered my keychain password once for the rebuilt app. After that nothing asked again.
- Passing: M1 (my login loads after a relaunch, both Checks say Works, 3 keychain items), M2 (Absolute Batman #1 by its real barcode, then "Write about #1 now?" and "Just mark it read"), M7 with Metron ("You stopped this at #1", Resume keeps the mark), 12 (⌃⌥M works after a relaunch, ⌃⌥R doesn't, then ⌃⌥R goes back), 16 (new code signature, the book is still there, no prompt window), and the Settings half of 17 (Off, Enabled, Off).
- The barcode in our fixture is made up, so the tests use the real one for Absolute Batman #1, first printing, cover A: 76194138584600111.
- M2 as written skips a step. Metron's hit shows as a result I click first, which is what CUJ 1 says ("I confirm"). The test clicks it.
- M9 can't really run with real data. Absolute Batman's list on Metron has no Annual 1, so `mark absolute batman #annual 1` used the fallback for unknown issues: one past the furthest, so right after #1, and "#3 is out". That's what the fallback is supposed to do. Matching "annual 1" to a list item is covered by the `IssueList` unit tests.
- Metron said "Couldn't reach it" once on a Check right after a burst of lookups, then worked. Probably its rate limit.

**Design Decisions:**

*Why gate the live checks instead of mocking them?*
The point of these checks is the real thing: my real login, the real keychain prompt, a real rebuild. Mocked, they'd just repeat the unit tests. Gating keeps a plain `xcodebuild test` safe for anyone else.

**Still to check by hand:**
- 17's other half: turn on "Open at login", log out and back in. Neither window should show, the hotkey should work, and the log should say `launchedAtLogin = true`.

### 2026-12-08: Adding from the window, and scanning barcodes

**What happened:**
- Designed it first (`docs/design/scan-and-add.md`, mockups in `docs/design/mockups/`), then built it from `docs/design/scan-and-add-plan.md`.
- The sidebar has "＋ Add" and a camera button at the bottom. ＋ Add and ⌘N open the add screen with a search box, which also shows when I come from the bar.
- The camera opens over the window. A book's ISBN goes straight to the add screen. A comic shows a card with the digits it read and what Metron found, and I confirm before anything's added. Other barcodes get "That's not a book or comic barcode".
- Apple's barcode reader can't read a comic's add-on bars, so the app reads the 5 digits printed above them as text. A quick test with drawn barcodes showed Vision's box stops at the main bars, so "the 5 digits right of the barcode" works.
- New kit pieces: `ScanReading` (what a frame shows), `ScanSteadiness` (when it counts), and `ComicConfirmModel` (the card). All unit tested. The camera code stays in the app.
- UI tests draw their own barcodes and pass them with `-uiScanImage`, since a test can't use the camera.

**Design Decisions:**

*Why read the printed add-on instead of picking from a list?*
One scan should get the exact issue. Reading text can be wrong, so the card shows what it read and I confirm.

*Why the sidebar and not the toolbar?*
My call. It sits next to my books, like Reminders' "Add List". ⌘N still works with the sidebar hidden.

**Still to check by hand:**
- Scanning a real book and a real comic with the Mac's camera and with my iPhone, saying no to camera access once, and the camera light going off when I close the scanner.
- The live Metron test of the card (M11).

### 2026-12-08: My edition's cover, and a mirrored camera

**What happened:**
- Scanning Neuromancer (Ace, 2000) added it with no cover. Open Library's record for that ISBN has only a placeholder. Its general record has covers, but they're other editions', and I want mine. Design: `docs/design/edition-covers.md`.
- Now the cover comes from Open Library's record for my ISBN, then Google Books for the same ISBN. If neither has one and I scanned the book, the "Write an entry now?" step offers "Take a photo of the cover", with a book-shaped box. It never uses another edition's cover.
- The camera preview is mirrored, so moving the book left moves it left on screen. Only the preview: Vision and the saved photo get the real frame.
- Fixed from the branch review: "Scan again" restarts the camera, only a camera I pick is remembered, the camera can't start after the scanner closes, and an empty add screen doesn't say "Nothing found." anymore.
- A research agent compared comic databases. Plan: keep Metron, add the Grand Comics Database for looking up trades by ISBN, and do typo-tolerant search in the app. That gets its own design.

### 2026-12-08: Comic trades by ISBN, and a search that forgives typos

**What happened:**
- Designed first (`docs/design/comics-db.md`), from a research pass over comic databases. Plan in `docs/design/comics-db-plan.md`.
- Every ISBN lookup now also asks the Grand Comics Database. A trade it knows gets GCD's title (with "Vol. N" when it's numbered), date, and a "Collects … #1-4" line, plus the author, pages and cover from Open Library or Google. The comic option starts on. A novel's lookup is exactly as before, and so is any lookup when GCD is down or over its limit.
- GCD only matches an ISBN written with its exact hyphens, so the app hyphenates it from the ISBN agency's range table (`scripts/make-isbn-ranges.py` makes `ISBNRanges.swift`). DC prints some ISBNs with the publisher part a digit longer than the table, so a second form is tried when the first misses.
- Series search sends Metron up to 3 looser queries and ranks the results itself. "absolute batmn" now finds Absolute Batman first.
- A 12-digit UPC, typed or from a scan whose add-on didn't read, lists that run's issues (newest 10).
- GCD is credited in the About window and the README.

**Design Decisions:**

*Why GCD and not Comic Vine or VerseDB?*
GCD is free, openly licensed, and can find trades by ISBN. Comic Vine can't, and both it and VerseDB are non-commercial only. Metron stays for barcodes and issue lists.

*Why build typo matching ourselves?*
No comic database does it. Looser searches plus ranking in the app is a couple more Metron requests, well under its limit.

**Still open:** linking a trade to the series it collects.

### 2026-12-08: Where you left off

**What happened:**
- Mocked up three looks (writing first, covers first, catching up first) and picked catching up. Design: `docs/design/pick-up.md`, mockups in `docs/design/mockups/ux-directions.html`.
- With nothing open, the main window now shows "Where you left off": one card per book I'm reading, with the first line of my last entry, where I stopped and when ("p. 212 · Tuesday"), a pill when a series' next issue is out or due within a week, and Start, Continue, or Read #16. It says "Nothing on the go" with "＋ Add a book" when I'm not reading anything.
- The command bar, before I type, lists the same books with where I left off, and Return opens the latest entry.
- `PickUp` in RememberKit builds the cards from what's already saved, so there's nothing new stored.

**Design Decisions:**

*Why catching up and not a nicer writing page?*
Forgetting what happened is the reason the app exists. The writing page could still come later on top.
