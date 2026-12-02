# Stage 8: Intermediate Zoom Out Review

*   **Target:** [v1-core.md](../../v1-core.md) (full file, 1,634 lines, after the
    Stage 7 fixes)
*   **Context:** [brainstorm.md](../../brainstorm.md), [decisions.md](../../decisions.md),
    and the reports from earlier stages:
    *   [zoom_out_report.md](./zoom_out_report.md)
    *   [comprehension_report.md](./comprehension_report.md)
    *   [critic_report.md](./critic_report.md)
    *   [goldfish_review_report.md](./goldfish_review_report.md)
*   **Reviewer:** egm-zoom-out (zoom-out standard)
*   **Date:** 2026-12-01
*   **Totals:** 0 Blockers. 3 Majors: N1 (window-close guard), N2/F2 (add
    flow in the panel), and F3 (repeated rules). 5 new Nits, and 3 older
    Nits still open.

## Overall

The doc still gives enough context, and there are no blockers. Most of the
Stage 6 and 7 additions are in proportion to the problems they fix:
*   Edit book, Stop reading, Undo finish, Delete, and `endedReason` each come
    down to one `Library` method, one button, and one test.
*   Dropping the App Sandbox removed complexity.
*   The Risks table and the `decisions.md` links are documentation, not new
    parts.

The design itself isn't more complicated. What has grown is the text: the
doc went from 1,326 to 1,634 lines, and each new feature is described 3-5
times. Two Stage 5 Majors are still open (window-close blocking and the add
flow in the panel), and one got slightly worse.

## Stage 5 findings: status

| Stage 5 finding | Status | Evidence |
| --- | --- | --- |
| F1. The exit guard covers quit and window close (Major) | **Partly resolved.** Still open for window close. | See below. |
| F2. The add flow lives in a panel that hides when it loses focus (Major) | **Still open, slightly worse** | See below. |
| F3. Rules written 2-3 times, with drift (Major) | **Partly resolved** | See below. |
| F4. Low-level detail in the architecture sections (Nit) | **Still open** | See below. |
| F5. Forward-compatibility code for sync (Nit) | **Partly resolved** | See below. |
| F6. Use Xcode's generated color symbols, not a hand-written `Theme` (Nit) | **Still open** | File 45 is unchanged, and its 6-vs-7 color drift shows the cost. |
| F7. Editor styling leaked into the core (Nit) | **Resolved** | Non-Goals no longer covers typography (106-111). Literata is in Editor boundary with its license (600-604). |
| F8. Launch at login shows the bar (Nit) | **Resolved** | Lines 356-358 and file 25. How it's detected is still loose (N5). |

**F1 evidence.**
*   Logout and shutdown no longer block (585-586, 1218-1220).
*   How window close is caught is now specified (1357-1360).
*   Blocking on quit is your decision (decisions.md: "Quitting the app myself
    still asks"), so it isn't raised again.
*   Window close is still guarded (554, 1250, 1268, 1357-1360). See N1.

**F2 evidence.**
*   No decision was recorded. The panel still hides on `resignKey` (1283)
    and clears its text on open (1291).
*   The flow inside it grew:
    *   three duplicate outcomes, including "Read again?" and "Add anyway?"
        (441-449)
    *   a chapter count step
    *   a manual form that validates and shows errors inline (1318-1325)
*   It's unspecified what happens after "Read again?" → Yes in `add`. The
    overview path opens a new entry (204, 1453-1454), but the add path only
    says it "adds a new `Reading`" (446).

**F3 evidence.**
*   **Fixed:** the duplicate key, `year`, the `remember` message, and the
    stats inputs.
*   **Still drifting:** Themes says "A `Theme` struct" with 6 colors
    (637-638), but file 45 says `enum Theme` with 7.
*   **Root cause not fixed:** each new feature is written out in many places.
    *   Edit book appears in Goal 1, the `Book` table, Main window,
        `Library.updateBook`, file 42b, the tests, and manual check 14.
    *   Undo finish and Stop reading appear in about as many places.

**F4 evidence.**
*   Unchanged: endpoint query strings (413-420), and files 27, 33, and 43.
*   New detail at the same level:
    *   User-Agent and the https rewrite (435-438)
    *   `keyAELaunchedAsLogInItem` and `willPowerOffNotification`
        (1218-1232)
    *   the `NSViewRepresentable` window lookup (1359-1360)

**F5 evidence.**
*   `Entry.progressUnit` now explains why it's there (316).
*   The "in the book's unit" filter (482-483) can never matter now, because
    Edit book locks the unit once there's progress.
*   `unknown(String)` now also covers `EndedReason`.
*   `updatedAt` is still never read.

## New findings

### N1. Major: guarding window close isn't needed

*   **Affected scope:**
    *   the "Required progress" list of ways to leave (554)
    *   `ExitReason.closeWindow` (1250)
    *   `resolvePendingExit` (1268)
    *   file 34 (1357-1360)
*   **Simplicity rationale:**
    *   Closing the main window doesn't take you away from the entry. The app
        keeps running, and `AppRouter` still holds `selectedEntryID`.
    *   The next real way of leaving runs the guard anyway, including a
        hotkey command, which brings the window and sheet up. Reopening the
        window shows the same entry.
    *   So the close guard protects nothing.
    *   Removing it drops one `ExitReason` case, the close branch, and the
        `NSViewRepresentable` that puts a `windowShouldClose` delegate on a
        SwiftUI-owned `NSWindow`. That hook is fragile, because SwiftUI uses
        its own window delegate.
    *   This doesn't conflict with your call on quitting.

### N2. Major: the add flow in the panel still has no decision

*   **Affected scope:** the `add` row, Book lookup duplicates (441-449), files
    27, 28, 30, and 31.
*   **Simplicity rationale:**
    *   This is Stage 5 F2, and the flow has grown since then.
    *   Stage 5's recommendation still holds: `add <q>` hands off to the main
        window, and the panel stays a text field plus suggestions.
    *   If you want to keep it in the panel, log that in `decisions.md` and
        say what happens when the panel loses focus. The cheaper option is to
        keep the flow's state in `CommandPanelController` so reopening picks
        up where you left off.

### N3. Nit: the Open Library ISBN path could be one search call

*   **Affected scope:**
    *   field mapping (423-430)
    *   timeouts (431-434)
    *   files 19 and 21
    *   the Risks row for the ISBN chain (793)
    *   its test
*   **Simplicity rationale:**
    *   `search.json?isbn=<isbn>` returns the work key, `author_name`, and
        the same fields as a title search. Both paths then share one decoder
        and one mapping row.
    *   The cost is that page count becomes the median, not this edition's
        own count. Keeping just the edition request for `number_of_pages`
        still makes two requests instead of three.
    *   Either way, the partial-failure handling, the per-provider deadline,
        and a Risks row shrink or go away.

### N4. Nit: rename `Reading.finishedAt` to `endedAt`

*   **Affected scope:** the `Reading` table (301-302) and every use of the
    field.
*   **Simplicity rationale:**
    *   With `endedReason`, the field holds the date for both finished and
        stopped readings, so "finishedAt" only describes one of them.
    *   Renaming is free now. After V1 ships it needs
        `@Attribute(originalName:)`, and after a CloudKit schema is deployed
        to production it can't be renamed at all.

### N5. Nit: the fallback for detecting a login launch isn't a mechanism

*   **Affected scope:** file 25 (1228-1232).
*   **Simplicity rationale:** "a hidden launch whenever the app wasn't opened
    by the user" restates the goal. Either move it to Open Questions as
    something build step 4 decides, name a concrete signal, or accept that
    the bar shows at login if detection fails.

### N6. Nit: Undo finish fixes the symptom of `f` + Enter, not the cause

*   **Affected scope:** the Risks row "A wrong `finish`" (799), `BookMatcher`
    returning top books for an empty query (1064), and Enter picking the
    highlighted match (378-379).
*   **Simplicity rationale:**
    *   An empty query plus Enter finishes the most recently written book.
        If `finish` doesn't auto-pick on an empty query, the mistake mostly
        can't happen.
    *   Also: after Undo finish the review entry stays, so a second `finish`
        creates a second review on the same reading. The simple rule is
        for `finish` to reopen the existing review entry if there is one.

### N7. Nit: two `duplicate` functions for one check

*   **Affected scope:** file 8 (955-961).
*   **Simplicity rationale:** the manual form can build a `BookCandidate`
    (source `manual`, no ISBN or sourceID) and call `duplicate(of:)`. A
    candidate like that can only reach the possible-match branch anyway.

## Checked and not flagged

*   **No App Sandbox:** removes the signing and container risk, and the
    network entitlement.
*   **`endedReason` as one optional string:** the smallest way to tell
    stopped from finished.
*   **Edit book with the unit locked once progress exists:** a single guard
    clause.
*   **"Change to N pages" through `raisingTotal`:** a small parameter, and
    you accepted it.
*   **The Risks table and decision links:** documentation only.
*   **Logout and shutdown not blocking:** reuses the crash path.
