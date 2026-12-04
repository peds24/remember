# Stage 7: Critic Review (comics)

*   **Target:** [comics.md](../../comics.md), FeatureRange lines 1-517
*   **Context:** v1-core.md, decisions.md, longbox-README.md
*   **Mode:** single pass (consolidated run)
*   **Date:** 2026-12-04

## egm-style

No Blockers, 7 Major, 13 Nit.

### Major

*   **S1.** The status line (4) and the "(drafting call)" markers (195, 217, 220, 250-253, 259, 272, 281, 371) are out of date: Pedro approved these calls (107, decisions.md). Mark them "(approved 2026-12-04)", and take the tool command out of the status line.
*   **S2.** "Easy to turn off in review if not wanted" (252-253) is left over from drafting. Drop it.
*   **S3.** CUJ 2 (127-129) says writing and leaving saves the suggested issue. 351-356 say it opens the "Which issue?" sheet. decisions.md repeats the CUJ wording. (Same as CP1.)
*   **S4.** "Position" means the list index at 218 and 386, but the label at 384. Rename the stat to "current issue".
*   **S5.** The Finish paragraph (369-372) contradicts itself: Finish is "Stop reading in practice", yet it asks for a review, and Stop reading has none. Give one rule and a concrete reason (a cancelled or concluded series has a last issue).
*   **S6.** Comic Vine's rejection rests on "as far as I know it has no UPC search" (459). Check it or say it's unverified.
*   **S7.** "Nothing in tracking a series needs Metron … apart from next-issue dates" (397-398) overstates. "Out since", suggestions, and refreshes all use Metron's data. Reword: nothing blocks writing or marking, and the rest uses the last cached list.

### Nit

*   **S8.** "Comics are where forgetting hurts most" (36) and "the main reason for the app" (407) overstate decisions.md's "especially with comics". Also cite decisions.md, not the unlinked brainstorm.
*   **S9.** The voice switches to "Pedro" at 100 and 107. 516 has no subject.
*   **S10.** "Metron's is proven in Longbox" (460): Longbox's TypeScript doesn't carry over, only its use of the API does.
*   **S11.** "Too weak for the next-issue check" (453): name what fails.
*   **S12.** "Pages work" (495): say what works.
*   **S13.** Filler "actually" and "just" (501-502).
*   **S14.** "decisions.md leans against things popping up" (281-282) points to the login decision. Cite the banner call itself.
*   **S15.** "Comes out later" (130-131, 271) is ambiguous. Say "has a date after today".
*   **S16.** CUJ 5 (154) reads as if Google is only used with a key. It's the fallback, and the key is added when set.
*   **S17.** Goal 8's "need no migration later" (80) can't be checked. Limit it to "no migration before the first release".
*   **S18.** "17 digits, or 12 + 5 digits" (291) is the same input once spaces are stripped.
*   **S19.** Terms drift: spot / stopping point / where I stopped / where I am; trade / collected edition; issue list / cached list / the list. Pick one each.
*   **S20.** Alternatives D and N repeat themselves, and N's "Rejected by author: approved keeping `Book`" reads backwards.

## egm-structural

Does not pass the feature-spec standard yet: 1 Blocker, 5 Major, 9 Nit.
Headings are nested correctly, and there are no broken fences or tables.

### Blocker

*   **ST1. No Risks & Mitigations, and no Non-Functional Requirements** (whole of lines 1-517). v1-core has both, and comics add new risks:
    *   the Metron password in the Keychain, with prompts after ad-hoc updates
    *   the Google key in the query string
    *   Metron outages and 429s
    *   `issueList` paging against the 8 s deadline on 1000+ issue series
    *   stale or guessed positions
    *   `RememberSchemaV1` changed in place after step 1 was merged, so an existing dev store may fail to open
    *   v1-core's Google 429 risk now has a new mitigation

    Add a Risks table in v1-core's format and a short NFR section covering privacy and performance.

### Major

*   **ST2.** The alternatives (400-516) have no decisions.md links, uneven Pros/Cons (L has neither; D, F, H, K, M have no Pros), and rationales that restate the choice (L, M, B, N). G rests on an unverified claim. Use one block format for every alternative and link each to its decision.
*   **ST3.** The architecture diagram (168-186) doesn't show new versus existing pieces. It leaves out `NextIssueCheck`, `KeychainCredentialStore`, Settings → Accounts, `mark` → `Library`, `CommandRunner`, `Navigator`/`EntryExitGuard`, and `BookStats`. The credentials arrow only reaches Metron, and Google reads it too. `AddBookFlow` sits above `Library` as if all writes go through it. `--<` isn't explained.
*   **ST4.** `EntryExitGuard` changes are spread over three sections (254-255, 351-356, 374-379). Consolidate them under Required progress as an updated state → result table, add `mark` to the ways of leaving, and replace "Rules for the number" with rules for issue labels.
*   **ST5.** Drafting calls and decisions.md don't line up. Marked here but not in decisions.md: the list sort order (217), the list as one JSON field (220), and `finish` on a series (371). In decisions.md but not marked here: the built-in icon, and matching on the Metron series ID.
*   **ST6.** The next-issue prompt has no defined place when the mark comes from the series overview (CUJ 3, 365), where there's no entry view and no command bar.

### Nit

*   **ST7.** Line 129 runs past the wrap. CUJ 2's Then packs two branches into one paragraph.
*   **ST8.** The Book and Entry tables use different columns. Value changes (`"issue"`, `"metron"`, the `format` enum) are in prose only. Cached item field types aren't given.
*   **ST9.** The routing table is redundant at 291, and row precedence isn't stated (a 13-digit code that isn't 978/979).
*   **ST10.** An inline code span breaks across lines 306-307.
*   **ST11.** Missing links: to the implementation plan (31), to v1-core Alternative G (437), and to the v1-core sections being changed.
*   **ST12.** Only one "changes to v1-core" heading says so. The section order differs from v1-core's.
*   **ST13.** Bold styling of the drafting-call markers is inconsistent, and so is Goal 6.
*   **ST14.** The voice switches to "Pedro" (100, 107).
*   **ST15.** No Additional Resources or Future Improvements section. The v1-core sections that go stale (its Comics non-goal and future item) aren't named in the design part.

## egm-design

Not ready: 1 Blocker, 13 Major, 6 Nit. The problem, goals, non-goals, and
CUJs are clear, and the alternatives cover the main questions.

### Blocker

*   **D1. No Risks & Mitigations, and no NFR update** (same as ST1). v1-core's NFRs no longer hold: "No accounts", "the only network calls are book lookups and cover downloads", and a 16 s worst case. Cover rate limits, credential leaks into fixtures and logs, Keychain prompts, position drift, and sync churn.

### Major

*   **D2. The next-issue trigger and placement contradict each other** (129-131, 264-282). Once I've left there's no entry view to show the banner on. The refresh delay isn't defined either. Pick one trigger and say where the result shows in each leave case. (Same as Z2, CP2.)
*   **D3. Two rules for a suggested issue on leave** (128-129 vs 351-356, decisions.md). (Same as CP1, S3.)
*   **D4. Stopping and resuming a series loses my place** (330-333, 369-372). Scanning a later issue of a stopped series hits "You finished this on <date>. Read again?". Read again starts a new Reading with no stopping point, so the next issue is undefined and "out since" counts the whole list. Define how a series resumes (reopen the newest Reading, or carry the stopping point over) and add the stopped-series branch to the duplicate check.
*   **D5. The rules for issue positions and labels are incomplete** (215-243, 247-249, 367-368). Is typed "15" matched to the list? Hand-typed positions use a different scale from list positions. "Last position + 1": last of what? There's no next-issue rule without a list. Where do nil dates sort? A dropped issue keeps a value that now points at another issue.
*   **D6. "Newest by createdAt" moves my spot backward** (232-234). Marking #15 and then writing a catch-up note about #14 drops me to #14. Accept it as a known limit with a mitigation, or use a "furthest issue" rule for series.
*   **D7. Marks in navigation and `remember` aren't defined** (256-258). What does back/forward show on a mark? What does `remember` open when the newest is a mark? Does `mark` wait for the exit guard? The banner's Yes is a leave.
*   **D8. Metron rate limits and paging aren't budgeted** (275-277, 298-305). No page size, request count, or worst case. What's saved when page N fails on the first add? How is a 429 shown for UPC and refresh? (Same root as IC2, IC4.)
*   **D9. 12-digit UPC: several issues vs one** (291-292 vs 328). (Same as CP6.)
*   **D10. The combined title search has no concurrency or deadline rule** (293). Does a slow Metron hold back book results? What's the overall worst-case wait?
*   **D11. Duplicates and author for series** (210, 330-333). The author is the writers of one issue and goes stale. A possible match on title plus author misses a hand-added series and flags different volumes. Define the series possible-match rule (title + startYear + publisher?) and whether a manual series can be linked to Metron later.
*   **D12. Credentials could leak into a public repo** (77-78, 306-309, 323, 396). The key in URLs can reach errors, logs, and fixtures, and so can Basic auth. Strip them from logged URLs and errors, and add a test that fails if a fixture contains a key or auth header. Define what happens on a Keychain "Deny". Say whether background refreshes may prompt.
*   **D13. Stored derived positions undercut Goal 8** (79-80, 203-238). With sync, Macs with lists fetched at different times write different positions. Store the ID and label only, and compute the position when read. (Same as Z1, IC1.)
*   **D14. Alternatives aren't linked** (410-516). (Same as ST2.)

### Nit

*   **D15.** Comic Vine "as far as I know" (459). (Same as S6.)
*   **D16.** Alternative E's "a third field" reason, when two fields are added anyway. (Same as Z1.)
*   **D17.** Alternatives D and L have no Pros.
*   **D18.** The command bar becomes a multi-step flow with up to an 8 s wait (277-278, 347-349). (Same as Z3.)
*   **D19.** Say that "today" is the local calendar day, and that "out since" uses the same store-date-else-cover-date rule.
*   **D20.** Non-US EAN-13 + add-on (18 digits) and ISBN + price add-on fall through to title search with no message.
