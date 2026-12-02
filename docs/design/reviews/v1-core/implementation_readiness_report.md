# Stage 9: Implementation Readiness Test (Round 2 re-audit)

*   **Target:** [v1-core.md](../../v1-core.md), DetailedRange lines 911-2134
*   **Context:**
    *   [brainstorm.md](../../brainstorm.md) and [decisions.md](../../decisions.md)
    *   [the round 1 report](./implementation_readiness_report.round1.md)
    *   the theme screenshots
*   **Reviewers:**
    *   egm-implementation-readiness: completed
    *   egm-codebase-details: completed
    *   egm-style: completed
*   **Date:** 2026-12-01
*   **Verdict:** **Not ready, but much closer.**
    *   20 of the 22 round 1 Majors are fixed. R1 (build order) is fixed
        badly. R18 and R19 (tests) are only partly fixed.
    *   0 Blockers.
    *   20 new Majors after merging the three reviews.
    *   About 40 Nits.
*   This was the one allowed re-audit for Stage 9.

## Round 1 status

| Round 1 | Status |
| --- | --- |
| R1 Build order, R2 step checks | **Fixed badly.** The kit steps are fine. Steps 4-5 still reference step 5-6 files and checks (N1, N2). |
| R3 Wiring | Mostly fixed. `navigator.host` isn't set, and the environment injection doesn't compile (N3, N4). |
| R4-R11, R13-R17, R20-R22 | Fixed. The ISBN vectors and stats arithmetic were checked by hand. |
| R12 Login launch | **Fixed badly.** The Apple event is read in `applicationWillFinishLaunching`, where it's most likely nil. Round 1's own suggestion was wrong (N7). |
| R18/R19 Tests and fixtures | **Partly fixed.** The stub, URL matching, deadline injection, and coverage don't line up (N9-N11, N15). |

## Decisions needed (more than one defensible answer)

| # | Question | Raised by |
| --- | --- | --- |
| E1 | **The default hotkey.** ⌃⌥Space is also macOS's own "Select next source in Input menu" shortcut. It's often enabled when more than one keyboard input is set up. If it's on, Remember's hotkey loses. Options: keep ⌃⌥Space, and say to turn off the system shortcut if needed. Or pick a different default, like ⌃⌥R or ⌘⇧Space. | codebase N14 |
| E2 | **What happens if the notes database won't open** (corruption, or a failed migration). Options: an alert showing the file path with "Quit", leaving the file untouched. Or an alert that also offers "Show in Finder" so you can restore from Time Machine. Silently creating a new empty store should be ruled out either way. | readiness N6, codebase N12 |
| E3 | **Can the "Where did you stop?" sheet be dismissed?** Options: it can't (Save or Delete only, no Esc). Or add a Cancel that keeps you on the entry, and also cancels a pending quit. | readiness N2, codebase N5 |

## 🟡 Major (merged, new in round 2)

| # | Finding | Raised by | Lines |
| --- | --- | --- | --- |
| N1 | **Step 4 can't build or pass its checks.** `AppServices` holds `commandRunner` and `panelController` (step 6 files). `RememberApp` shows `MainView`, which is file 31 in step 5. Checks 10, 11, 12, and 16 need the hotkey, panel, or add screen. | all three | 948, 1622-1640, 1683, 1754, 2095-2125 |
| N2 | **Step 5's checks need the command bar.** Checks 4, 5, 7, 8, and 15 use `write`, `remember`, and `finish`, and there's no Finish button in the overview. The temporary debug menu item has no file, title, or action. File 46 removes it from `AppDelegate`, but menu items live in `RememberApp`. | all three | 949, 1810-1817, 1984, 2069-2120 |
| N3 | **Nothing sets `navigator.host`.** A blocked quit would never reply, and the app would hang in terminate-later. | codebase, readiness (Nit) | 1306-1311, 1617-1640 |
| N4 | **`.environment(services.library)` / `.environment(lookup)` won't compile.** `.environment(_:)` needs an `@Observable` class. `CommandBarView` in an `NSHostingView` gets no environment. The `CommandRunner` and `CommandPanelController` inits aren't given. | codebase | 1110-1115, 1219-1224, 1686-1687, 1935-1968 |
| N5 | **`.sheet(item:)` on `pendingExit` won't compile.** It's `private(set)` from another module, and `PendingExit` isn't `Identifiable`. | codebase, readiness | 1316-1318, 1772-1773 |
| N6 | **`requestExit` while a sheet is already pending isn't defined.** A command or a second ⌘Q overwrites `pendingExit`, and a pending quit then never replies. | codebase | 1316-1349, 1664-1673 |
| N7 | **The login-launch check is read in the wrong callback.** It needs to move to the top of `applicationDidFinishLaunching`. | codebase | 1647-1654 |
| N8 | **"Settings…" in a `.menu`-style `MenuBarExtra` won't activate the app.** Gestures don't fire on menu items. Use `Button { NSApp.activate(); openSettings() }`. | codebase | 1689-1701 |
| N9 | **The duplicate-normalization test contradicts the algorithm.** Dropping punctuation makes "Hail-Mary" into "hailmary". The rule should replace punctuation with a space, then collapse whitespace. `folding(options:locale:)` needs its `locale` argument. | codebase | 1127-1130, 1442-1443 |
| N10 | **The stub and fixtures don't match the clients.** `URLComponents` encodes spaces as `%20`, but the fixtures use `+`. `gb-empty.json` has no `maxResults`. The matching rule, the error thrown for an unknown URL, the stub's file path (it's under `Sources/` but test-only), and call recording (needs an actor or lock) are all undefined. | readiness, codebase | 1186-1187, 1213, 1246-1255, 1483-1500 |
| N11 | **The tests need hooks the API doesn't have.** There's no deadline parameter for "0.1 s in tests". No slow stub. `LookupError` has no home or cases. `formatEstimate` is tested but not declared. | readiness, codebase, style | 1222-1238, 1282, 1494-1512 |
| N12 | **The Open Library work fallback is under-specified.** Edition and work `authors` have different shapes. There's no `ol-work-*.json` fixture or test, and the author URL is ambiguous (the key already includes `/authors/`). | codebase, readiness | 1198-1202, 1252 |
| N13 | **`AddBookFlow` transitions are only partly defined:**<br>• no `cancel()`, and no record of where to go back to<br>• `back()` targets per state aren't given, and there's no stored results list<br>• the manual form doesn't ask for the unit<br>• the flow is built in the view `init`, and a second `add` reuses the old flow (needs `.id(query)` or `.task(id:)`) | readiness, codebase, style | 503-504, 1378-1405, 1892-1905 |
| N14 | **The coverage rule isn't met.** No cases for `allBooks`, `book(id:)`, `entry(id:)`, `save`, `displayParts`, `back`, `openManualForm`, the `undoFinish` happy path, or the ISBN path through `BookLookupService`. Some expected values are still missing ("day N", "a covers URL", the Google values, the reread numbers). | all three | 1434-1572, 2041-2056 |
| N15 | **`Accent` and `AccentColor` may produce the same generated symbol** (Xcode drops a trailing "Color"). `background` and `accent` may also clash with SwiftUI names. Either case would break "no warnings". | readiness, codebase | 1606-1607, 1727-1734 |
| N16 | **"Every file has exactly one step" isn't true.** File 21 re-creates the test files from files 12, 17, 19, and 20. The step 4 `MainView` stub and the debug item have no file. | style, readiness | 953, 1410, 1754 |
| N17 | **The plan breaks its own "`select` is only used in two places" rule.** Read again and `AddBookFlow.done` call it too. | style | 1341-1343, 1815, 1905 |
| N18 | **The plan breaks its own "`Library` owns every data change" rule.** `EntryEditor` binds `entry.body` directly. Either state the exception or route body edits through `Library`. | style, readiness (Nit) | 1112, 1841, 2011 |
| N19 | **Some manual checks assume things they don't set up.** "A 320-page book" relies on the lookup's page count. "page 142 · 44%" isn't clearly the start of the string. Check 4 assumes a second tab exists. Check 17's second bullet can't fail. | style, readiness | 2070-2130 |

## 🟢 Nits (grouped)

*   **Swift 6 and access:**
    *   `static var` in `VersionedSchema` should be computed, or Swift 6
        reports a concurrency error.
    *   RememberKit types need `public`.
    *   Name the Observation import.
    *   Use the `CFURL` cast for `CTFontManagerRegisterFontsForURL`.
*   **Types without a home file:** `DuplicateMatch`, `LookupResult`,
    `ExitDecision`, `ExitResult`, `PendingExit`, `PendingOutcome`,
    `ReadingPace`, and `withDeadline`.
*   **SwiftUI details:**
    *   A by-ID `@Query` has to be built in `init`.
    *   Return in a `TextField` goes to `.onSubmit`, and focus needs
        `@FocusState`.
    *   `navigate(to:)` the current destination should do nothing.
    *   The `@AppStorage` pace default should be
        `ReadingPace.defaultMinutesPerPage`.
    *   `"minutesPerPage"` should be one constant.
*   **API details:**
    *   A Google response with no results has no `items` key.
    *   Open Library `covers` can contain `-1`.
    *   "1 pages" needs a singular form.
    *   `Package.resolved` should be committed, because the project is
        gitignored.
    *   Create the panel lazily.
    *   `openMainWindow` being nil has no fallback.
*   **Logic edges:**
    *   `try?` in New entry swallows errors.
    *   The command closures for `write` and `finish` don't say how they
        handle errors.
    *   Clamp `remaining` when Edit book lowers the total.
    *   The tie order for `finished` isn't given.
    *   Enter on `add` with an empty query, or with no books, isn't defined.
    *   A cleared footer field isn't defined.
*   **README:** file 47 doesn't fix the "symbols stay hidden" claim (README
    line 26), which v1 core doesn't do, or the "early design" badge.
*   **Style:**
    *   Placeholder notation is mixed (`N`, `<unit>`, `320`, `…`).
    *   "these four fields".
    *   "the ISBNs rules".
    *   "(allowed as a glob)".
    *   "These moved into RememberKit" describes history.
    *   "exactly".
    *   `navigate(to:)` names its parameter `d`.
    *   The unit-lock note uses two different wordings.
    *   "Xcode 27" vs. "or later".
    *   Check 13's second bullet repeats the first.
    *   Mark the `MenuBarLabel` timing and the window-ID prefix as
        assumptions that checks 1 and 11 confirm.

## Verified correct this round

*   **XcodeGen spec:** the settings, `info`, `packages`, and
    `deploymentTarget`.
*   **SwiftData:** `Schema(versionedSchema:)`,
    `ModelConfiguration(url:cloudKitDatabase: .none)`, and
    `isStoredInMemoryOnly`.
*   **Package:** `.copy("Fixtures")` and `Bundle.module`, plus the package
    platforms and the iOS `xcodebuild` from the package directory.
*   **NSPanel setup.**
*   **Apple events:** `kAEQuitReason` and its six constants.
*   **Login items:** `SMAppService` and `openSystemSettingsLoginItems()`.
*   **KeyboardShortcuts APIs.**
*   **App lifecycle:** `reply(toApplicationShouldTerminate:)` and
    `.defaultLaunchBehavior(.suppressed)`.
*   **Lookup APIs:** Open Library `fields`, the `/isbn/` redirect, and Google
    `isbn:` and `maxResults`.
*   **Test vectors:** every ISBN vector and the stats arithmetic.

## Round status

*   Round 2 is **not clean**.
*   Stage 9's single re-audit is used up.
*   The open findings above are what's left.
*   Failed reviewers: none.

## Resolution (2026-12-01)

**Status:** applied. Stage 9's single re-audit is used up, so the review
concludes here. The fixes are listed in
[goldfish_review_report.md](./goldfish_review_report.md).

*   **E1-E3:** ⌃⌥R as the default hotkey, a store-failure alert with Show in
    Finder, and a Cancel on the sheet.
*   **N1, N2, N16:** the build steps were rebuilt around what each step can
    run.
    *   Step 4 creates a stub `MainView`.
    *   Step 5 adds a `#if DEBUG` menu (entry 51) and a real Finish button.
    *   Step 6 adds the runner and panel (entry 46).
    *   Each manual check is tagged with the step that runs it.
    *   Entry 21 is a case list, not a file.
*   **N3-N8:**
    *   `navigator.host = self`.
    *   A custom `\.services` environment key.
    *   A read-only sheet binding with `Identifiable` `PendingExit`.
    *   Exits while the sheet is pending are dropped.
    *   The login-launch check moved to `applicationDidFinishLaunching`.
    *   A Settings button that uses `openSettings`.
*   **N9-N15:**
    *   Normalization replaces punctuation with spaces.
    *   An actor stub matches on decoded query items.
    *   `LookupError` and deadline parameters are declared.
    *   The Open Library work fallback has fixtures.
    *   `AddBookFlow` has `back`, `cancel`, and `origin`.
    *   Every public method has a case with literal values.
    *   The color sets are prefixed with `Remember`, and the accent uses
        `AccentColor`.
*   **N17-N19:** the `select` and `Library` rules state their real
    conditions, and the manual checks have their setup steps.
