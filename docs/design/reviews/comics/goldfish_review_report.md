**Status:** resolved

# Goldfish Annotated Review Report

**Target:** `docs/design/comics.md` (full file)

Findings are grouped by the tasks in
[consolidated_review_report.md](./consolidated_review_report.md). Each one
covers the raw findings listed in that report's traceability matrix.

## Calls for Pedro (ESCALATE: they change behavior or a logged decision)

### [Q1] Issue storage [`zoom-out`, `inventive-catalyst`, `design`] - Severity: Major
*   **Affected Scope:** [Lines 215-243](../../comics.md#L215-L243) (Data model), C4, C10
*   **AI Suggestion:** ESCALATE
*   **Options:** **A.** Store the label and Metron ID only, and compute the position when read. **B.** Keep the stored position and rewrite entries on refresh.
*   **Justification:** A removes the refresh rewrites, guessed-position drift, and sync churn. It changes the wording of "Issue numbers are a label plus a spot in the list".

### [Q2] Next-issue timing [`zoom-out`, `inventive-catalyst`, `design`, `comprehension`] - Major
*   **Options:** **A.** Check against the cached list right away, and refresh on overview open (over 24 h), the Refresh button, and add. **B.** Refresh first (up to 8 s), then check.

### [Q3] Suggested issue, written about but not accepted, on leave [`comprehension`, `style`, `design`] - Major
*   **Options:** **A.** Writing counts as accepting (save silently). **B.** The "Which issue?" sheet opens, filled in.
*   **Justification:** decisions.md and the plan disagree.

### [Q4] Resuming a stopped series [`design`, `zoom-out` stage 8] - Major
*   **Options:** **A.** "Resume" reopens the newest reading where it was. **B.** Read again carries the last stopping point over.

### [Q5] A catch-up note about an older issue moves the spot back [`design`] - Major
*   **Options:** **A.** Accept it as a known limit (books already work this way). **B.** Series use the furthest issue.

### [Q6] Command bar follow-ups [`zoom-out`, `design`, `implementation-readiness`] - Major
*   **Options:** **A.** Keep a text box (a series mark shows one line, `mark dune` with no page does nothing). **B.** Keep the "Read to page?" and "Start #16?" steps.

### [Q7] Finish on a series [`comprehension`, `style`] - Major
*   **Options:** **A.** Finish (with a review) and Stop reading both stay. **B.** Only Stop reading.

## PROPOSE FIX

| Task | Severity | Fix (details in the consolidated report) |
| --- | --- | --- |
| T1 | Blocker | `ExitDecision.askForIssue`, `PendingOutcome.savedIssue`, the `StoppedAtSheet` call, and a 3-bullet guard list under Required progress |
| T2-T6 | Major | Apply Q1-Q4 and Q6 through CUJs, the technical plan, C-entries, and decisions.md (T3 also moves the refresh to `IssueListRefresher` and injects the clock) |
| T7 | Major | v1-core NFR and Risks updates in C25, the fixture secret test, and "`LookupError` carries no URL" |
| T8 | Major | Precedence rule over v1-core 18-21, 24, 37, 45, plus the `CommandVerb`/`ParsedCommand`/`LookupResults`/`Navigator` names and the v1-core lines to update |
| T9 | Major | List every existing test that changes |
| T10 | Major | The AddBookFlow API, payloads, and error states |
| T11 | Major | Mark and label rules, plus new `LibraryError` cases with messages |
| T12 | Major | `IssueList.Item.coverURL`, strip the year from the name, map `seriesDetail`, `updateSeries` |
| T13 | Major | Local-calendar dates plus a non-UTC test |
| T14 | Major | A 30 s refresh deadline, keep the old list on failure, the page size |
| T15 | Major | The series possible-match key, reusing `duplicate(of:)` |
| T16 | Major | Back/forward and `remember` skip marks, and where "Delete mark" lives |
| T17 | Major | Debug menu items so M2-M4 and M6 run at the C3 gate, M1 count |
| T18 | Major | `Mutex` for the in-memory store, Keychain details |
| T19 | Major | Fix the build-order prose, rename the steps CA-CD |
| T20 | Major | Link the alternatives, rewrite E, merge L and M, trim D and N, mark G as unverified |
| T21 | Major | Relabel the drafting calls as approved, log the 3 missing calls |
| T22 | Major | Diagram: mark the new parts, add the credentials arrow to Google |
| T23-T32 | Nit | The listed wording and small API fixes, plus Future Improvements |

## CONTEST

None. Every finding was checked, and the ones that held up are fixed.

## DECLINE

The items in the consolidated report's "Declined" table: background and
incremental refresh, rate-limit budgets, log scrubbing, a separate Risks
section, diagram and format ceremony, linking a manual series, Metron trade
data (moved to Future Improvements), non-US barcodes, and the self-signed
certificate (moved to Future Improvements). The Settings Check buttons are
kept.

## Resolution (2026-12-04)

Interactive breakdown of the A/B calls. Every PROPOSE FIX item (T1-T32) was
accepted without a walkthrough, as Pedro asked.

| Call | Pedro's choice |
| --- | --- |
| Q1 | A: save the label and Metron ID, and work out the position from the saved list |
| Q2 | A: check right away against the saved list, and refresh on overview open (over 24 h), the Refresh button, and add |
| Q3 | B: ask "Which issue?" when it wasn't confirmed |
| Q4 | A: Resume reopens the newest reading |
| Q5 | B: series go by the furthest issue |
| Q6 | A: the command bar stays a text box |
| Q7 | A: Finish and Stop reading both stay |

All seven are logged in decisions.md. comics.md was rewritten with these calls
and T1-T32. Counts: 39 items accepted (7 calls + 32 fixes), 0 contested, 7
escalated (all answered), and the declined items as listed. Nothing is left
unaddressed.
