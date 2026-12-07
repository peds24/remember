# Consolidated Review Report: comics.md

*   **Target:** [comics.md](../../comics.md) (FeatureRange 1-517, DetailedRange 518-1045)
*   **Context:** v1-core.md, decisions.md, longbox-README.md (saved from github.com/peds24/longbox)
*   **Mode:** consolidated (stages 5 → 9, no checkpoints)
*   **Date:** 2026-12-04
*   **Stage reports:**
    *   [zoom_out_report.md](./zoom_out_report.md)
    *   [comprehension_report.md](./comprehension_report.md)
    *   [critic_report.md](./critic_report.md)
    *   [intermediate_zoom_out_report.md](./intermediate_zoom_out_report.md)
    *   [implementation_readiness_report.md](./implementation_readiness_report.md)
*   **Failed reviewers:** none (11 of 11 ran)

## Verdict

**Not ready to build.** The core model holds up, and every reviewer said so:
the series as the tab, marks as entries, and "newest stopping point" as the one
rule. The problems come down to:

1.  One data choice every reviewer flagged: entries store a list position
    that's really cached data.
2.  A next-issue flow that contradicts itself (the banner can never show).
3.  Several gaps where this plan meets v1-core's step 3-6 types, which don't
    match the names the plan uses.
4.  A missing risks and NFR update.

Stage 8 checked the requested fixes for bloat. The result is a shorter doc,
not a longer one.

## Decisions needed from Pedro

Each of these changes behavior or changes a logged decision, so they aren't
applied without a call.

| # | Question | Options | Raised by |
| --- | --- | --- | --- |
| **Q1** | **How an issue is stored.** Today each entry stores its position in the cached Metron list, and a refresh rewrites old entries. | **A.** Store the issue's label and Metron ID only, and work out the position from the current list when needed. A refresh never touches entries, and hand-typed and failed-fetch entries fix themselves once a list exists. This changes the wording of the decision "Issue numbers are a label plus a spot in the list". **B.** Keep the stored position and accept the rewrites, the guessed-position drift, and the sync churn. | Z1, IC1, D5, D13, IZ3 |
| **Q2** | **Next-issue timing.** | **A.** Check against the cached list right away, when the issue is saved (accepted in the footer, or a mark). Refresh only when opening the series overview (over 24 h old), on "Refresh issues", and on add. An issue released since the last refresh can be missed until then. **B.** Refresh first (up to 8 s wait), then check. | Z2, IC2, D2, D8, IZ1, IZ2, CB12 |
| **Q3** | **Writing about the suggested issue and leaving without accepting it.** decisions.md says it "counts once I accept it or write something". The plan says the "Which issue?" sheet opens. | **A.** Writing counts as accepting, and it's saved silently. **B.** The sheet opens, filled in. | CP1, S3, D3, IZ6 |
| **Q4** | **Picking a stopped series back up.** Today scanning it says "You finished this. Read again?", and Read again starts over with no stopping point. | **A.** Offer "Resume", which reopens the newest reading where it was. **B.** Read again, carrying the last stopping point over. | D4, IZ5 |
| **Q5** | **A catch-up note about an older issue** (mark #15, then write about #14) moves "where I am" back to #14. | **A.** Accept it as a known limit (books already work this way). **B.** Series use the furthest issue instead of the newest. | D6 |
| **Q6** | **The command bar.** The plan adds follow-up steps to the bar ("Read to page?", "Start #16? ⏎", up to an 8 s wait), against "the bar is just a text box". | **A.** Keep it a text box: `mark dune` with no page does nothing on Enter, and a series mark shows one line ("Marked #15 · #16 is out"). Starting the next issue goes through `write` or the banner. **B.** Keep the follow-up steps. | Z3, D18, IZ4, R4 |
| **Q7** | **Finish on a series.** | **A.** Finish works as for a book (review and rating), and Stop reading ends with no review. Both stay. **B.** A series only has Stop reading. | CP4, S5 |

## 🔴 Blocker

| # | Task | Raised by |
| --- | --- | --- |
| **T1** | **Define the issue version of the exit-guard sheet.** v1-core's `ExitDecision` is `.leave`, `.deleteThenLeave`, or `.askForProgress`, and `PendingOutcome.saved(Int, raisingTotal:)` can't carry a label. Add `ExitDecision.askForIssue(suggested: String?)` and `PendingOutcome.savedIssue(String)`, say how `resolvePendingExit` calls `Library.setIssue`, and say what `StoppedAtSheet` calls. Put the guard changes in one 3-bullet list under Required progress (mark → leave; a series with text and no issue → ask for the issue; issue label rules: not blank, any text). Add `mark` and the banner's Start to the ways of leaving. | R-B1, CB5, ST4, D7 |

## 🟡 Major

| # | Task | Raised by |
| --- | --- | --- |
| **T2** | Apply Q1. | Z1, IC1, D5, D13, IZ3 |
| **T3** | Apply Q2, with **one trigger** (a stopping point saved on a series) and **where the result shows**: the entry view banner, one line in the command bar, and the overview's "Next" line. Name the callers (footer `setIssue`, `resolvePendingExit`, `CommandRunner` after `addMark`, AddBookFlow `markRead`/`write`). Move the refresh out of `Navigator` into one `IssueListRefresher` step that the app calls. `Navigator` only holds `notice`. Inject `today`/`Calendar`. | Z2, IC2, D2, CP2, ST6, R5, CB6, IZ1, IZ2 |
| **T4** | Apply Q3 in CUJ 2, the Command bar section, and decisions.md. | CP1, S3, D3 |
| **T5** | Apply Q4: add a CUJ 7 and a manual check M10, and add the stopped-series branch to the duplicate check. | D4, IZ5 |
| **T6** | Apply Q6 in C22 and the Next issue section, and fit `mark` into `CommandRunner.run`: which steps it skips, and what it shows on a `LibraryError`. | Z3, D18, IZ4, R4 |
| **T7** | **Risks and NFRs, shrunk.** In C25, update v1-core's NFRs ("only book lookups", "No accounts", the 16 s worst case, now with the parallel Metron search) and add risk rows for: Metron down or a 429 (fall back to by hand, "Metron is busy" message), keychain prompts after updates (accepted), the login in fixtures (a test that fails on `Authorization` or `key=`), and the Google 429 risk now mitigated by the key. State that `LookupError` never carries a URL or header. A keychain Deny = no login. | ST1, D1, D12, IC4, IZ §2 |
| **T8** | **Reconcile with v1-core's step 3-6 types.** Add a precedence rule ("where a C entry and v1-core entries 18-21, 24, 37, 45 differ, the C entry wins") and fix the names: `CommandVerb.mark` plus `ParsedCommand.where` (and four candidates → five), `LookupService`/`LookupResults` (Equatable; the old enum is deleted; `isEmpty` ignores `metronProblem`), and the `Navigator` init. List v1-core lines 256, 423, 1281-1282, 1462, 1612, 1777, and 2282 for C25. | R2, R3, CB2, CB3, CB7, CP10, Z9 |
| **T9** | **List every existing test that changes:** `ValuesTests` ("issue" is no longer unknown, so use "volume"), the `GoogleBooksClientTests` init, `BookLookupServiceTests` → `LookupServiceTests` with rewritten assertions, `StubHTTPClient` (a separate headers log), and `LibraryTests`. | R1, CB1, CB2, CB-N1, N2 |
| **T10** | **Specify the AddBookFlow API:** state payloads for series and issues (`.duplicate` holding a `SeriesCandidate` or `IssueCandidate`), what `results` holds (`LookupResults`, one screen with Series above Books, no separate `.seriesResults`), `answerIssue(_: IssueAnswer)` with `write`/`markRead`/`notNow`, `logIssue`, manual-series submit with its duplicate check, and the `chooseUnit(_:chapterCount:isComic:)` signature. Error states: `.needsMetronLogin` and `.metronRejectedLogin` on a UPC. A UPC timeout or error → empty results plus a "Couldn't reach Metron" note. A title search with any `metronProblem` → books plus a one-line note. Several issues from a 12-digit UPC → pick from the results list. | R12, R13, CB8, CP6, D9 |
| **T11** | **Mark and label rules:** `addMark(label: nil)` on a series uses `issues.next(after:)`. With no list it throws `.issueNeeded`, and the caller asks. `setProgress` on a series throws `.useIssue`. Add `errorDescription` text for every new case in `LibraryError.swift` (now in the file list). `write` from `.askIssue` sets `progressSourceID` from `metronID`. | R6, R7, CP5, CP19, SS3, CB14, N11 |
| **T12** | **Series data gaps:** `IssueList.Item` gains `coverURL`, and a series from a search uses the first issue's cover with writers `""`. `SeriesCandidate.name` strips the trailing " (year)" from the list's display name (confirm against the fixture). List `seriesDetail`'s mapping and drop `volume`. Add `Library.updateSeries(_:title:publisher:)`. | R9, R10, R11, CB9, CB10, CB14 |
| **T13** | **The time zone bug:** parse Metron dates as calendar days in the local time zone (or compare everything in UTC; pick one), and add a non-UTC test to `NextIssueCheckTests` and `IssueListTests`. | CB11, D19 |
| **T14** | **`issueList` paging budget:** the refresh gets its own deadline (30 s), separate from the 8 s lookup. If it fails partway, keep the old list (or none, on first add). State the page size from the fixture, and drop the 20-page cap or say what's kept. | CB12, D8, CP11, IC2 |
| **T15** | **Series possible-match key:** title only, normalized as in v1-core, and compared only against books with `format == "series"`. Reuse `duplicate(of:)` by mapping the candidate. | R8, D11, Z8 |
| **T16** | **Marks in navigation:** back/forward and `remember` skip marks. "Delete mark" lives in the overview row's context menu and the sidebar row (C17, C18). | R15, D7 |
| **T17** | **Manual checks that can run:** add Debug menu items ("Add by UPC", "Add by ISBN", "Load stub issue list: next out / next later") so M2, M3, M4, and M6 run at the C3 gate. M1 expects 2 items (3 with a Google key). | R16, SS2, CP-M3/M4 |
| **T18** | **Swift 6 Sendable:** `InMemoryCredentialStore` uses `Mutex`. `KeychainCredentialStore` is stateless and `Sendable`. Keychain details: legacy keychain (no data-protection), add or update on duplicate, not-found counts as a successful delete, `kSecMatchLimitOne`. | CB13, N1, CB-N6 |
| **T19** | **Fix the build order prose** to match the table, and rename the steps CA-CD so they don't clash with entries C1-C26. | CP3, CP8, SS1 |
| **T20** | **Alternatives:** link each to its decisions.md anchor, rewrite E's reason after Q1, merge L and M, cut D and N to one line, and mark G's Comic Vine claim as unverified. | ST2, D14, D16, D17, S6, S20, Z1 |
| **T21** | **Drafting calls:** relabel them "(approved 2026-12-04)", drop "Easy to turn off in review", and log the three calls missing from decisions.md (list sort order, list as one JSON field, finish on a series). Mark the icon and series-ID calls in the doc. | S1, S2, ST5 |
| **T22** | **Diagram:** mark the new components, and draw the credentials arrow to Google too. | ST3 |

## 🟢 Nit

| # | Task | Raised by |
| --- | --- | --- |
| **T23** | Delete the method signatures from the design-side Lookup section, since C6/C8 own them. This also fixes the name drift. | Z9, CP10 |
| **T24** | Derive `isSeries` from `progressUnit == "issue"` and keep `format` for book vs collected, or state that they must agree. | Z4 |
| **T25** | Drop `.externalStorage` on `issueList`. | Z6 |
| **T26** | Series: split `where` only on `#`. Books keep the trailing number. Cover `mark 1984` and `catch-22`, and `mark` matches current reads. | Z7, N5 |
| **T27** | Add `Security` to v1-core's RememberKit dependency rule in C25. | Z5 |
| **T28** | A one-line glossary pointer to v1-core (Reading, EntryExitGuard, unit step, Navigator, `remember`, "day N", hard and possible match). | CP7 |
| **T29** | Wording: "comes out Dec 10", "position" vs "current issue", one term each for stopping point / issue list / collected edition, "local calendar day", fix the UPC routing row (redundant 12+5, list the 13/18-digit forms, precedence), the "Comics are where forgetting hurts most" claim, Pedro vs I, line 129's wrap, the 306-307 code span, and "Longbox already uses Metron's API" in place of "proven". | CP13, CP15, CP16, CP17, CP18, S4, S7-S19, ST7-ST14, D19 |
| **T30** | Implementation-plan wording: name `currentStop` as the helper, "failures are tolerated" → nil fields, guessPosition labels, UPC wording, "first 5 results", the writers fallback, "unchanged from step 2", one fixture-secret rule with the exact grep, "24 h", a Why line at 896, the icon, "thin rows", "5 labels each side", define the button labels ("Write", "Just mark it read", "Not now") and confirmation texts, number the M7-M9 entry, and drop "(done)". | SS4, SS5, CB4, style nits, N3, N6, N7, N8, N10, N12 |
| **T31** | A Future Improvements list: camera scanning, a stable self-signed signing certificate (IC3), and trades marking their collected issues read (IC5). | IC3, IC5, IZ §4 |
| **T32** | Small API notes: `IssueList` re-sorts on decode, `addBook(format: .series)` is a precondition failure, only `MetronClient` maps 401, the URLSession `Authorization` note, the stale "No API key" comment, cancellation → `metronProblem`, one failed detail request drops only that issue, and a pre-C1 on-disk store won't open (no app exists yet). | N3, N4, CB-N3-N11 |

## Declined (with reason)

| Finding | Why not |
| --- | --- |
| IC2 background, launch, and incremental refresh | Premature for one reader. Q2 A covers the real problem. |
| IC4 rate-limit budgets, Retry-After, cool-down state | A few requests per action. A "Metron is busy" message is enough (T7). |
| D12 scrubbing credentials from logs | RememberKit has no logging, and `LookupError` carries no URL. The fixture test stays (T7). |
| ST1/D1 as a separate Risks section | Shrunk to edits of v1-core's existing sections (T7). |
| ST3 seven more diagram boxes, ST8/ST12/ST15 format ceremony | Ceremony. Only T22 is kept. |
| D11 linking a manual series to Metron later | YAGNI for v1. |
| IC5 Metron trade data | Unverified. Moved to Future Improvements (T31). |
| D20 non-US 18-digit EAN, ISBN + price add-on | Falls back to title search. Fine for one US reader. |
| IC3 self-signed signing certificate | A release decision for v1-core, not comics. Moved to Future Improvements (T31). |
| Z10 Settings "Check" buttons | Kept: M1 uses them, and R14's details go in C16 (Google checks through `GoogleBooksClient` directly, using saved values, with listed messages). |

## Traceability matrix

| Raw finding | Task |
| --- | --- |
| Z1, IC1, D5, D13, IZ3, D16 | Q1 → T2, T20 |
| Z2, IC2, D2, D8, CP2, ST6, R5, CB6, IZ1, IZ2 | Q2 → T3 |
| CB12, CP11 | T14 |
| Z3, D18, IZ4, R4 | Q6 → T6 |
| CP1, S3, D3, IZ6 | Q3 → T4 |
| D4, IZ5 | Q4 → T5 |
| D6 | Q5 |
| CP4, S5 | Q7 |
| R-B1, CB5, ST4, D7 (guard part) | T1 |
| ST1, D1, D12, IC4 | T7 |
| R2, R3, CB2, CB3, CB7, CP10, Z9 | T8, T23 |
| R1, CB1, CB-N1, CB-N2, N2 | T9 |
| R12, R13, CB8, CP6, D9 | T10 |
| R6, R7, CP5, CP19, SS3, CB14 (errors), N11 | T11 |
| R9, R10, R11, CB9, CB10, CB14 (update) | T12 |
| CB11, D19 | T13 |
| R8, D11, Z8 | T15 |
| R15, D7 (nav part) | T16 |
| R16, SS2 | T17 |
| CB13, N1, CB-N6 | T18 |
| CP3, CP8, SS1 | T19 |
| ST2, D14, D17, S6, S20 | T20 |
| S1, S2, ST5 | T21 |
| ST3 | T22 |
| Z4, Z6, Z7, N5, Z5, CP7 | T24-T28 |
| CP13-CP18, S4, S7-S19, ST7-ST14 | T29 |
| SS4, SS5, CB4, N3, N6-N10, N12, style nits | T30 |
| IC3, IC5 | T31 |
| N4, CB-N3-N11 | T32 |
| CP9, CP12, CP14, R14, Z10 | T7 (429 note), T30, Declined (Z10) |

## Resolution (2026-12-04)

**Status:** applied. See [goldfish_review_report.md](./goldfish_review_report.md).
Pedro's calls: Q1 A, Q2 A, Q3 B, Q4 A, Q5 B, Q6 A, Q7 A. T1-T32 were applied
to comics.md, and the declined items stay declined. This was a consolidated
run, so there was no re-audit.
