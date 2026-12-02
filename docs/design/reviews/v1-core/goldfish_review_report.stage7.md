# Goldfish Annotated Review Report

**Status: resolved** (2026-12-01)

Decisions from the interactive breakdown:
*   C2 → **A** (no App Sandbox in v1)
*   C3 → **A** (Edit book, and the over-total prompt offers "Change to N pages")
*   C4 → **A** (delete, undo finish, and Stop reading with `endedReason`)
*   C1, C5-C14 and every Nit marked PROPOSE FIX: accepted and applied.
*   N4, N7, N11: declined as planned. N7 is recorded in the Risks table.
*   The implementation plan was updated to match C2-C8, so the design and the
    plan agree.

**Target:** `docs/design/v1-core.md` (lines 1-632, FeatureRange)
**Source:** [critic_report.md](./critic_report.md) (Stage 7, round 1)

Summary:
*   **Need your call (product scope):** C2, C3, C4. The fix is ready in each
    case, but you pick which option.
*   **PROPOSE FIX:** C1, C5-C14 and 22 Nits.
*   **DECLINE:** N4, N7, N11, N22 (partly).
*   **CONTEST / ESCALATE:** none.

## Prioritized Findings & AI Suggestions

### [C2] [`egm-design`] - Severity: Major · needs your call
*   **Affected Scope:** [Lines 467-484](../../v1-core.md#L467-L484) (Storage), [608](../../v1-core.md#L608)
*   **Discrepancy Description:** Ad-hoc signing plus App Sandbox across updates hasn't been checked. Every build gets a different code identity. Since macOS Sonoma, the sandbox container is checked against the app that created it, so a brew update might prompt for access or lose access to the only copy of the notes.
*   **Rationale:** The local store is the only copy. If updates can lock you out of it, that's data loss.
*   ***AI Suggestion:*** PROPOSE FIX (needs a decision)
*   ***Justification:*** The reviewer is right that the doc never looked at this. The App Sandbox is only required for the Mac App Store, and Remember ships through Homebrew. So the sandbox protects little here, and it's what creates the update risk. The options:
    *   **A. No App Sandbox in v1.**
        *   The store lives at `~/Library/Application Support/Remember/`.
        *   No container exists, so nothing checks the signature when an update opens the store.
        *   No network entitlement is needed.
        *   *Cost:* less isolation. If sync or the App Store comes later, the data has to move into a container then, which is a one-time file move at first launch.
    *   **B. Keep the sandbox, sign with a stable self-signed certificate.**
        *   Every release is signed with the same local certificate, so the identity stays the same across updates.
        *   *Cost:* you have to make and keep that certificate safe and use it for every build. CI can't build releases without it, and it still needs to be tested.
    *   **C. Keep the sandbox, test first.**
        *   Add a test to build step 4: build, run, rebuild with a code change, and run again.
        *   Pick A or B based on what happens.
        *   *Cost:* the design stays open until then.
*   ***Proposed Edit:***
    *   Location: Storage "Where the data lives" and "Entitlements"; NFR "Rollout"; new Risks table.
    *   Change: rewrite for whichever option you pick, and add a row to the Risks table.

### [C3] [`egm-design`] - Severity: Major · needs your call
*   **Affected Scope:** [Lines 213-226](../../v1-core.md#L213-L226), [316](../../v1-core.md#L316), [441-445](../../v1-core.md#L441-L445)
*   **Discrepancy Description:** There's no way to edit a book's info, and the progress cap can trap you. Open Library search gives a median page count. If your edition is longer, you can't enter your real page, and the sheet only offers Save or Delete. A skipped chapter count can never be added later.
*   **Rationale:** It conflicts with "every session entry needs a stopping point" whenever the stored total is wrong.
*   ***AI Suggestion:*** PROPOSE FIX (needs a decision)
*   ***Justification:*** The reviewer is right. Lookup data is often wrong for a specific edition. The options:
    *   **A. "Edit book" on the overview, and the cap offers a fix.**
        *   You can edit title, author, page count, and chapter count.
        *   The unit can only change if no entry has progress yet, which keeps the per-book unit decision intact.
        *   If a stopping point is over the total, the sheet says "This book has 320 pages" and offers "Change to N pages".
    *   **B. Edit book only.** Same form, and the cap stays a hard block. You fix the total first, then come back.
    *   **C. No cap, no edit.** Accept any number and clamp percent done to 100%. The stats are wrong, but you're never stuck.
*   ***Proposed Edit:***
    *   Location: Main window (Book overview), Rules for the number, a new `Library.updateBook` mention in Data model.
    *   Change: add the chosen behaviour.

### [C4] [`egm-design`] - Severity: Major · needs your call
*   **Affected Scope:** [Lines 259-269](../../v1-core.md#L259-L269), [298-319](../../v1-core.md#L298-L319), [391-420](../../v1-core.md#L391-L420)
*   **Discrepancy Description:** There's no undo, delete, or abandon. `f` + Enter finishes a book immediately. You can't unfinish it, delete a mistaken book, delete an entry outside the exit guard, or stop reading a book. An abandoned book stays in the tabs forever.
*   **Rationale:** These are everyday mistakes with no way out, and cascade delete is defined but never used.
*   ***AI Suggestion:*** PROPOSE FIX (needs a decision)
*   ***Justification:*** All of these are real gaps. Delete book and delete entry are plain fixes. The open question is how much more to add:
    *   **A. Delete, undo finish, and "Stop reading".**
        *   Delete book and delete entry, each behind a confirm.
        *   "Undo finish", only while the reading is the newest one. It clears `finishedAt` and keeps the review entry.
        *   "Stop reading" ends a reading without a review. It sets `finishedAt` and marks the reading stopped, so the book shows under Finished as "Stopped".
        *   Adds one field to `Reading`: `endedReason` (`"finished"` / `"stopped"`).
    *   **B. Delete and undo finish only.** No stopped state. To get an abandoned book out of the tabs you finish it or delete it.
    *   **C. Delete only.** Undo finish and abandon go in Non-Goals, with the reasons.
*   ***Proposed Edit:***
    *   Location: Data model (Current, finished, and rereads), the `finish` row, Main window (overview and entry view actions), and Non-Goals if C.
    *   Change: add the chosen actions.

### [C1] [`egm-design`, `egm-structural`] - Severity: Major
*   **Affected Scope:** whole doc. The new section goes after [Non-Functional Requirements](../../v1-core.md#L596-L610).
*   **Discrepancy Description:** There's no Risks & Mitigations section, and some risks have no mitigation.
*   **Rationale:** The feature-spec standard requires one.
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Justification:*** This one is valid.
*   ***Proposed Edit:***
    *   Location: new `## Risks & Mitigations` after Non-Functional Requirements. Storage and NFR "Data safety" link to it.
    *   Change: a table of risk, impact, and mitigation or accepted limit. Rows:
        *   one local copy
        *   signing and container across updates (per C2)
        *   corrupt store or failed migration (versioned schema, and Time Machine)
        *   Google shared quota / 429s and Open Library response changes (fallback plus Add by hand, and decode tests against saved responses)
        *   a step in the ISBN chain failing (keep what was found, otherwise fall back)
        *   hotkey clash (changeable in Settings)
        *   Gatekeeper first-open approval (documented in the README, with the cask quarantine question still open)
        *   an entry left without progress after a crash (highlighted, and the guard runs on the next leave)
        *   reading time over-counted for books added mid-read (N7, accepted)

### [C5] [`egm-design`] - Severity: Major
*   **Affected Scope:** [Lines 316-319](../../v1-core.md#L316-L319), [424-448](../../v1-core.md#L424-L448)
*   **Discrepancy Description:** The order of the exit guard and commands isn't defined. The sheet can appear behind other apps, and `add` → write is missing from the triggers.
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Justification:*** This one is valid. It matches the Stage 6 router finding.
*   ***Proposed Edit:***
    *   Location: Required progress.
    *   Change:
        *   Add: "Every command that leaves an entry asks `EntryExitGuard` first and only changes data once leaving is allowed. If the guard blocks, the app comes to the front with the main window and the sheet. After Save or Delete, the command that was waiting runs."
        *   Add "`add` → Write an entry now? Yes" to the trigger list.
        *   Combined with N6: logout and shutdown don't block (see N6).

### [C6] [`egm-design`] - Severity: Major
*   **Affected Scope:** [Lines 213-226](../../v1-core.md#L213-L226), [330-354](../../v1-core.md#L330-L354), [604-607](../../v1-core.md#L604-L607)
*   **Discrepancy Description:** Duplicate keys don't match across lookup paths, it's not said which ISBN is stored, the ISBN path is three requests, and the timeout budget is unclear.
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Justification:*** This one is valid.
*   ***Proposed Edit:***
    *   Location: Book lookup.
    *   Change: add a "Field mapping" list.
        *   **Open Library title search:**
            *   `sourceID` = work key
            *   `isbn` = first 13-digit entry in the result's `isbn` list
            *   page count = `number_of_pages_median`
            *   author = `author_name` joined
        *   **Open Library ISBN path:** edition → its work (for `sourceID` = work key) → author record (for the name).
            *   `isbn` = the ISBN typed in, converted to ISBN-13.
            *   If the work or author request fails, keep what the edition gave.
        *   **Google:**
            *   `sourceID` = volume ID
            *   `isbn` = the ISBN-13 identifier
            *   page count = `pageCount`

        Duplicates match on ISBN-13, or on the same source and `sourceID`. Those are hard matches and use the existing prompts. A match on normalized title + author (lowercased, accents and punctuation stripped) is a "possible duplicate", and you can confirm it or add anyway. That also catches manual books.

        Timeouts:
        *   Each HTTP request: 5 s.
        *   Each provider's whole lookup: 8 s at most, including the ISBN chain.
        *   Cover download: its own 5 s, after you pick a result.

        Worst case before only "Add by hand" is offered: 16 s.

### [C7] [`egm-design`, `egm-style`] - Severity: Major
*   **Affected Scope:** [71-76](../../v1-core.md#L71-L76), [206-225](../../v1-core.md#L206-L225), [480-484](../../v1-core.md#L480-L484), [513](../../v1-core.md#L513), [609-610](../../v1-core.md#L609-L610), [625-628](../../v1-core.md#L625-L628)
*   **Discrepancy Description:** The sync is described three different ways ("a config change", "one switch", "three steps"), and it's unverified that existing data moves up. Comics say "no migration" in one place and V2 through a migration plan in another. `source` has no default.
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   **Goal 8:** "...so turning on iCloud sync later doesn't need the data reshaped. The steps are listed under Storage."
    *   **Goal 9:** "...added later as a lightweight schema version (a new unit value plus one optional field). Existing records don't change."
    *   **Storage "Turning sync on later":** list the steps:
        *   paid account
        *   CloudKit container
        *   iCloud and push entitlements
        *   Team ID signing (plus moving the data if the sandbox changes, per C2)
        *   `cloudKitDatabase: .private(...)`
        *   deploy the CloudKit schema to production

        Then say "Existing local records are expected to upload as they are. Not verified yet."
    *   **Alternative A** ("one switch away") and **Future Improvements** ("Flip"): reword to point to Storage.
    *   **Data model:** give `source` a default of `"manual"`, and mention `RememberSchemaV1` / `VersionedSchema` there.

### [C8] [`egm-style`, `egm-structural`, `egm-design`] - Severity: Major
*   **Affected Scope:** [84-87](../../v1-core.md#L84-L87), [462](../../v1-core.md#L462)
*   **Discrepancy Description:** Literata is both out of scope and in use, and the font's bundling and license aren't mentioned.
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Justification:*** The font choice is already in `decisions.md` (Literata), so v1 core should use it, and the editor design keeps the rendering. This is the third stage to flag it.
*   ***Proposed Edit:***
    *   **Non-Goals:** "Hiding markdown symbols while typing, how the faded prompts behave, and Tab to keep a prompt belong to the separate editor design (written after the editor spike, a throwaway test of the hidden-markdown approach)."
    *   **Editor boundary:** "In v1 core this is a plain SwiftUI `TextEditor` in Literata (bundled with the app, SIL Open Font License), with the prompt shown as gray text while the entry is empty." Sizes stay in the implementation plan only.

### [C9] [`egm-style`, `egm-structural`, `egm-design`] - Severity: Major
*   **Affected Scope:** [326-328](../../v1-core.md#L326-L328)
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:*** "If nothing matches, `write` and `finish` show 'No current read matches …' and `remember` shows 'No book matches …'. Each one offers `add` with the same text."

### [C10] [`egm-style`, `egm-structural`] - Severity: Major
*   **Affected Scope:** [608](../../v1-core.md#L608)
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:*** "unsigned (not notarized)" → "ad-hoc signed, not notarized". The final wording depends on C2.

### [C11] [`egm-style`] - Severity: Major
*   **Affected Scope:** [341-342](../../v1-core.md#L341-L342), [605-607](../../v1-core.md#L605-L607)
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:*** Fixed by the C6 timeout budget. NFR Performance becomes "Worst case before only 'Add by hand' is offered: 16 s (8 s per provider)."

### [C12] [`egm-style`] - Severity: Major
*   **Affected Scope:** [557-558](../../v1-core.md#L557-L558)
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Justification:*** There's no source I can cite, and the sync-decoding reason is enough on its own.
*   ***Proposed Edit:*** Delete "SwiftData's support for enums with values attached has also had bugs on macOS 15."

### [C13] [`egm-structural`, `egm-design`] - Severity: Major
*   **Affected Scope:** [495-592](../../v1-core.md#L495-L592)
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:***
    *   Each "Rejected by author" gets a link to its `decisions.md` entry, for example `Rejected by author ([decisions: Everything stays local](../../decisions.md#everything-stays-local-no-99-account))`.
    *   Alternative C's reason becomes: "Edits made to the copies outside the app would be silently overwritten. Export covers getting notes out later."

### [C14] [`egm-structural`] - Severity: Major
*   **Affected Scope:** [612](../../v1-core.md#L612), [619](../../v1-core.md#L619)
*   ***AI Suggestion:*** PROPOSE FIX
*   ***Proposed Edit:*** Make Additional Resources and Future Improvements H2s, placed after Risks & Mitigations.

### Nits

| # | Suggestion | Proposed edit |
| --- | --- | --- |
| N1 | PROPOSE FIX | Fix the diagram box border at line 196. |
| N2 | PROPOSE FIX | Add `AppRouter` between CommandRunner and the main window in the diagram. Add `EntryExitGuard` to RememberKit's list in "Shape of the app". Say `CommandRunner`/`AppRouter` are in the app target. |
| N3 | PROPOSE FIX | CUJ 4: "the book leaves the current-reads tabs as soon as `finish` runs". The rating is optional, and an empty review entry is kept. |
| N4 | DECLINE | `canBecomeKey` is already in the implementation plan (file 27). How the panel handles focus is the Stage 5 Finding 2 question, not a wording fix. |
| N5 | PROPOSE FIX | At launch: "A launch at login starts hidden. Only the hotkey and menu bar icon are ready." |
| N6 | PROPOSE FIX | Quitting: "During logout, restart, or shutdown, the app doesn't block. The entry is left without progress and handled like a crash." |
| N7 | DECLINE (record as accepted) | A book added mid-read gets credit for pages read before it was added. Listed in the Risks table as accepted. Fixing it would need a "starting page" field on `add`. |
| N8 | PROPOSE FIX | Book lookup: Google cover URLs are rewritten to https, and requests send a generic `User-Agent` ("Remember (macOS)"). The scene type is already a single `Window` in the plan. |
| N9 | PROPOSE FIX | Open Questions: add "Prompt text. v1 core uses placeholder prompts. The real wording is part of the editor design." |
| N10 | PROPOSE FIX | Make the `decisions.md` mentions and screenshot paths relative links. |
| N11 | DECLINE | The formatting nits (rule placement, blank lines) render fine on GitHub. Goal 11 gets fixed along with N12. |
| N12 | PROPOSE FIX | Add CUJ 6 (hotkey from another app) and CUJ 7 (Read again). |
| N13 | PROPOSE FIX | Move the quarantine item from Open Questions into the Distribution non-goal. |
| N14 | PROPOSE FIX | Theme colors: "Values are picked by eye from the screenshots for v1. Exact matching happens during the theme pass." |
| N15 | PROPOSE FIX | Drop the repeated "(Default in this design. Not confirmed.)". |
| N16 | PROPOSE FIX | Move the first-open approval sentence to the Risks table (Gatekeeper row). |
| N17 | PROPOSE FIX | "the hotkey always works" → "the hotkey works whenever the app is running". |
| N18 | PROPOSE FIX | "can't fall out of sync" → "share one selection state". |
| N19 | PROPOSE FIX | "cheap at one person's scale" → "tens of books and hundreds of entries (see Performance)". |
| N20 | PROPOSE FIX | "Default 1.5" → "Default 1.5 min per page". |
| N21 | PROPOSE FIX | Stats bar: "A strip at the bottom of the entry view and the book overview. (In Ulysses this spot shows word count.)" |
| N22 | PROPOSE FIX (partly) | "which is a trap" → "without warning". "honest about what it is" → "is labeled as one". "loses the Spotlight feel" → "needs an app switch before typing". "The most natural Swift" stays, because it's a Pro, not a claim. |
| N23 | PROPOSE FIX | "License choices (MIT, noncommercial)" → "The license decision (GPL-3.0 over MIT or a noncommercial license)". |
| N24 | PROPOSE FIX | Privacy: remove "Nothing else leaves the machine". |
| N25 | PROPOSE FIX | CUJ 5: "Lookup and cover downloads are the only things that need the internet." |
| N26 | PROPOSE FIX | CUJ 3: remove the tab-click aside. Goal 6 and the Main window section already cover it. |
