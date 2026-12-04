# Stage 9: Implementation Readiness Test (comics)

*   **Target:** [comics.md](../../comics.md), DetailedRange lines 518-1045
*   **Context:** v1-core.md, decisions.md, longbox-README.md, the RememberKit code
*   **Reviewers:** egm-implementation-readiness, egm-codebase-details, and egm-style (all completed)
*   **Mode:** single pass (consolidated run)
*   **Date:** 2026-12-04
*   **Verdict:** not ready. 1 Blocker, about 30 raw Majors (they merge into the consolidated tasks), about 50 Nits.

## egm-implementation-readiness

Not ready: 1 Blocker, 16 Major, 12 Nit. The kit entries (C1, C4, C5, C7) are
close to executable. The gaps are where this plan meets v1-core's step 3-6
designs (Navigator, CommandParser, AddBookFlow, CommandRunner), with no rule
for which text wins.

### Blocker

*   **R-B1. Saving an issue from the "Which issue?" sheet has no API** (857-859, 958-959). v1-core's `ExitDecision` is `.leave`, `.deleteThenLeave`, or `.askForProgress`; there's no `.askPage`. `PendingOutcome.saved(Int, raisingTotal:)` can't carry a label. Define the new case (`.askIssue` vs reusing `.askForProgress`), a `PendingOutcome.savedIssue(String)`, how `requestExit`/`resolvePendingExit` handle it, and what `StoppedAtSheet` calls.

### Major

*   **R1.** `ValuesTests.swift:13-15` asserts that `"issue"` is unknown, so it fails once C1 adds `.issue`. List every existing test that changes. The C1 gate's "changed as listed" has no list.
*   **R2.** The `LookupResult` → `LookupResults` change isn't carried through: the old tests use `.nothing`/`.found`, and v1-core entries 20, 21, 24, and 45 still say `BookLookupService` and `[BookCandidate]`. Add a precedence rule ("C entries win over v1-core 18-21, 24, 45") or list the exact v1-core lines. Is the old enum deleted?
*   **R3.** v1-core has no `Command` type. It has `CommandVerb` and `ParsedCommand`. Say `CommandVerb.mark`, a new `ParsedCommand.where`, and that the empty-query candidate test goes from four to five.
*   **R4.** `mark` contradicts `CommandRunner.run`, which always hides the panel, shows the window, then calls `requestExit`. Which steps are skipped, where the bar's sub-modes live, how the async result reports back, and what the bar shows on errors. (Overlaps IZ4.)
*   **R5.** `Navigator.didLogIssue` has no trigger, no `LookupService` in its init, and no injected clock. Name the callers and which entry shows the banner. (Overlaps IZ1, IZ2.)
*   **R6.** Name the error for `setProgress` on a series, and add `errorDescription` text for `.progressOnMark` and friends.
*   **R7.** Who works out the label for `mark <series>` with no issue (addMark or the caller)? And what happens for a manual series with no list?
*   **R8.** The series possible-match key is undefined. `normalizedKey(title:author:)` needs an author, and a series' `author` holds writers. Title only, and compare only against series?
*   **R9.** Editing a series has no `Library` method. Add `updateSeries(_:title:publisher:)`.
*   **R10.** Covers and writers for a series added from a search have no source. `IssueList.Item` has no image, and a search has no credits. Add `image` to `Item`, or fetch the first issue.
*   **R11.** Which Metron field becomes `SeriesCandidate.name`? The list's display `series` may already include the year, which would show "(2024)" twice. `volume` is unused. List `seriesDetail`'s field mapping.
*   **R12.** The AddBookFlow API is underspecified: `.seriesResults` vs `.results`, the method that answers `.askIssue` and its enum, the `logIssue` method, manual-series submit plus its duplicate check, the `chooseUnit` signature, what `results` holds, and whether add-flow marks run the next-issue check.
*   **R13.** Only `.missingLogin` is handled. Define the UI for `.unauthorized`, a timeout, and other Metron errors on a UPC, and whether a title search shows a note.
*   **R14.** The Accounts "Check" button: Google needs a direct `GoogleBooksClient` call, since `lookup` swallows errors. Does it check unsaved or saved values? Give the user-facing strings for each `LookupError`.
*   **R15.** Marks in back/forward: v1-core entry 37 walks `allEntriesByDate`, so it would open a mark. Skip marks? Where does "Delete mark" live (missing from C17/C18)?
*   **R16.** M2 and M6 need `add`, which only arrives in step 6. At step 5 the add screen opens from the Debug menu's fixed query. Add Debug items, or move the checks to C4. M3/M4 need a known series state or a stub list.

### Nit

*   N1. `InMemoryCredentialStore`/`KeychainCredentialStore` Sendable under Swift 6: `Mutex`, or `@unchecked` + lock.
*   N2. `StubHTTPClient`: add `headers` alongside `calls`, and say whether `GoogleBooksClient.init` defaults `credentials:`.
*   N3. Decoding `IssueList` skips the sort in `init(items:)`. Re-sort on decode.
*   N4. `addBook(format: .series)`: throw or precondition?
*   N5. `where` split edge cases (`mark 1984`, `catch-22`), and which list `mark` matches.
*   N6. `currentStop` covers all readings, but `BookStats` works per reading. Which one does the next-issue check use? The named "newest-stopping-point helper" doesn't exist.
*   N7. "Older than a day": nil `fetchedAt` means refresh, and a manual series is never refreshed.
*   N8. Give the exact fixture secret-check command, including the base64 header.
*   N9. A keychain read denied after a re-sign shows as "needs a login". Is that OK?
*   N10. Footer suggestion count, and the suggestion for a manual series.
*   N11. `write` from `.askIssue` can set `progressSourceID` straight from `metronID`.
*   N12. `startNextIssue()` goes through `requestExit`.

## egm-codebase-details

No Blockers, 14 Major, 11 Nit. Checked against the code and accurate: the
Values enums, Book/Entry fields, the `addBook` signature, `duplicate(of:)`,
`normalizedKey`, `withDeadline`, `downloadCover`, the cancellation check,
`queryURL`, `.copy("Fixtures")`, the v1-core step 3-6 paths, the UPC-A check
digit, the `book.pages` symbol, and the bundle ID.

### Major

*   **CB1.** `ValuesTests.swift:12-15` breaks once `.issue` is added. (= R1)
*   **CB2.** The `BookLookupServiceTests` rename isn't only a rename: `.found`/`.nothing` assertions, `isEmpty` with `metronProblem = .missingLogin` on every title query when there's no login, deleting the old enum, and `LookupResults: Equatable`. Line 310 contradicts C8. (= R2)
*   **CB3.** v1-core still says `BookLookupService`/`LookupResult` at lines 256, 423, 1281-1282, 1462, 1612, 1777, and 2282. C25 doesn't touch them. (= R2)
*   **CB4.** "The newest-stopping-point helper" doesn't exist. `currentStop` is that helper, and C12 uses it. (= SS5, N6)
*   **CB5.** `.askPage` doesn't exist, and `PendingOutcome` can't carry a label. (= R-B1)
*   **CB6.** `Navigator.init(library:)` has no `LookupService`. (= R5)
*   **CB7.** No `Command` type exists: use `CommandVerb.mark` and `ParsedCommand.where`, and four candidates become five. (= R3)
*   **CB8.** `AddBookFlow` payloads for series and issues, and the missing `.unauthorized` and title `.missingLogin` handling. (= R12, R13)
*   **CB9.** A series added from a search has no cover and no writers. Add `coverURL` to `IssueList.Item`, and writers `""`. (= R10)
*   **CB10.** Metron's list `series` is the display name ("Absolute Batman (2024)"), so the year would show twice. Strip it, or take `name` from the detail. (= R11)
*   **CB11. Date bug:** dates parsed in UTC are compared on the local calendar, so west of UTC "out today" fires a day early and banners show the wrong day. Pick one time zone and test a non-UTC zone.
*   **CB12.** The 20-page cap and the 8 s deadline (with 5 s per request) don't fit: a long series' first fetch times out, and a cap drops the newest issues. (= IC2, D8, CP11)
*   **CB13.** `InMemoryCredentialStore` won't compile under Swift 6 Sendable rules without `Mutex` or a lock. (= N1)
*   **CB14.** Missing from the file list: `LibraryError.swift` (new cases and messages), `updateSeries`, and the change of Settings to a `TabView`. (= R6, R9)

### Nit

*   List each test file's operation (StubHTTPClient, GoogleBooksClientTests init change, ValuesTests, the rename, LibraryTests).
*   Record headers in a separate log in the stub.
*   Only `MetronClient` maps 401 to `.unauthorized`.
*   `Authorization` is a URLSession-reserved header. It works in practice, with an auth-challenge delegate as the fallback.
*   Update the "No API key" comment in GoogleBooksClient.
*   Keychain details: no data-protection keychain, add-or-update on duplicate, not-found counts as a successful delete, `kSecMatchLimitOne`, a denied read becomes `.missingLogin`, and M1 should expect two items.
*   How non-`LookupError` errors (cancellation) become `metronProblem`.
*   One failed detail request in `issues(upc:)`: drop that issue or fail the call?
*   An ISBN + price add-on falls through to title search. Is Metron's `upc` filter exact? (That affects the 12-digit "several issues" claim.)
*   `IssueList` details: `init(data:)` failable or throwing, `outSince` with no position, hand-typed labels never re-placed, `total` falling back to pageCount.
*   A store created on disk before C1 won't open (one-line note; there's no app before step 4).

## egm-style (DetailedRange)

No Blockers, 5 Major, 27 Nit.

### Major

*   **SS1.** The build-order prose (525) contradicts the table (529-532). (Same as CP3.)
*   **SS2.** M1 (982-984) expects three Keychain items after saving only a Metron login, which makes two.
*   **SS3.** `setProgress` on a series (815-816): name the error. (Same as CP19.)
*   **SS4.** "Failures are tolerated" (893-895): say that `publisher` and `issues` are nil.
*   **SS5.** "The newest-stopping-point helper" (591) isn't named, and it reads like a duplicate of `Book.currentStop` (592-594).

### Nit

*   "(done)" will go stale (523).
*   "Changed as listed" (529): point to C6 and C9.
*   "The fixture wins" is informal (548-549).
*   The voice switches between "Pedro" and "your" (534, 667, 1018).
*   "Easy to test" (619-620).
*   `guessPosition` is missing its argument labels (629).
*   UPC wording (639-643): say the 18-digit form, the then-apply rule, and "must be a multiple of 10" as a condition.
*   "Google gets your key" (667).
*   "Can't count on keychain access" (690-691): `swift test` runs unsigned.
*   "At most 5" (707): say the first 5.
*   "Like Longbox" (716).
*   The writers rule fallback wording (719-721).
*   "As now" (731): say unchanged from step 2.
*   The fixture-login check is repeated three times (536, 763, 1022) with different terms.
*   "The normalized name" (811-813): reference v1-core's normalization.
*   "Works for marks unchanged" (814).
*   "Older than a day" (864, 950): say 24 h.
*   Reasoning in a parenthetical (896-899): move it to a Why line.
*   The icon drafting-call wording (935-937).
*   "Thin rows" (939).
*   "Around the current position" (954): say how many.
*   The "Just mark it read" label isn't defined in C14/C20 (986).
*   "Comic" ticked vs "Comic (collected edition)" (993).
*   M3/M4 don't name a series or fixture with an issue out or not out (988-991).
*   The M7-M9 heading isn't numbered (1038).
*   The "Read to page 142" confirmation isn't defined in C22 (1044).
