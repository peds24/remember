# Stage 5: Initial Zoom Out Review (comics)

*   **Target:** [comics.md](../../comics.md), full file
*   **Context:** v1-core.md, decisions.md, longbox-README.md
*   **Reviewers:** egm-zoom-out (completed), egm-inventive-catalyst (completed)
*   **Date:** 2026-12-04

## egm-zoom-out

**Verdict: approve with changes.** No Blockers. The doc has enough context and
targets the real problem (notes lost between monthly issues). It keeps the
app's "only what I'm reading now" scope and leaves Longbox's backlog out.
Marks, the next-issue prompt, and the Keychain all come from Pedro's
2026-12-04 calls, so they aren't flagged as YAGNI.

### Major

**Z1. Entries store a list position that's really cached data, so a refresh rewrites saved notes.** Lines 215-243, C10 `replaceIssueList` (808-810), Alternative E (440-446).
*   The issue list is "a cache, not the source of truth" (203), but each entry copies its position from that cache into `progressValue` (230).
*   Every refresh rewrites `progressValue` on old entries (236-238, 808-810).
*   An issue that drops out of the list leaves a value that matches nothing (238).
*   Hand-typed issues mix two number systems: `guessPosition("15")` gives 15, which on a series with #0 or annuals is a different issue.
*   With sync, the bulk rewrite edits many records at once.
*   **Simpler:** store only `progressLabel` plus `progressSourceID`, and work out the position when it's read from the current list (by ID, then by label). The newest stopping point is already picked by `createdAt`. Alternative E's rejection reason ("a third field") needs rewriting either way.

**Z2. The next-issue trigger doesn't hold together, and the network refresh sits in Navigator.** Lines 126-131, 264-282, C13 (857-874).
*   The check runs after "leaving a session entry whose issue was set" (264-265), but CUJ 2 and decisions.md say the entry "stays open", and C13 says navigating clears `notice` (871). If leaving is the trigger, the banner is set and cleared by the same navigation and never shows.
*   **Fix:** the trigger is accepting the issue in the footer (`setIssue`) or saving a mark, used the same way in CUJ 2, Next issue, and C13.
*   Navigator now does network refreshes (863-867), where before it only held selection and the exit guard. **Simpler:** one step (refresh if stale, then `NextIssueCheck`) that the app calls after a stopping point is saved. Navigator only holds `notice`. The three refresh paths (overview open 950, `didLogIssue` 864, the Refresh button 365) all call that one step.

**Z3. The command bar gains follow-up questions that an earlier decision ruled out.** Lines 276-278, 347-349, C22 (1000-1009).
*   decisions.md ("Adding a book happens in the main window") and v1-core (352-356) keep the bar to a text field plus suggestions, because it hides when it loses focus.
*   C22 adds "Read to page?" with a number field, and "#16 is out. Start it? ⏎" with a 3 s auto-close, which may also wait up to 8 s on a Metron refresh.
*   **Simpler:** `mark <book>` with no page does nothing on Enter (like an empty `finish`). After a series mark, the bar shows one line from the cached list, with no refresh ("Marked #15 · #16 is out"). Starting the next issue goes through `write` or the banner.

### Nit

*   **Z4.** `format = "series"` repeats `progressUnit == "issue"` (198-200, 207, 334), so the two can disagree. Derive `isSeries` from the unit, or add a rule that they agree.
*   **Z5.** RememberKit's dependency rule changes (it now imports Security for the Keychain, C7). C25 should update v1-core's package rule.
*   **Z6.** `@Attribute(.externalStorage)` on `issueList` (203, 577) is meant for big blobs. A few hundred items is tens of KB. Leave it inline.
*   **Z7.** Splitting the issue off a trailing number catches titles that end in numbers (`x-men 97`, `batman 66`) (882-884). Split only on `#` for series. A trailing number stays fine for books.
*   **Z8.** Reuse `Library.duplicate(of: BookCandidate)` by mapping `SeriesCandidate` into that shape, instead of a second overload (811-813).
*   **Z9.** The Lookup section's method lists (295-311) repeat C6/C8. Keep exact signatures in the implementation plan only.
*   **Z10.** The Settings "Check" buttons (319-320, C16) are new UI no decision asked for. Optional, but keep them if M1 depends on them.

### Reuse confirmed

`withDeadline`, `downloadCover`, `queryURL`, `decode`, `StubHTTPClient`, the
`HTTPClient` headers extension, `UPC` following `ISBN.normalize`, and the
`unknown(String)` enums.

## egm-inventive-catalyst (Mode: REVIEW)

The core design removes contradictions rather than splitting them: the series
is the tab, marks are entries, and "where I stopped" stays one rule. Three
Major false compromises and two Nits, all advisory.

### Major

**IC1. Storing derived positions on entries (same root as Z1).** Lines 215-243, C4 `guessPosition` (615-617), C10 (798-810), C14 (893-895).
*   `replaceIssueList` only fixes entries with a `progressSourceID`. A series added while the list fetch failed (allowed at 893-895) keeps guessed positions forever. With a #0 or an annual before #14, "out since" counts issues already read, and the overview grouping is wrong.
*   Under sync, a daily refresh rewrites many `Entry` records on every device.
*   **Resolution (Inversion):** identity (`progressSourceID`, else `progressLabel`) is the truth. Position is computed when read, from the current list. `progressValue` stays as a snapshot and fallback, so the "two plain fields" rule and the exit guard don't change. `replaceIssueList` only swaps the cache.
*   **Liabilities:** stats and grouping decode the list (cache it per book, keyed on `issueListFetchedAt`). A duplicate label in one series needs the stored value as a tiebreak.

**IC2. A fresh next-issue answer costs a network wait, and long series may never refresh.** Lines 275-278, 863-867, 298-299/713-716, C22 (1004-1009), CUJ 4.
*   After `mark` from another app the bar can hang up to 8 s.
*   A full re-download of up to 20 pages inside one 8 s deadline can time out every time on a long series. `issueListFetchedAt` doesn't move, so every mark retries and fails, and "the old list is used" becomes "never refreshed".
*   **Resolution:** run `NextIssueCheck` right away on the cached list and refresh in the background, updating `notice` only if the answer changes. Refresh current series at launch or once a day. Make the refresh incremental (newest pages only), and keep pages already fetched when the deadline hits.
*   **Liabilities:** a banner can change after it shows. Background requests spend Metron quota. Incremental merges need a periodic full rebuild.

**IC3. Keychain prompts after every update are treated as unavoidable.** Lines 321-322, 470-478, C16 (930-931).
*   Keychain access checks the code-signing identity, and ad-hoc signing changes it every build. A paid account isn't the only fix: a **stable self-signed code-signing certificate** in Pedro's login keychain keeps the identity the same across releases, so one "Always Allow" lasts. No $99, and no change to Gatekeeper (still not notarized). It also shrinks v1-core's login-item and sandbox lock-out risks.
*   **Liabilities:** the certificate has to be backed up. Release builds need a fixed `CODE_SIGN_IDENTITY` set outside the public `project.yml`. Cask builds happen on the machine that holds the cert. Contributors' own builds stay ad-hoc.

### Nit

*   **IC4. Metron rate limits.** A 429 is treated as a plain failure (293, 304-305), while the design spends Metron requests freely: every title search also hits Metron, a UPC lookup sends up to 6 requests, and refreshes run on every overview open and every mark. **Resolution:** on a 429, honor `Retry-After` (or a fixed cool-down), skip Metron until then, and show "Metron is busy, try again in a minute". Optionally only search Metron when asked.
*   **IC5. Collected editions and Metron (unverified).** Alternative J was rejected because the book APIs don't give the series or the range. As far as the reviewer knows, Metron catalogs trades with an ISBN and a "reprints" list. If so, when a trade is finished the app could offer "Mark Absolute Batman #6 read?". The trade stays its own tab. Needs checking against the live API.

### Not flagged (balanced as written)

Series as tab plus marks as entries (Alternatives B, C, D), keeping `Book`,
folding into V1 before shipping, barcode check digits, and the banner over a
sheet.
