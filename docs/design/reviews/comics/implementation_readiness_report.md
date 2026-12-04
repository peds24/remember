# Stage 9: Implementation Readiness Test (comics, round 2 re-audit)

*   **Target:** [comics.md](../../comics.md), DetailedRange lines 703-1417
*   **Context:** v1-core.md, decisions.md, longbox-README.md, the [round 1 report](./implementation_readiness_report.round1.md), and the RememberKit code
*   **Reviewers:** egm-implementation-readiness, egm-codebase-details, and egm-style (all completed)
*   **Date:** 2026-12-04
*   **Verdict:** **close, not ready.**
    *   No Blockers.
    *   23 raw Majors, which merge into 16 (W1-W16).
    *   About 50 Nits.
    *   Round 1's Blocker and most of its Majors are fixed. The kit entries C1-C9 match the code.

## Round 1 status

| Round 1 | Status |
| --- | --- |
| R-B1 / CB5 (issue sheet) | Fixed, but not wired into `requestExit`/`PendingExit` (W10), and the banner after it gets cleared (W1). |
| R1, R2, R3, R6-R9, R11, R14, CB1, CB2, CB4, CB6, CB7, CB9-CB14, SS1-SS5, N1-N12 | Fixed. |
| R4 / CB-mark result | Partly: the blocked path is still open (W2). |
| R5, R15 | Partly: back/forward and `remember` are in the wrong component (W6). |
| R10 | Partly: the series cover and save order (W4). |
| R12 / CB8 | Partly: AddBookFlow transitions (W3). |
| R13 | Partly: where the strings live (W14). |
| R16 | Partly: the stub list isn't defined well enough (W7). |
| CB3 | Partly: the line list is incomplete (W11). |

## 🟡 Major (merged)

| # | Finding | Raised by |
| --- | --- | --- |
| W1 | **The next-issue banner is cleared before it can show** after a "Which issue?" save: `resolvePendingExit` sets `notice`, then carries out the navigation, which clears it. The same ordering question applies to the add flow's Write. This one needs a call (E1). | readiness M1 |
| W2 | **A blocked `mark` from the bar has no path.** The change is deferred into `requestExit`'s `() -> Void` closure, and `showMainWindow` hides the panel. `CommandOutcome` isn't declared. Who keeps the panel up for 3 s? "Hide the suggestions" quietly changes `run` for every verb. | readiness M2, code V-C5 |
| W3 | **AddBookFlow gaps:** the final states of `pick(series:)`, `pick(issue:)`, and `submitManualSeries`. `addAnyway`, `openExisting`, `readAgain`, and `back` for series and issue picks. The init loses `query:` and `previous:`. `refresher` is never used. Where the Metron note is stored. `writers: ""` isn't passed explicitly. | readiness M3, code V-C6 |
| W4 | **Saving a series waits on the list fetch**, up to about 43 s, against the NFR's 16 s and "in the background". The cover of a series from a search needs the list first. Pick an order. | readiness M4 |
| W5 | **Series duplicates:** the possible match can't reuse `duplicate(of:)` (it keys on title + author over every book). A manual series has no `metronID`. A collected edition can flag a series. Write the new code and API, plus a blank-name error. | readiness M5, code V-C7 |
| W6 | **Skipping marks belongs in the footer (back/forward, v1-core 37) and `CommandRunner` (`remember`, v1-core 45), not `Navigator`.** Add `Book.navigableEntries` in C3. Apply it to all books, since books have marks too. Say how `BookOverviewView` shows book marks. | readiness M6, code V-C4 |
| W7 | **The M3/M4 stub list:** rewrite the release days on the current list for N+1 and N+2, keep the IDs and labels, and define what happens with no selection. | readiness M7 |
| W8 | **Splitting off `where`:** the parser can't know if the match is a series, and `BookMatcher` won't match "dune 142". Specify `BookMatcher.matchMark(_:in:) -> [(Book, location: String?)]`, with the try-series / try-book / whole-query order and ranking. Drop `ParsedCommand.where`, which is also a Swift keyword. | readiness M8, code V-C3 |
| W9 | **No fixture for "several issues from a 12-digit UPC".** Add a hand-made 12-digit fixture plus its details, and use `metron-upc-empty.json` in a test. | readiness M9, N17 |
| W10 | **`.askForIssue` isn't wired:** `requestExit` must treat it like `.askForProgress`, `PendingExit` needs the decision so the sheet knows its mode and suggestion, and `resolvePendingExit` carries out the reason (navigate, command, or quit). | code V-C2, readiness N7 |
| W11 | **The v1-core change lists are incomplete:** precedence covers "any v1-core entry a C entry modifies", the renames cover every occurrence (1273, 1278-1280, 1333, 1618, 1718 with `.nothing`, entry 21's ValuesTests text), and entry 46's Debug menu removal. | style V-S1, V-S2; code V-C1; readiness N1-N3 |
| W12 | **The fixture secrets claim** says more than the test does. Add the `METRON_PASS` value. Match line 546. Limit `Basic ` to header-like text. | style V-S3, readiness N15 |
| W13 | **The `Authorization` header** "works" is untested. Say it's expected to, and that M1's Check confirms it, with the fallback in M1. | style V-S4 |
| W14 | **Metron message strings** need one home: a `LookupError.userMessage` in the kit, used by the add screen. Settings uses its own short versions deliberately. The CUJ 6 and table wording should match. | style V-S5, readiness N10 |
| W15 | **`resume` duplicates `undoFinish`.** Share a private helper. | code V-C8 |
| W16 | **"Slow Metron doesn't hold back books"** can't happen with a single `async` return. Restate it as books plus `.timedOut` at the deadline, and fix design line 380. | code V-C9 |

## Decisions needed

| # | Question | Raised by |
| --- | --- | --- |
| E1 | **The banner after the "Which issue?" sheet.** The sheet only appears when I'm leaving the entry, so by the time the issue is saved I'm on my way elsewhere. **A.** The result shows on the series overview's "Next" line only. No banner, since I'm already leaving. **B.** The banner carries over and shows on wherever I land, if that's an entry of the same series. Otherwise it's dropped. | readiness M1 |

## 🟢 Nits (grouped)

*   **API details:**
    *   `addSeries` and `addManualSeries` throw.
    *   `setIssue` strips a leading `#`, takes the list's spelling on a match, sets `progressUnit = "issue"`, and throws on a non-series or a review.
    *   Define `placeholderPosition`'s `highest`.
    *   Deadline defaults (8 s and 5 s), and whether the convenience init stays.
    *   `MetronClient` is a `Sendable` struct.
    *   The UPC path runs under `providerDeadline`.
    *   The test helper builds `MetronClient`.
    *   `.missingLogin` isn't a status code.
    *   `requestExit(for:)`'s label.
    *   Inject a `Calendar`.
    *   `currentStop.value` is the worked-out position.
    *   A non-numeric `sourceID` skips the refresh.
    *   `refreshIfStale` guards against running twice.
    *   The `ProgressUnit` doc comment.
    *   The keychain save error type and its UI.
    *   `AppServices` exposes the store and HTTP client.
*   **UI text:**
    *   Day formatting ("Dec 10", with the year when it differs).
    *   A bar line for `.noDate`.
    *   Google's Check with no key says "No key set".
    *   Stopped vs finished uses `endedReasonValue`.
    *   The bar's `mark` no-match and Enter-does-nothing rows.
    *   "Mark #N read" is disabled with no next issue.
    *   Name `.textInputSuggestions`.
*   **Checks:**
    *   M1 with no Google key.
    *   Make M2, M3, and M5 reproducible (name the UPC, the issue, and the series).
    *   M5 needs a way to mark at step CC (the overview button).
    *   Renumber M10.
    *   "Ticked" vs the control.
    *   M7's ellipsis.
    *   The CC/CD gates should say the kit tests still pass.
*   **Wording:** the gate sentence, Why lines, `currentStop` nouns, the UPC formula, the `addMark` notation, the mark stats test's expected result, the delete row's series prefix, the "instead" referent, the `remember` fallback, the note only when set, "swallows", the ISBN, the icon term, "where I am" in the spec, and decisions.md's "C1-C4" step names.
*   **Still open from round 1, noted only:** an ISBN with a price add-on falls back to title search, and a store made before C1 won't open (no app exists yet).

## egm-codebase-details (round 2)

No Blockers, 9 Major, 12 Nit. C1-C9 now match the code closely. Round 1:
CB1, CB2, CB4, CB6 (fixed a different way), CB7, CB9-CB14 fixed. CB3 and CB5
partly fixed. CB8 mostly fixed.

### Major

*   **V-C1.** C29's line list also needs v1-core 1273, 1278-1280 (the init), 1333, 1618, and 1718. 1618 and 1718 still use the deleted `.nothing`.
*   **V-C2.** `.askForIssue` isn't wired into `requestExit` (v1-core 1408-1411 only handles `.askForProgress`). `PendingExit` (1384) can't tell the sheet which mode or suggestion to use. `resolvePendingExit(.savedIssue)` should "carry out the reason" (navigate, command, or quit), not only run a command.
*   **V-C3.** `CommandParser` is pure text and can't know if the match is a series, so it can't fill `where`. Name the component that splits it. Also, `where` is a Swift keyword: rename it.
*   **V-C4.** Back/forward lives in `EntryFooterView` (v1-core 37), and `remember` lives in `CommandRunner` (v1-core 45), not `Navigator`. `remember dune` would open a book mark. Add a shared `Book.navigableEntries` helper.
*   **V-C5.** `mark`'s result can't come back through `requestExit(for: .command { })` (`() -> Void`, deferred when blocked). When blocked, `showMainWindow` hides the panel, so the message never shows. "Hide the panel's suggestions" also quietly changes `run` for every verb. Define `run`'s return and the blocked path.
*   **V-C6.** `addAnyway`, `openExisting`, `readAgain`, and `back` need meanings for series and issue picks. The C17 init drops v1-core's `query:` and `previous:`. Pass `writers: ""` explicitly.
*   **V-C7.** The series duplicate check can't reuse `duplicate(of:)`'s possible-match step: it keys on title + author and compares against every book. Only the hard match can be reused. The possible match is new code over series only. The reverse case (a collected edition flagging a series) needs handling too.
*   **V-C8.** `resume` duplicates `undoFinish` (Library.swift:157-164). Share a helper.
*   **V-C9.** "A slow Metron doesn't hold back the books" can't happen with a single `async` return. Restate it as "Metron at its deadline still returns books, with `.timedOut`", and fix line 380 to match.

### Nit

Deadline defaults and whether the convenience init stays. `MetronClient` as a
`Sendable` struct. The test helper builds `MetronClient(http:credentials:)`.
`.missingLogin` isn't a status code. `requestExit(for:)`'s label. Inject a
`Calendar` with `today`. `currentStop.value` is the worked-out position. A
non-numeric `sourceID` skips the refresh. Update the `ProgressUnit` doc
comment. The "Which text wins" list is missing entries 30, 32-36, 39, 40, and
44. Entry 46 deletes the Debug menu (and C24's items with it), so say that's
intended. Still open: ISBN + price add-on, and a store made before C1. Google
Check with no key should say "No key set".

## egm-style (round 2)

No Blockers, 5 Major, 20 Nit. Round 1's SS1-SS5 are resolved, and so are most
of its Nits.

### Major

*   **V-S1.** The "Which text wins" list (719-721) is incomplete. C entries also change v1-core entries 16, 17, 30, 32-36, 39, 40, 44, 47, and 48. Say "any v1-core entry a C entry modifies".
*   **V-S2.** The C29 rename line list (1401-1403) misses 1273 and 1333, and the line numbers drift once C29's other edits land. Say "every occurrence".
*   **V-S3.** The fixture secrets claim (724-725, 1000-1002, 546) says more than the test does. The test doesn't check the `METRON_PASS` value, and line 546 lists different strings. Calibrate the wording and add the password value.
*   **V-S4.** "Setting `Authorization` by hand works" (851-854) is untested. Say "expected to work, and M1's Metron Check confirms it", and move the fallback to M1.
*   **V-S5.** The Metron problem strings live in two places with different wording (387-392 vs C19), and no C entry gives `LookupError` messages. C17's "the problem's message" has no source.

### Nit

Gate wording (715). The CC/CD gates should also say the kit tests still pass.
Why lines (756, 769). `currentStop` nouns (779-781). The UPC check formula
(837-838). Deadline defaults (926). The `addMark` signature notation (1032).
The expected result for the mark stats test (1120). The series prefix on the
delete row (1130). The "instead" referent (1147-1148). The `remember` fallback
(1153-1154). The title-search note shows only when `metronProblem` is set
(1224). Settings check wording: "swallows", the ISBN, and a Google 429
(1251-1254). Icon term (1270, 1352, 482). "Where I am" voice (1294, 1331). M1
when there's no Google key (1337-1338). Make the manual checks reproducible
(M2's UPC, M3's issue, M5's series). Renumber M10 so the IDs follow the steps.
"Ticked" vs the control (1351). The ellipsis in M7 (1412).

## Resolution (2026-12-04)

**Status:** applied. Pedro first concluded without changes, then asked for the
fixes.

*   **E1:** A. There's no banner after the "Which issue?" sheet, and the
    result shows on the series overview's "Next" line. Logged in
    decisions.md.
*   **W1:** `resolvePendingExit(.savedIssue)` doesn't set `notice`. The
    banner only comes from the footer and the add flow's Write, called after
    the entry is selected.
*   **W2:** `run` returns a new `CommandOutcome` (`.close`, `.message`,
    `.hint`). A `mark` that can run right away shows its line. A blocked one
    closes the bar, and its result shows on the overview, with errors going
    to `lastError`.
*   **W3:** AddBookFlow keeps v1-core's `query:` and `previous:`. It defines
    `pick`, `submitManualSeries`, the duplicate actions for each kind of
    pick, `metronNote`, explicit writers, and the background refresh.
*   **W4:** saving waits at most 8 s (cover plus series detail). The list,
    and a series-search cover, come later from the refresher.
*   **W5:** `duplicate(ofSeriesNamed:metronID:)` is new code. Book and series
    possible matches are kept apart. A blank name gives `.blankTitle`.
*   **W6:** `Book.navigableEntries`, used by the footer and `remember`. Book
    marks show in the book overview.
*   **W7:** the stub list is defined (copy the list, rewrite two release
    days, keep IDs and labels).
*   **W8:** `BookMatcher.matchMark` with the 3-step split and ranking.
    `ParsedCommand` is unchanged, so there's no `where` keyword.
*   **W9:** `metron-upc-12-digit.json`, and tests for it and for
    `metron-upc-empty.json`.
*   **W10:** `requestExit` treats `.askForIssue` like `.askForProgress`.
    `PendingExit.decision` tells the sheet its mode.
*   **W11:** the precedence rule covers any modified entry, and C29 lists the
    v1-core text to change, not line numbers.
*   **W12:** the fixture test checks `Authorization:`, `key=`, and both login
    values, and the risk row matches.
*   **W13:** the `Authorization` header is "expected to work", and M1
    confirms it, with the fallback there.
*   **W14:** `LookupError.userMessage(forUPC:)` is the single home for the
    add-screen texts, and CUJ 6 matches it.
*   **W15:** `resume` shares a helper with `undoFinish`.
*   **W16:** Metron at its deadline still returns the books, with
    `.timedOut`. The lookup row is reworded.
*   **Nits:** applied:
    *   throws, `setIssue` cleanup, `placeholderPosition` highest, deadline
        defaults
    *   `MetronClient` as a `Sendable` struct, `displayDay`, the `.noDate`
        bar line, "No key set", Google 429
    *   the keychain save error, `AppServices` exposure,
        `.textInputSuggestions`, stopped vs finished wording
    *   reproducible checks, renumbered M1-M10, the CC/CD gates
    *   wording, and the "C1-C4" step names in decisions.md

    Two items are noted only, as in round 1: an ISBN with a price add-on,
    and a store made before C1.

Stage 9's one re-audit for this review has been used. From here, the tests
and manual checks in steps CA-CD catch anything left.
