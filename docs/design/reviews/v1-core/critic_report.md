# Stage 7: Critic Review (Round 1)

*   **Target:** [v1-core.md](../../v1-core.md), FeatureRange lines 1-632
*   **Context:** [brainstorm.md](../../brainstorm.md), [decisions.md](../../decisions.md)
*   **Reviewers:**
    *   egm-design (feature-spec-standard): completed
    *   egm-structural (feature-spec-standard): completed
    *   egm-style (no standard): completed
*   **Date:** 2026-12-01
*   **Totals:** 0 Blockers, 18 Majors (13 after merging duplicates), 32 Nits

## Consolidated findings

Findings that several reviewers raised are merged. IDs are
`<reviewer>-<round>-<n>`.

### 🟡 Major

| # | Finding | Raised by | Lines |
| --- | --- | --- | --- |
| C1 | **No Risks & Mitigations section.** The standard requires one. Risks are scattered: one copy at 476-479 and 602, crash at 450-452, API failure at 341-356, quarantine at 116-118. Some risks have no mitigation: the shared Google quota (429s), Open Library response changes, Gatekeeper bypass, a corrupt store or failed migration on the only copy, a hotkey clash, and the second ISBN request failing. | design-1-1, structural-1-1 | whole doc |
| C2 | **Ad-hoc signing plus App Sandbox across updates hasn't been checked.** An ad-hoc signature's identity changes with every build. Since Sonoma, macOS ties a sandbox container to the app that created it, so a brew update might prompt for access or lose access to the store, which is the only copy. The same thing happens when switching to a paid Team ID for sync. Verify this, and if it's a problem, use a stable self-signed cert or drop the sandbox until the paid account exists. | design-1-2 | 473-482, 608 |
| C3 | **No way to edit a book's info, and the progress cap can trap you.** Open Library title search returns a *median* page count across editions. Progress above the total is rejected, and the sheet only offers Save or Delete. If the count is too low, you can't record your real page. There's also no way to edit page count, chapter count, unit, title, or author after `add`, and a skipped chapter count can't be added later. | design-1-3 | 220-223, 316, 359, 441-445 |
| C4 | **No undo, delete, or abandon.** `f` + Enter finishes a book on the spot, and the only way back is Read again, which resets stats. There's no way to unfinish, delete a book added by mistake, delete an entry (except through the exit guard), or mark a book as stopped/DNF. An abandoned book stays in the tabs forever. Cascade delete is defined, but nothing triggers it. | design-1-4 | 259-269, 298-319, 399-408 |
| C5 | **The order of the exit guard and commands isn't defined.** `write` creates an entry and `finish` sets `finishedAt` right away. If the guard runs after that, a blocked leave leaves an orphan entry or a book already finished. The panel hides after a command, so the sheet can appear in a window that's behind other apps. `add` → "Write an entry now? Yes" isn't in the list of leave triggers. | design-1-5 | 316-319, 424-448 |
| C6 | **Duplicate detection rests on fields that don't match across lookup paths.** Open Library title search returns *work* keys, the ISBN path returns *edition* keys, and Google returns volume IDs. Search results list many ISBNs, and the doc doesn't say which one is stored. The same book added by title and then by ISBN, or from each API, slips through. Manual books are never checked. The ISBN path is really edition → work → author (three requests), and the 5 s budget doesn't say whether it covers that chain or the cover download. | design-1-6 (+ style-1-5, structural-1-9 on the timeout) | 220-226, 336-354, 605-607 |
| C7 | **The sync and migration claims are inconsistent or unproven.** Sync is described as "a config change" (72), "one switch away" (513), and "flip `cloudKitDatabase`" (625), but Storage lists three steps (480-482), and it really also needs CloudKit schema deployment and a new signing identity. "Existing data moves up as-is" is unverified. Comics are "no migration" (75-76) but also `RememberSchemaV2` through a migration plan (627-628). Rule 2 says every property has a default, but `source` (225) has none. | design-1-7, style-1-1, style-1-7 | 71-76, 206-225, 480-484, 513, 609-628 |
| C8 | **Literata is both out of scope and in use.** Non-Goals puts Literata and faded prompts in the editor design. Editor boundary uses Literata and a placeholder prompt in v1 core. The font has to be bundled and licensed (OFL), which the FeatureRange doesn't mention. (Stages 5 and 6 also raised this.) | style-1-2, structural-1-3 (+ design N4) | 84-87, 462 |
| C9 | **The "No current read matches" message is wrong for `remember`.** `remember` searches all books. (Stages 5 and 6 also raised this.) | style-1-3 (+ design N1, structural N7) | 326-328 |
| C10 | **"Unsigned" contradicts the doc's own "Sign to Run Locally".** Use "ad-hoc signed, not notarized". | style-1-4 (+ structural N8) | 474-475, 608 |
| C11 | **The 10 s worst case is hedged and doesn't hold up.** "At most about 10 s" both caps and loosens. Google's timeout is never stated, and the ISBN path makes several requests. | style-1-5 | 341-342, 605-607 |
| C12 | **An unsourced bug claim.** "SwiftData ... enums ... bugs on macOS 15" has no source. Cite one or drop it, since the sync-decoding reason holds on its own. | style-1-6 | 557-558 |
| C13 | **Rejections say "Rejected by author" with no link.** The standard requires a link. Link each one to its `decisions.md` entry. Alternative C's reason ("plain local storage for now") is a preference. The real reason, that outside edits get overwritten, is buried in Cons. | structural-1-2 (+ design N8) | 507-590 |
| C14 | **Additional Resources and Future Improvements are H3s under Non-Functional Requirements.** Future Improvements holds scope plans, so make both H2s. | structural-1-4 | 612, 619 |

### 🟢 Nit

| # | Finding | Raised by | Lines |
| --- | --- | --- | --- |
| N1 | The diagram's box border sticks out 5 columns. | style, structural, design | 196 |
| N2 | The diagram leaves out `AppRouter`, `EntryExitGuard`, `MenuBarExtra`, and Settings. "Shape of the app" doesn't list `EntryExitGuard` in RememberKit. The target for `CommandRunner`/`AppRouter` isn't stated. | structural | 170-202, 321-324, 434 |
| N3 | CUJ 4 says the book leaves the tabs "when I'm done", but `finish` sets `finishedAt` right away. Is the rating required? What happens to an empty review? | design | 151-153, 319, 438 |
| N4 | The panel has to override `canBecomeKey`. Hiding on focus loss throws away a half-filled manual form. | design | 273-278 |
| N5 | A launch at login shows the bar at every login. Launch silently. (Stage 5 also raised this.) | design | 285 |
| N6 | `.terminateLater` during logout or shutdown can stall or cancel it. Let it quit and rely on the crash path. | design | 447-448 |
| N7 | The reading time estimate counts from page 0, so a book added mid-read gets credit for pages read before it was added. | design | 385-388 |
| N8 | Use a single `Window` scene, not `WindowGroup`. Rewrite Google cover URLs to https. Send a generic User-Agent to Open Library. | design | — |
| N9 | Open Questions leaves out prompt text, even though v1 core shows a prompt. | structural | 102-118, 459-463 |
| N10 | `decisions.md` and the screenshot paths are written as code, not links. | structural | 114, 495, 580, 616-617 |
| N11 | Formatting: Goal 11's lead-in style differs from the others. Horizontal rules are placed inconsistently. Bullets follow bold paragraphs with no blank line. | structural | 79, 7/594/631, 259/273/426 |
| N12 | Add CUJs for the hotkey from another app and for Read again. | structural | 120-162 |
| N13 | The Open Questions intro says each item has a working default, but quarantine has none. Move it to Distribution. | style | 104-118 |
| N14 | The theme color sentence is circular: both the stopgap and the final values come from the screenshots. | style | 113-115, 491 |
| N15 | "(Default in this design. Not confirmed.)" is repeated. | style | 109-111 |
| N16 | An install step sits inside a non-goal. | style | 99-100 |
| N17 | "The hotkey always works" should say it works whenever the app is running. | style | 67-68 |
| N18 | "Can't fall out of sync" should say "share one selection state". | style | 323-324 |
| N19 | "Cheap" should point to the scale numbers in the NFRs. | style | 375-376 |
| N20 | The pace default has no unit. Say "1.5 min per page". | style | 389 |
| N21 | The stats bar is placed by comparison to Ulysses. Give the position directly. | style | 419-420 |
| N22 | Subjective wording in Alternatives: "a trap", "honest", "Spotlight feel", "most natural Swift". | style | 529, 540, 547, 554 |
| N23 | "License choices (MIT, noncommercial)" reads like they were chosen. | style | 495-497 |
| N24 | Privacy says the same thing twice. | style | 598-601 |
| N25 | CUJ 5 says only lookup needs the internet, but NFRs also list cover downloads. | style | 161-162, 598-599 |
| N26 | CUJ 3's "Then" includes the tab-click journey. | style | 142-145 |

## Overlap with earlier stages

*   C8 (Literata) and C9 (`remember` message) were also raised in Stages 5
    and 6.
*   C5 and N6 are about the same area as the Stage 5 Required progress
    finding (quit and close blocking) and the Stage 6 router contract
    finding.
*   N5 (launch at login) repeats Stage 5 Zoom Out Finding 8.

## Round status

*   Round 1 is **not clean**. There are 13 open Majors, and none are
    settled.
*   Failed reviewers: none.
