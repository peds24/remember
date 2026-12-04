# Stage 6: Comprehension Test (comics)

*   **Target:** [comics.md](../../comics.md). FeatureRange 1-517, DetailedRange 518-1045
*   **Context:** none (the document alone)
*   **Reviewer:** egm-comprehension (completed)
*   **Date:** 2026-12-04

## FeatureRange (lines 1-517)

**What this proposes**
Remember is a personal Mac app for keeping reading notes. This design adds comics to its first release (v1), which was meant to cover books only. A comic series becomes a tab, like a book. Progress is tracked by issue, using the label printed on the issue ("#14", "Annual 1") plus its position in an issue list fetched from Metron, a comics database. A new kind of entry called a "mark" moves your place forward without any text. After you record a new issue, the app checks the cached list: if the next issue is out, it asks whether to start it; if not, it shows the release date. You find single issues by typing the 17-digit UPC barcode, which goes to Metron. You find collected editions (trades) by ISBN or title through Open Library and Google Books. A trade is tracked like a book, by pages, in its own tab. The Metron login and an optional Google Books key are stored in the macOS Keychain and entered in a Settings Accounts tab. They are never in the repo or the build.

**How the existing system works, per this document**
A SwiftData model of Book, Reading, and Entry lives in a shared package called RememberKit. Entries have a kind (session or review). "Where I stopped" is the newest entry, by creation time, that has a stopping point in the book's unit (pages or chapters). An entry with no text is thrown away. Lookup today is a `BookLookupService` that tries Open Library and then Google Books by ISBN or title, with an 8-second per-provider deadline, through an `HTTPClient` protocol. There is a command bar with add, write, remember, and finish commands, an `AddBookFlow` that includes a "unit step", and an `EntryExitGuard` that controls leaving an entry. Build steps 1 and 2 of the v1-core plan are done. Step 3 and later steps are not.

## DetailedRange (lines 518-1045)

**What this proposes**
The work comes in four steps, C1 to C4, fitted into the v1-core build order. C1 (Kit data and lookup) adds:
- the new enum cases and a `BookFormat` type
- the new schema fields, still at schema version 1.0.0
- a pure `IssueList` type that sorts issues, finds positions, counts "out since", and guesses positions
- a `UPC` normalizer with check-digit validation
- headers on `HTTPClient` and the Google key in Google requests
- a `CredentialStore` protocol with Keychain and in-memory versions
- a `MetronClient`, and `LookupService` (replacing `BookLookupService`) that routes queries by ISBN, UPC, or title
- recorded Metron fixtures

C2 (Kit logic) adds the Library methods for series, marks, and issues, a pure `NextIssueCheck`, issue stats in `BookStats`, Navigator and exit-guard support for the next-issue banner, the `mark` command, and the series and issue states in `AddBookFlow`. C3 adds the app UI: the Accounts settings tab, icons, the series overview, the issue field in the entry footer, the banner, and the add screen, gated by manual checks M1-M6. C4 adds the `mark` command in the command bar and doc updates, gated by M7-M9.

**How the existing system works, per this document**
RememberKit has `Values.swift` enums that store strings with an `unknown(String)` fallback, a `RememberSchemaV1` schema, `Model+Helpers`, a `Library` class through which every data change goes (with `setProgress` and duplicate detection that has "hard" and "possible" matches), and a step-2 lookup layer with a cancellation rule. Several files the doc modifies do not exist yet: `BookStats`, `EntryExitGuard`, `Navigator`, the `Command*` files, and `AddBookFlow` are created in v1-core step 3, `AppServices` in step 4, and `CommandRunner` in step 6. Tests use a `StubHTTPClient` and JSON fixtures. A DEVLOG records each build session.

## Findings

### Major

*   **CP1.** CUJ 2 (128-131) says a suggested issue is saved once I "accept it or write something and leave". "Suggested, not saved" (351-356) says writing and leaving opens the "Which issue?" sheet instead. Which is it?
*   **CP2.** The next-issue check runs on *leaving* an entry (264), the banner sits in the entry view (280-282), and C13 clears `notice` on navigation (871). CUJ 2 says the entry "stays open". The order of leave, set, and clear isn't explained. (Same as Z2.)
*   **CP3.** The build order's prose (524-525) says C2-C4 run with v1-core steps 3, 5, and 6. The table says 3, 4-5, and 6-7. C15 changes a file created in step 4.
*   **CP4.** Finish versus Stop reading on a series (365-372, 948-949). Is it one action or two? The overview list (365) has no Finish, but C18 (948) has both.
*   **CP5.** `addMark` needs a label for issues, but no component is named for working out the next label when `mark <series>` has no `where`. The same goes for a hand-added series with no list, and for `write <series>` suggestions.
*   **CP6.** A 12-digit UPC "can return several issues" (292) and fetches up to 5, but the add flow goes straight to `.askIssue` with one issue (328, 892-896). What does the user pick from?
*   **CP7.** These v1-core terms are used but never explained: `Reading`, `EntryExitGuard`/"a mark always leaves", blank-session cleanup, the unit step, `Navigator`/back-forward order, `remember`, "day N", hard/possible matches, and "v1-core step N". Add a short glossary linking to v1-core.

### Nit

*   **CP8.** "C1-C4" names both the build steps and the first four entries. Rename the steps (for example CA-CD) or the entries.
*   **CP9.** "The iOS build check" (530) is never described.
*   **CP10.** Names differ between the plan and the entries: `LookupResult` (310) vs `LookupResults` (726), `issue(id:)` (296) vs `seriesDetail(id:)` (711), and `CredentialStore` properties (315) vs `get`/`set` with `CredentialKey` (675-679).
*   **CP11.** `issueList` follows `next` "so a long series isn't cut off" (298), but C8 caps it at 20 pages (715). State the cap and what happens when it's hit.
*   **CP12.** A 429 "falls through" (304-305), but a UPC query has nothing to fall through to. What does the user see?
*   **CP13.** The routing table (288-293) leaves out the 13- and 18-digit leading-0 forms (C5, 639). "17 digits, or 12 + 5" is redundant once spaces are stripped.
*   **CP14.** Line 248 puts "Mark #N read" in the entry footer, but C19 (954-957) has no such action.
*   **CP15.** "#15 is out Dec 10" (130, 271) reads as already released. Use "comes out Dec 10".
*   **CP16.** "Keeps sync simple" (221) next to the Non-Goal "No sync" (96). Link it to Goal 8.
*   **CP17.** "Hand-typed" (229, 240) really means "not found in the Metron list".
*   **CP18.** "The brainstorm" (36) is undefined, and the doc switches between "I" and "Pedro".
*   **CP19.** How `setProgress` on a series "tells the caller" (815-816) isn't stated. Which error?
