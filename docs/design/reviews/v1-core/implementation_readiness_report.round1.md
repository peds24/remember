# Stage 9: Implementation Readiness Test (Round 1)

*   **Target:** [v1-core.md](../../v1-core.md), DetailedRange lines 823-1633
*   **Context:** [brainstorm.md](../../brainstorm.md), [decisions.md](../../decisions.md)
*   **Reviewers:**
    *   egm-implementation-readiness (implementation-readiness-standard): completed
    *   egm-codebase-details (implementation-readiness-standard): completed
    *   egm-style (no standard): completed
*   **Date:** 2026-12-01
*   **Verdict:** **Not ready.** 0 Blockers. 36 raw Majors, which merge to 22
    (R1-R22 below). Around 45 Nits.

The readiness reviewer said "a fresh implementer would still have to make
design choices in five areas":
*   wiring the app target together
*   how views refresh
*   how the guard handles some actions
*   the add flow
*   test detail

The codebase reviewer checked the API claims and found several that won't
work as written. It confirmed the rest (see the end of this report).

## Decisions needed (more than one defensible answer)

These need your call before they can be fixed:

| # | Question | Raised by |
| --- | --- | --- |
| D1 | **How the Xcode project gets created.** You make it in Xcode's new-project window, or XcodeGen/Tuist generates it from a text file (a new dev tool). An agent can't reliably write `project.pbxproj` by hand. | readiness M15, codebase M2 |
| D2 | **How views refresh when data changes.** Either `@Query` in the views (with `Library` used only for writes, and in-memory sorting where a sort descriptor can't express the order), or a change signal on `Library` that views watch. | readiness M6, codebase M7 |
| D3 | **Where the router's guard logic is tested.** Move the pending-exit state into RememberKit so it's unit tested, or add an app test target, or leave it to manual checks only. | readiness M15 |
| D4 | **The `add` flow: panel or main window** (still open from Stage 5 F2 and Stage 8 N2). Both Stage 9 reviewers found it undefined: who holds the state, how prompts work in a panel that hides on focus loss, and what each duplicate outcome does. | readiness M7, codebase M16 |

## 🟡 Major (merged)

| # | Finding | Raised by | Lines |
| --- | --- | --- | --- |
| R1 | **Build order can't build step by step.** `Library` (step 1) uses `BookCandidate` (step 2) and `ProgressValidator` (step 3). `RememberApp` and `AppDelegate` (step 4) use views and the panel from steps 5-6. Files 26, 42, 42b, and 43 have no step. Fonts and `Theme` come in step 7, but they're used in steps 5-6. | readiness M1, codebase M1 | 844-860 |
| R2 | **"Each step builds and passes its tests" can't be checked** for steps 4-8, which have no tests. | style M2 | 846 |
| R3 | **No owner or wiring for the app objects.** `AppDelegate` comes from `@NSApplicationDelegateAdaptor` and can't read the SwiftUI environment, but it needs the router, panel, and runner. `AppRouter` calls `openWindow`, which only views can read. The router has no `Library` init and no handle on the `NSWindow`. Fix: `AppDelegate` creates the container, `Library`, router, runner, and panel, and the `App` reads them from it. Say how the router opens the window. | readiness M2, codebase M6 | 1208-1270, 1336-1339 |
| R4 | **The "carry out the reason" path is undefined for exits that are allowed right away.** `.quit` that's allowed should return `.terminateNow`, not call terminate or reply. `.closeWindow` that's allowed should make `windowShouldClose` return true. `requestExit` with no selected entry should return `.allowed`. | readiness M3 | 1254-1268 |
| R5 | **New entry and Delete entry don't fit the guard.** New entry has no ID before `startEntry`, so it must be `.command { startEntry; select }`. Delete entry then navigates, which runs the guard on a deleted model. Needs a selection change that skips the guard. | readiness M4 | 1261-1262, 1401-1403, 1448-1449 |
| R6 | **The footer blocks numbers over the total.** Only the sheet offers "Change to N pages", but the decision says the total gets raised instead of blocking. | readiness M5 | 1396-1398 |
| R7 | **Swapping the window delegate breaks SwiftUI's window.** Either wrap and forward to the original delegate, or drop the close guard. Stage 8 N1 said the close guard isn't needed at all. Also, `close()` skips `windowShouldClose`, but `performClose` doesn't. | codebase M5, readiness N7 | 1357-1360, 1268 |
| R8 | **App Sandbox is switched off in the wrong place.** Xcode 15+ uses the `ENABLE_APP_SANDBOX` build setting, and an empty entitlements file doesn't turn it off. If it stays on, the store path is redirected into the container, which is the per-build lock-in the decision was meant to avoid. File 23 needs `ENABLE_APP_SANDBOX = NO`, `CODE_SIGN_ENTITLEMENTS`, `CODE_SIGN_IDENTITY = "-"`, and a hardened runtime setting. | codebase M3, readiness M15 | 1533-1538, 1186-1196 |
| R9 | **Font loading and Info.plist break in Xcode 16+ projects.** `ATSApplicationFontsPath = Fonts` needs `Contents/Resources/Fonts/`, but synced groups flatten the folder. A hand-made `Info.plist` inside a synced folder gives "Multiple commands produce". Pick: a folder reference, `ATSApplicationFontsPath = .`, or `CTFontManagerRegisterFontsForURL`. Pick: a generated plist with `INFOPLIST_KEY_*` settings, or an excluded file. | codebase M4 | 1518-1531 |
| R10 | **When data is saved isn't stated.** Autosave only runs on `mainContext`. `Library` doesn't say it uses `mainContext` or calls `save()`. There's no `save()` before `.terminateNow` on logout, or in `applicationWillTerminate`, so typed text can be lost. | codebase M8 | 945-991, file 25 |
| R11 | **The logout and shutdown check is fragile.** `willPowerOffNotification` is posted on `NSWorkspace.shared.notificationCenter`, and nothing guarantees it fires before `applicationShouldTerminate`. Use the `kAEQuitReason` attribute on `currentAppleEvent` (`kAELogOut`, `kAEShutDown`, …) inside `applicationShouldTerminate` instead. | codebase M9 | 1217-1220 |
| R12 | **The login-launch check is described wrong, and its fallback is left to the implementer.** The real check is `currentAppleEvent?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem`, read in `applicationWillFinishLaunching`. The fallback has to be decided now. (Stage 8 N5 also raised this.) | codebase M10, readiness M10, style N12 | 1228-1232 |
| R13 | **What `applicationShouldHandleReopen` returns isn't stated.** Unless it returns `false`, a Dock click opens both the bar and the window. Also, `hasVisibleWindows` counts the panel, so it can't tell whether the main window is open. Match on the window's identifier instead. | codebase M11 | 1233-1235 |
| R14 | **No ISBN-10 → ISBN-13 conversion.** Prefix 978 and recompute the check digit. Also: lowercase `x`, the 978/979 rule, and which form gets sent to each API. Needs a test. | readiness M8, codebase M12 | 1073-1080 |
| R15 | **Several fields have no source in the mapping.** `title`, `year` (no type given), and `coverURL` for each path: OL search `first_publish_year` and `cover_i`, OL edition `publish_date` (free text) and `covers[0]`, Google `publishedDate` and `imageLinks`. Also Google results that only have ISBN-10. The OL search URL should set `fields=`. | readiness M9, codebase M13 | 1069-1107 |
| R16 | **`remember` on a book with no entries isn't defined.** That's common after `add` → "Not now". The obvious answer is to open the overview. | readiness M11, codebase M14 | 391, file 32 |
| R17 | **The stats bar has no current-position part.** A chapter book with no total would show only "day N". Missing: the full format for each part (including chapter wording), 0% vs. hidden when there's no position yet, 0 minutes, and how `estimatedMinutes` is rounded. | readiness M12, codebase N15 | 1409-1411 |
| R18 | **The test file is a glob, and the fixtures aren't named.** List each test file and fixture, with the request that produced it, and say whether fixtures are `.copy` or `.process`. | readiness M13, codebase M15 | 1126, 876 |
| R19 | **Test cases have no expected results**, for example "no entries", "no total", "percent rounding", "tie order", and "unknown verb". Several functions the coverage rule requires aren't tested: query ordering, `setRating` range, `delete`, `duplicate(title:author:)`, `.invalidCount`, `finish`/`stopReading` with no open reading, `downloadCover` failing, `formatEstimate`, and the timeout fallback. "Multiple authors" conflicts with the ISBN chain fetching only one author. | readiness M14, codebase M15 | 1130-1182, 1590 |
| R20 | **File 2 lists only some of the CloudKit rules.** It leaves out "every attribute has a default", which file 51 includes. | style M3 | 891-892 |
| R21 | **Some manual checks can't be verified.** "Look right" (check 13), "everything is there" (9), and "all work" (15) need observable expected results. | style M4, M5 | 1613, 1619, 1623 |
| R22 | **"Editor spike first" contradicts "this plan doesn't depend on it".** Say whether the spike blocks step 1. | style M1 | 827-830 |

## 🟢 Nits (grouped)

*   **AppKit and SwiftUI API details:**
    *   `override var canBecomeKey: Bool { true }`.
    *   Panel style `[.borderless, .nonactivatingPanel]` set in `init`.
    *   `hidesOnDeactivate = false`.
    *   Name the Esc and ↑/↓ mechanisms.
    *   `SettingsLink` or `openSettings` for "Settings…".
    *   `NSApp.activate()`, not the deprecated `ignoringOtherApps`.
    *   `.lineSpacing` takes points.
    *   The empty-state text should read the real shortcut from
        `KeyboardShortcuts.getShortcut`.
    *   `SMAppService.openSystemSettingsLoginItems()`, and a login item may
        need re-approving after each ad-hoc update.
*   **Networking:**
    *   `timeoutInterval` is an idle timeout, so say whether 5 s is idle or
        total.
    *   Name how the 8 s deadline is built (task-group race).
    *   Define `URLSessionHTTPClient` and how `BookLookupService` gets its
        clients.
    *   Build queries with `URLComponents`.
    *   A failed work request doesn't lose `sourceID`, because it comes from
        the edition's `works[0].key`.
*   **Swift 6 and schema:**
    *   `ExitReason.command` needs `@MainActor @Sendable`.
    *   Nest the models in `RememberSchemaV1` and give it a
        `versionIdentifier`.
    *   Give the case → string mapping (`openLibrary` → `"openlibrary"`).
*   **Logic gaps:**
    *   `updatedAt` isn't bumped when the body is edited.
    *   Sort direction for `addedAt`, and where books with no entries go.
    *   Name the error `finish` throws.
    *   A second `finish` after an undo creates a second review entry.
    *   `LibraryError` messages and where the type is declared.
    *   Does `setRating` throw or clamp?
    *   Chapter wording for "This book has N pages".
    *   `EntryKind.unknown` in the guard.
    *   The `remember` no-match row in the panel.
    *   Enter while the verb isn't clear yet.
    *   Does `.entry(UUID)` also set the book?
    *   Undo finish on a reading that was stopped.
    *   The "Stopped" label in the sidebar.
*   **Verification commands:**
    *   The iOS `xcodebuild` needs `cd Packages/RememberKit` or `-workspace`,
        and the iOS platform installed.
    *   Give the full `xcodebuild analyze` arguments.
*   **Style:**
    *   "fine to ship in a GPL app" → state the OFL fact.
    *   "fails right away" → point to the iOS build check.
    *   "never lost" → only these four fields.
    *   The 8 s limit is stated twice.
    *   `OpenLibraryClientTests` is listed twice.
    *   Unclear wording:
        *   "ISBN-13 matching across paths"
        *   "active screen"
        *   "turns into `add`"
        *   "asks pages or chapters"
        *   "small `NSViewRepresentable`"
        *   "too many tabs"
        *   "highlighted"
        *   "proves no macOS-only code crept"
        *   "no new issues"
        *   "Per Storage"
        *   "42b" numbering
        *   "Pedro's voice"
        *   "Nothing shows"
*   **Left open on purpose:** the Literata release URL and version, the
    placeholder app icon, and exact theme colors.

## Verified as correct (codebase-details)

*   `Window(_:id:)` with `.defaultLaunchBehavior(.suppressed)` (macOS 15+)
*   `MenuBarExtra(_:systemImage:)`
*   `@NSApplicationDelegateAdaptor`, `.terminateLater`, and
    `NSApp.reply(toApplicationShouldTerminate:)`
*   The KeyboardShortcuts API as written: `Name(_:default:)`, `onKeyUp`, and
    `Recorder`
*   `SMAppService.mainApp` register, unregister, and `.requiresApproval`
*   `ModelConfiguration(url:cloudKitDatabase: .none)` and
    `@Attribute(.externalStorage)`
*   The Open Library edition → work → author chain and the work-key
    consistency
*   Google `isbn:` queries and the thumbnail https rewrite
*   The Literata file names
*   The README and CONTRIBUTING sections that files 50 and 51 change

## Round status

*   Round 1 is **not clean**. There are 22 open Majors and 4 decisions
    needed.
*   Failed reviewers: none.

## Resolution (2026-12-01)

**Status: applied, needs re-audit.**

Pedro's calls on the four decisions:
*   **D1:** XcodeGen (`project.yml`). The generated project isn't committed.
*   **D2:** views use `@Query`, and `Library` only writes.
*   **D3:** the guard and navigation state moved into RememberKit as
    `Navigator`, with `NavigatorTests`.
*   **D4:** `add` hands off to an add screen in the main window, with its
    steps in `AddBookFlow` (RememberKit).

The implementation plan was rewritten to apply R1-R22 and the Nits:
*   It's renumbered 1-50 in build order, and each step has its own "done
    when".
*   `AppServices` is the owner of the shared objects, created by
    `AppDelegate`.
*   The "allowed right away" vs. "after the sheet" table is in.
*   `select()` skips the guard after a delete.
*   The over-total fix is in the footer too.
*   Sandbox, signing, and Info.plist are set through XcodeGen build
    settings.
*   Fonts are registered with `CTFontManagerRegisterFontsForURL`.
*   Saving happens on `mainContext` with explicit `save()` calls.
*   The quit reason comes from `kAEQuitReason`.
*   The login launch is detected through `keyAEPropData` in
    `applicationWillFinishLaunching`. If detection fails, the bar showing is
    accepted.
*   Reopen returns `false`.
*   ISBN-10 → 13 conversion is in.
*   Field mapping covers title, year, and cover, with `fields=`.
*   `remember` on a book with no entries goes to the overview.
*   The stats display format is specified.
*   Fixtures are named with the requests that produced them.
*   Every test case has an expected result.
*   Manual checks have observable results.

Also applied from Stage 8:
*   The window-close guard is dropped.
*   `finishedAt` is renamed to `endedAt`.
*   An empty `finish` query never picks a book, and a second `finish`
    reuses the review.
*   The duplicate checks are merged into one function.
*   `Theme` is replaced by the generated color symbols.
*   `Entry.updatedAt` is removed, since nothing read it.

Not applied: Stage 8 N3 (merging the Open Library ISBN path into one search
call). The ISBN chain stays, and the codebase reviewer confirmed it's
correct.
