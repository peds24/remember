# Remember: Comics

*   **Author:** pedrosh
*   **Status:** Revised after two EGM reviews on 2026-12-04. The findings in
    [consolidated_review_report.md](./reviews/comics/consolidated_review_report.md)
    (see [goldfish_review_report.md](./reviews/comics/goldfish_review_report.md))
    and in the second implementation-plan check,
    [implementation_readiness_report.md](./reviews/comics/implementation_readiness_report.md)
    (W1-W16 and E1), are applied.
*   **Date:** 2026-12-04

--------------------------------------------------------------------------------

## Overview

Remember is a Mac app for keeping notes on what I'm reading right now, so I
remember what happened between sessions. v1 was planned as books only. This
design adds comics to v1, before the first release.

Comics come in two shapes, and I read both:

*   **Single issues.** I read a series one issue at a time. Each issue has a
    barcode: a 12-digit UPC plus a 5-digit add-on that tells the issues apart.
*   **Collected editions.** A trade paperback or hardcover that collects a run
    of issues. It has an ISBN, like a book.

In Remember, a comic series is a tab, like a book is. I can write an entry
about any issue I read. If I read an issue and don't write anything, I still
move my place forward with a mark.

How comics get found builds on [Longbox](https://github.com/peds24/longbox),
my earlier comic tracker: single issues by barcode through Metron, and
collected editions by ISBN through Open Library and Google Books.

This doc only covers what comics add or change. Everything else stays as
[v1-core.md](./v1-core.md) describes it, and the
[implementation plan](#detailed-implementation-plan) lists the exact changes
to v1-core. Terms this doc uses without defining them come from v1-core:
`Reading` (one time through a book), the [unit step](./v1-core.md#adding-a-book),
[`EntryExitGuard`](./v1-core.md#required-progress) (what happens when I leave
an entry), `Navigator` (the main window's one selection), the `remember`
command, the "day N" stat, and [hard and possible
duplicate matches](./v1-core.md#book-lookup).

## The Problem

decisions.md's first entry says it: I can't remember what happened between
reading sessions, "especially with comics". A monthly series comes out four
weeks apart. By the time the next issue is in my hands, the last one's
cliffhanger is gone. A big series also has a lot of characters and threads
running at once.

v1 as planned can't hold comics:

*   **Progress is pages or chapters.** A series moves forward by issue, and
    issue numbers aren't always whole numbers ("1.1", "Annual 1", "0").
*   **Where I stopped only exists on an entry.** An entry with no text is
    thrown away. For comics I often read an issue and have nothing to write,
    but I still need my place to move forward.
*   **Lookup only knows books.** Open Library and Google Books find collected
    editions by ISBN, but not single issues. Longbox found single issues by
    UPC through Metron, a comics database.
*   **Google's free quota runs out.** On 2026-12-04 Google Books answered 429
    (quota used up) to every request without a key. I have my own key, but the
    repo is public and the app ships through Homebrew, so the key can't be in
    the code or the build.

Longbox already uses Metron's UPC lookup and issue lists, so that part is
known to work. Its data model doesn't carry over: it tracks each issue as its
own item, with a backlog of what I own. Remember tracks only what I'm reading
now, with the series as the tab.

## Goals

1.  **A series is a tab.** A comic series opens, shows its entries, and takes
    new entries the same way a book does, through the command bar and the
    main window.
2.  **Where I am is an issue.** The tab shows the furthest issue I've logged,
    as the series prints it ("#14", "Annual 1"), and issues sort in reading
    order.
3.  **Moving forward doesn't need writing.** I can mark that I read an issue
    without making an entry, and my place moves forward.
4.  **An entry per issue when I want one.** An entry I write is tied to the
    issue it's about, and the tab lists entries by issue.
5.  **Single issues are found by barcode.** Typing the UPC and the add-on
    finds the exact issue and its series.
6.  **Collected editions are found by ISBN or title through Open Library and
    Google Books, using my Google key when one is set.**
7.  **Keys and logins stay out of the repo and the build.** Nothing secret is
    in the code, `project.yml`, the test fixtures, or the shipped app.
8.  **One data model from the first release.** Books and comics share the v1
    schema and stay CloudKit-compatible, so there's no migration between this
    design and the first release.
9.  **Books don't get worse.** Everything v1-core describes for books still
    works, and its tests still pass (with the changes listed in entry C9).

## Non-Goals

*   **No backlog or collection tracking.** Remember doesn't track what I own,
    what I bought, or what I want to read. That's Longbox's job, and
    decisions.md already rules it out ("It only tracks what I'm reading right
    now").
*   ~~**No camera scanning on the Mac.** Barcodes are typed in v1.~~ Changed
    2026-12-08: the camera scans barcodes now. See
    [scan-and-add.md](./scan-and-add.md).
*   **No release calendar, pull list, or new-issue alerts.**
*   **No reading orders across series**, like a crossover event that jumps
    between titles. Each series is its own tab.
*   **No prices, variants, or grading.** A variant cover is the same issue.
*   **No sync.** Everything stays local, as in v1-core.
*   **No non-US barcodes.** An 18-digit EAN with an add-on, or an ISBN with a
    price add-on, falls back to a title search.

## Open Questions

None. Every call is in [decisions.md](./decisions.md), under 2026-12-04:
the comics calls, ["Comics design calls I signed off
on"](./decisions.md#comics-design-calls-i-signed-off-on), and ["Comics review
calls"](./decisions.md#comics-review-calls).

## Critical User Journeys (CUJs)

### CUJ 1: Start tracking a series from an issue's barcode

*   **Given**: My Metron login is saved in Settings. I'm not tracking
    *Absolute Batman* yet.
*   **When**: I type `add` and the 17 digits printed under the barcode of
    issue #14 (the UPC plus the add-on).
*   **Then**:
    *   Metron finds *Absolute Batman #14* and its series, *Absolute Batman
        (2024)*. I confirm.
    *   The series is saved as a tab, with its issue list.
    *   I'm asked "Write about #14 now?" with "Write", "Just mark it read",
        and "Not now".

### CUJ 2: Read an issue and write about it

*   **Given**: I'm tracking *Absolute Batman*, and the furthest issue I've
    logged is #13.
*   **When**: I run `write absolute batman`.
*   **Then**:
    *   A new entry opens with "#14" suggested in the issue field. I accept it
        with Enter or Tab.
    *   If I write and leave without accepting it, the "Which issue?" sheet
        opens with #14 filled in, and Enter saves it.
    *   As soon as #14 is accepted in the footer, a banner at the top of the
        entry shows the next-issue result. If #15 is out, it asks "#15 is
        out. Start it?". If #15 has a later date, it says "#15 comes out Dec
        10". The editor keeps focus either way.
    *   If #14 was saved through the sheet instead, there's no banner. The
        result shows on the series overview's "Next" line.

### CUJ 3: Read an issue and don't write anything

*   **Given**: I'm tracking *Absolute Batman* at #14.
*   **When**: I run `mark absolute batman`, or click "Mark #15 read" on the
    series overview.
*   **Then**:
    *   A mark for #15 is saved. The tab shows "#15", and the overview lists a
        thin "Read #15" line.
    *   From the bar, it shows one line before closing: "Marked #15 · #16 is
        out" or "Marked #15 · #16 comes out Dec 10".
    *   On the overview, the "Next" line updates.

### CUJ 4: Pick a series back up after a month

*   **Given**: I last read #15. #16 and #17 have come out since.
*   **When**: I open the series tab.
*   **Then**:
    *   The issue list is more than a day old, so it refreshes in the
        background.
    *   The stats bar shows "#15 · 2 out since · day 61".
    *   The newest entries tell me what happened.

### CUJ 5: Add a collected edition

*   **Given**: A trade with an ISBN.
*   **When**: I run `add` with its ISBN, or search its title.
*   **Then**:
    *   Open Library finds it, or Google Books does if Open Library has
        nothing (sending my key when one is set).
    *   On the unit step I tick "Comic (collected edition)".
    *   It's saved as its own tab, read by pages, with percent and pages left
        like a book.

### CUJ 6: No Metron login yet

*   **Given**: Settings has no Metron login.
*   **When**: I type a UPC with `add`.
*   **Then**:
    *   The add screen says "Single issues need a Metron login", with "Open
        Settings" and "Add by hand".
    *   Title searches still find books and collected editions, with the note
        "Series results need a Metron login".

### CUJ 7: Pick a series back up after dropping it

*   **Given**: I stopped reading *Absolute Batman* at #8 in the spring.
*   **When**: I scan #20, or search the series with `add`.
*   **Then**:
    *   The duplicate check says "You stopped this at #8" and offers "Resume"
        and "Back".
    *   Resume reopens that reading, with my entries, my place at #8, and the
        day count from when I first started.
    *   Coming from the #20 barcode, I'm asked "Write about #20 now?".

## Technical Plan (Architecture)

### What changes, in one picture

Parts marked `*` are new. The rest are v1-core's, changed as described below.

```text
command bar / main window / Settings → Accounts*
        │
   CommandParser (+ mark*) ──► CommandRunner ──► Navigator ──► EntryExitGuard
        │                                           │ notice* (next-issue banner)
   AddBookFlow ──► LookupService* ─┬─► OpenLibraryClient   books, trades
        │                          ├─► GoogleBooksClient   books, trades (key)
        │                          └─► MetronClient*       issues, series (login)
        │                                 ▲      ▲
        │                     CredentialStore* (Keychain), read by Google and Metron
        │
   Library (every write) ◄── IssueListRefresher* ◄── NextIssueCheck* (pure)
        │
   SwiftData: Book ─< Reading ─< Entry      (─< means "has many")
              format: book | collected | series*
              Entry kind: session | review | mark*
```

Everything below the views stays in RememberKit, so the iOS app can reuse it.

### Data model

Nothing has shipped, so these are changes to `RememberSchemaV1` itself, not a
new schema version. They follow the same CloudKit rules: a default or
optional on every field.

**`Book`** keeps its name. A series is a `Book` row with
`format = "series"`. (Approved 2026-12-04: renaming the model touches every
file step 1 wrote, for no change in behavior.)

| Field | Type | Notes |
| --- | --- | --- |
| `format` | `String` | New. `"book"` (default), `"collected"`, or `"series"`. Stored as a string with an `unknown` fallback, like units. `"series"` always goes with `progressUnit = "issue"`, and only `Library` sets either one, so they can't disagree. |
| `publisher` | `String?` | New. From Metron for series. Shown under the title. |
| `startYear` | `Int?` | New. Metron's `year_began`. Tells volumes apart: "Absolute Batman (2024)". |
| `issueList` | `Data?` | New. The series' issue list from Metron, saved as JSON. A saved copy, not the source of truth. |
| `issueListFetchedAt` | `Date?` | New. When `issueList` was last fetched. |
| `progressUnit` | `String` | Gains `"issue"` (series only). |
| `source` | `String` | Gains `"metron"`. |

For a series, `sourceID` is the Metron series ID (approved 2026-12-04), and
`pageCount`, `chapterCount`, and `isbn` stay nil. `author` holds the writers
of the issue it was added from, or is empty when it was added from a series
search.

A collected edition is a normal book with `format = "collected"`. Nothing
else about it is different.

**The saved issue list.**
*   Each item has these fields:

    | Field | Type | Notes |
    | --- | --- | --- |
    | `metronID` | `Int` | |
    | `label` | `String` | The number as printed. |
    | `coverURL` | `URL?` | |
    | `coverDay` | `String?` | `"yyyy-MM-dd"`, exactly as Metron sends it. |
    | `storeDay` | `String?` | `"yyyy-MM-dd"`, exactly as Metron sends it. |

*   An item's **release day** is its `storeDay`, else its `coverDay`.
*   Days are kept as strings and compared with today's date in my time zone,
    written the same way. That way a time zone never shifts a release by a
    day.
*   The list is sorted by release day, then the label's leading number, then
    the label. Items with no release day sort last.
*   An issue's **list position** is its 1-based place in that sorted list.
*   The list is saved whole in one field (approved 2026-12-04). It's a few
    hundred small items, so it stays inline in the database.

**`Entry`**

| Field | Type | Notes |
| --- | --- | --- |
| `kind` | `String` | Gains `"mark"`. A mark always has a stopping point and never has text. |
| `progressLabel` | `String?` | New. The issue as printed: "14", "1.1", "Annual 1". Nil for pages and chapters. |
| `progressSourceID` | `String?` | New. The Metron issue ID, when the issue was matched to the list. |
| `progressValue` | `Int?` | For pages and chapters, unchanged. For issues, the list position at the moment it was saved. It's only a fallback (see below). |

**An issue's position is worked out, not trusted.** Wherever a position is
needed, it comes from the current saved list:
1.  by `progressSourceID`
2.  else by `progressLabel` (ignoring case, a leading `#`, and spaces)
3.  else the stored `progressValue`

Refreshing the list never rewrites entries. An issue I typed that wasn't in
the list yet gets its real position once a list that has it is saved.

When an issue isn't in the list, or there's no list, `progressValue` is the
label's leading whole number, or the highest current position + 1 if the
label has no number. That's only a placeholder until the list has it.

**Where I stopped.**
*   **Books and collected editions:** unchanged from v1-core. It's the newest
    entry (by `createdAt`) with a stopping point in the book's unit. Marks
    count.
*   **Series:** the entry (session or mark) with the highest position, worked
    out as above. A tie goes to the newer one. A catch-up note about an older
    issue doesn't move me back. Deleting the furthest mark or entry does
    (approved 2026-12-04).
*   Both are computed per reading, as v1-core's stats are.

### Marks

*   **Making one:**
    *   the `mark <title> [where]` command
    *   "Mark #N read" on the series overview
    *   "Just mark it read" in the add flow

    For a series with no `where`, it marks the next issue after where I am.
    With no saved list, there's no next issue to work out, so the bar shows
    the hint "type the issue: mark <title> #15".
*   **Books get marks too** (approved 2026-12-04). `mark dune 142` saves "Read
    to page 142" with no entry.
*   **Showing them:** a thin line in the overview and the sidebar ("Read #15 ·
    Dec 4", or "Read to page 142 · Dec 4" for a book), for series and books
    alike. Clicking it does nothing. A context menu has "Delete mark".
*   **Getting around:** back/forward and `remember` skip marks, for books and
    series. `remember` opens the newest entry that isn't a mark, or the
    overview if there are none.
*   **Command name:** `mark`, not `read`, so `r` still means `remember`
    (approved 2026-12-04).

### Next issue

**When it runs.** The check runs as soon as an issue is saved as a stopping
point on a series. That happens when I:
*   accept it in the entry footer
*   save it in the "Which issue?" sheet
*   make a mark (from the bar, the overview, or the add flow)
*   pick "Write" in the add flow

**What it does.** `NextIssueCheck` (in RememberKit, pure) reads the saved
list, the position just saved, and today's date in my time zone. It never
waits on the network.

| The next issue in the list | Result |
| --- | --- |
| Its release day is today or earlier | "#15 is out. Start it?" Start opens a new session entry with #15 suggested. Not now closes it. |
| Its release day is after today | "#15 comes out Dec 10". No question. |
| No release day | "#15 has no date yet" (approved 2026-12-04). No question. |
| No next issue, or no list | Nothing. |

**Where the result shows:**
*   **In an entry:** a banner at the top of the entry view, when the issue
    was saved from the footer or the add flow's "Write". The editor keeps
    focus (approved 2026-12-04, a banner and not a sheet). The banner goes
    away when I leave the entry.
*   **After the "Which issue?" sheet:** no banner. That sheet only shows when
    I'm leaving, so the result is only on the series overview's "Next" line
    (decided 2026-12-04).
*   **From the command bar:** one line before the bar closes (see Command
    bar).
*   **On the series overview:** its "Next: #N" line, which always shows the
    current result.

**Refreshing the list.** `IssueListRefresher` (in RememberKit) fetches the
list from Metron and hands it to `Library.replaceIssueList`. It runs at three
moments, and never when a check runs:
*   when I open a series overview and the list is more than 24 hours old, or
    missing
*   when I click "Refresh issues"
*   when I add a series

The refresh runs in the background with a 30-second deadline of its own. If
it fails, the old list stays. If an issue came out since the last refresh, I
see it the next time the overview refreshes (approved 2026-12-04). A series
added by hand is never refreshed.

### Lookup

`BookLookupService` becomes `LookupService` and routes each query. Spaces and
hyphens are stripped first, and the rules run in this order:

| Query | Goes to |
| --- | --- |
| An ISBN (`ISBN.normalize` accepts it) | Open Library, then Google Books, unchanged from step 2. |
| 12 digits, or 13 starting with `0` | Metron, by UPC with no add-on. It can return several issues, and I pick one. |
| 17 digits, or 18 starting with `0` | Metron, by UPC plus add-on. |
| Anything else | A title search. The book chain and Metron's series search run at the same time. The results come back together when both are done. Metron has its own 8-second deadline, and the book chain can take up to 16 seconds, so the worst-case wait stays at v1-core's 16 seconds. If Metron fails or runs out of time, the books still show, with a note. |

A UPC's check digit is tested before any request goes out.

**Metron problems** are shown, not swallowed. The add screen's text comes
from one place, `LookupError.userMessage` (entry C6):

| Problem | For a UPC | As a note above title-search books |
| --- | --- | --- |
| No login | "Single issues need a Metron login" | "Series results need a Metron login" |
| Login rejected (401) | "Metron didn't accept your login" | the same |
| Rate limit (429) | "Metron is busy, try again in a minute" | the same |
| Timeout or network | "Couldn't reach Metron" | the same |

Every case still offers "Add by hand". Settings uses its own shorter texts
(entry C19).

**Google** adds my key to every request when one is set.

**Errors never carry a URL or a header.** `LookupError` is a plain set of
cases, and RememberKit has no logging, so neither the key nor the Metron login
can leak through an error message.

### Keys and logins

*   Settings gets an **Accounts** tab with three fields:
    *   the Google Books key
    *   my Metron username
    *   my Metron password
*   Each is saved in the macOS Keychain (decided 2026-12-04).
*   Each service has a "Check" button that sends one small request with the
    saved values and shows "Works" or the problem.
*   The app is ad-hoc signed, so macOS may ask to allow keychain access again
    after an update. The Accounts tab says so in a footnote. If I click Deny,
    the login counts as missing.

### Adding (changes to v1-core's [Adding a book](./v1-core.md#adding-a-book))

*   **Results** are one screen:
    *   a "Series" section (Metron) above "Books" for title searches
    *   for a UPC, the issue or issues it found, each with its series
*   **Picking a series or an issue** goes through the duplicate check.
    *   **Hard match:** the same `source` and `sourceID`, meaning the Metron
        series ID.
        *   **Reading it now:** "Already reading this", with "Log #14" (when I
            came from an issue) and "Open it".
        *   **Stopped:** "You stopped this at #8", with "Resume" and "Back"
            (CUJ 7). Resume reopens the newest reading.
        *   **Finished:** "You finished this on <date>", with "Resume" and
            "Back". A finished run can get new issues, so it resumes the same
            way.
    *   **Possible match:** the same title once normalized (as for books),
        compared only with other series. The author isn't used, because a
        series' writers change. Books and series never flag each other as
        possible matches, so a trade called "Absolute Batman" doesn't flag
        the series.
    *   **A series added by hand** has no Metron ID, so it only gets the
        possible-match check.
*   **There's no unit step for a series.** Series are always issues.
*   **Saving** waits at most 8 seconds. The cover download and the series
    detail (for the publisher) run at the same time, then the series is
    saved. The issue list is fetched after that, in the background, by
    `IssueListRefresher`. From a scanned issue, the cover is that issue's.
    From a series search there's no cover yet, so the refresh downloads the
    first issue's cover once the list arrives.
*   **After saving from an issue:** "Write about #14 now?" with "Write", "Just
    mark it read", and "Not now". From a series search: "Write an entry
    now?", as for books.
*   **Picking a book:** the unit step adds "Comic (collected edition)", which
    sets `format = "collected"`.
*   **Add by hand** gets a "Series" choice with a name and a publisher. Issues
    are typed when I write or mark.

### Command bar (changes to v1-core's [Command bar](./v1-core.md#command-bar))

The bar stays a text field with suggestions (approved 2026-12-04).

*   **New command `mark <title> [where]`:**
    *   It matches current reads, like `write`. The title and the "where" part
        are split by `BookMatcher` (entry C16), since only the matched book
        says whether it's a series.
    *   For a series, `where` is everything after the last `#`
        (`mark absolute batman #15`, `mark absolute batman #annual 1`).
        Titles like "X-Men 97" keep their numbers.
    *   For a book, `where` is a trailing whole number after a space
        (`mark dune 142`).
    *   With no `where`: a series takes the next issue. A book shows the hint
        "type the page: mark dune 142", and Enter does nothing, like an empty
        `finish`.
    *   After saving, the bar shows one line, then closes after 3 seconds or
        on any key:
        *   "Read to page 142"
        *   "Marked #15 · #16 is out"
        *   "Marked #15 · #16 comes out Dec 10"
        *   "Marked #15"

        *   "Marked #15 · #16 has no date yet"

        Errors such as "This book has 320 pages" show in the same spot.
    *   **If the open entry has to be finished first** (it needs a page or an
        issue), the bar hides and the main window shows the sheet, as for
        every other command. The mark is saved after the sheet. There's no
        bar left to show the result line, so the series overview's "Next"
        line shows it, and an error goes to the main window's error message
        as in v1-core.
*   **`write <series>`** opens a new entry with the next issue suggested.
*   **Suggestions** show "Absolute Batman (2024) · #15" for series.

### Suggested issues

A suggested issue shows in the entry footer's issue field as placeholder
text. It only becomes the entry's stopping point when I accept it (Enter or
Tab in the field). If I write and leave without accepting, the "Which issue?"
sheet opens with it filled in (approved 2026-12-04). If I leave with nothing
written, the empty entry is deleted as usual. Opening an entry never counts
as reading an issue.

### Main window (changes to v1-core's [Main window](./v1-core.md#main-window))

*   **Tabs and sidebar:** series sit with books, with the same ordering rules.
    Series and collected editions get a small comic icon, a built-in SF
    Symbol (approved 2026-12-04).
*   **Series overview:**
    *   cover, title and year, and publisher
    *   the "Next: #N" line
    *   entries and marks grouped under issue headers, furthest issue first
*   **Overview actions:**
    *   reading now: New entry, Mark #N read, Refresh issues, Finish, Stop
        reading, Edit series, Delete series
    *   finished or stopped: Resume, Edit series, Delete series
*   **Finish and Stop reading** both work on a series (approved 2026-12-04).
    Finish is for a run that ended: it asks for a review and a rating, as for
    a book. Stop reading drops it with no review. Either can be resumed.
*   **Entry footer:** the issue field, "Issue [#15]". It suggests up to 5
    labels on each side of where I am, and takes any text.
*   **Edit series:** title and publisher.
*   **Book overview:** book marks show as thin lines in the entry list, like
    on the series overview.

### Required progress (changes to v1-core's [Required progress](./v1-core.md#required-progress))

`EntryExitGuard` gains these rows:
*   **A mark:** leave.
*   **A session entry on a series, with text and no saved issue:** ask
    "Which issue?", with the suggested issue filled in. The answer is a label:
    it can't be blank, and any other text is allowed. There's no total to
    check against.
*   **A session entry on a series with no text and no saved issue:** delete
    and leave, as for books.

Running `mark` from the bar, and Start on the next-issue banner, are both
ways of leaving, like v1-core's other commands.

### Stats (changes to v1-core's [Stats](./v1-core.md#stats))

For a series:
*   **current issue:** "#15", the label of where I am
*   **out since:** "2 out since", the number of issues after my position
    whose release day is today or earlier. Left out when it's 0.
*   **day:** "day 61", the same as books
*   **no percent and no estimate**

Example: "#15 · 2 out since · day 61". Collected editions show book stats.

### Changes to v1-core's NFRs and risks

These are edits to v1-core's [Non-Functional
Requirements](./v1-core.md#non-functional-requirements) and [Risks &
Mitigations](./v1-core.md#risks--mitigations), made in entry C29.

*   **Privacy:**
    *   "No accounts" becomes "a Metron login and a Google key, both
        optional and kept in the Keychain".
    *   "The only network calls are book lookups and cover downloads" adds
        Metron lookups and issue-list refreshes.
    *   Metron gets the same generic User-Agent as the other clients, plus the
        login. Nothing else about me is sent.
*   **Performance:** the worst-case add wait stays 16 seconds, since the
    Metron search runs alongside the book search. A list refresh can take up
    to 30 seconds, in the background.
*   **New risks:**

    | Risk | Mitigation |
    | --- | --- |
    | Metron is down or rate-limits me | Every problem has a message and "Add by hand". Writing and marking never need Metron. Next-issue dates, "out since", and suggestions use the last saved list. |
    | macOS asks for keychain access after updates | Accepted while the app is ad-hoc signed (decided 2026-12-04). A stable signing identity is listed under Future Improvements. |
    | My login or key ends up in a test fixture in the public repo | `FixtureSecretsTests` (entry C9) fails if a fixture contains an `Authorization:` header, `key=`, or the `METRON_USER` or `METRON_PASS` values when they're set. |
    | A dev store created before C1 won't open | No app exists before v1-core step 4, so there's no store yet. If a local spike made one, delete it. |

*   **Changed risk:** Google's shared 429 quota is now mitigated by my own
    key.

## Alternatives Considered

### Alternative A: Comics after v1, in a schema V2

*   **What:** ship books only, then add comics with a migration.
*   **Pros:** the first release comes sooner.
*   **Cons:** a migration on my only copy of my notes, and a less useful first
    release.
*   **Rejected:** nothing has shipped, so folding comics in costs no
    migration ([decision](./decisions.md#comics-are-in-v1)).

### Alternative B: Every issue is its own item (Longbox's model)

*   **Pros:** matches Longbox, and each issue has its own record.
*   **Cons:** a 60-issue run is 60 rows, and notes about one story get split
    across them.
*   **Rejected:** the series is the tab, and issues are where I stopped
    ([decision](./decisions.md#a-comic-tab-is-the-series)).

### Alternative C: Where I stopped stored on the reading

*   **Pros:** moving forward changes one field.
*   **Cons:** the place is stored twice, and deleting an entry doesn't move it
    back.
*   **Rejected:** marks keep one rule for where I am
    ([decision](./decisions.md#moving-forward-without-writing-is-a-mark)).

### Alternative D: A separate progress record

Rejected for the same reasons as v1-core's [Alternative
G](./v1-core.md#alternative-g-progress-as-a-separate-progressmark-record): an
extra model and relationship.

### Alternative E: Issue numbers as a label plus a decimal sort number

*   **Pros:** works with no lookup.
*   **Cons:** "Annual 1" has no number to sort by, and with no list nothing
    can count the issues out since.
*   **Rejected:** Metron's list gives the order and the "out since" count
    ([decision](./decisions.md#issue-numbers-are-a-label-plus-the-metron-id)).

### Alternative F: Issue numbers as text only

*   **Cons:** no "out since" count, and "Annual 1" always looks like the
    furthest issue.
*   **Rejected:** the next-issue check needs the list order.

### Alternative G: Comic Vine instead of Metron

*   **Pros:** a bigger catalog, and a key instead of a password.
*   **Cons:** I believe its API has no UPC search, but I haven't checked. If
    so, there's no barcode path.
*   **Rejected:** barcodes are how I find single issues, and Longbox already
    uses Metron's UPC lookup
    ([decision](./decisions.md#metron-finds-single-issues)).

### Alternative H: No comics database

*   **Cons:** no barcode lookup, no covers, no list order, no next-issue
    dates.
*   **Rejected:** it loses the barcode path and the next-issue check.

### Alternative I: Keys in a private file or a hand-edited file

*   **Pros:** no keychain prompts after updates.
*   **Cons:** the Metron password sits in plain text.
*   **Rejected:** the Keychain, with the prompts accepted
    ([decision](./decisions.md#keys-and-logins-go-in-settings-and-the-keychain)).

### Alternative J: A collected edition moves the series forward

*   **Pros:** one tab per story, whatever the format.
*   **Cons:** Open Library and Google don't give the series or the issue
    range, so I'd type them every time, and crossover trades have no single
    series.
*   **Rejected:** a trade is its own tab read by pages
    ([decision](./decisions.md#a-collected-edition-is-its-own-tab)).

### Alternative K: A collected edition tracked by issue

*   **Cons:** a third kind of progress, a range typed by hand, and the page
    count goes unused.
*   **Rejected:** pages give percent and pages left with no new code.

### Alternative L: Other next-issue behaviors

*   **Show and fill in, never ask:** no prompt at all. Rejected: I want to be
    asked when the next issue is actually out.
*   **Always ask (Longbox):** asks even when the next issue isn't out.
*   **Never:** hides that I'm behind.
*   **Refresh first, then check:** always current, but up to an 8-second wait
    every time, and long series can keep timing out.
*   **Rejected:** ask only when it's out, using the saved list
    ([decision](./decisions.md#next-issue-ask-only-if-its-out),
    [decision](./decisions.md#check-the-next-issue-right-away)).

### Alternative M: Store each entry's list position

*   **Pros:** reading a position is one field.
*   **Cons:** every refresh rewrites old entries, typed issues keep guessed
    positions, and with sync every refresh would edit many records on every
    Mac.
*   **Rejected:** positions are worked out from the saved list
    ([decision](./decisions.md#issue-numbers-are-a-label-plus-the-metron-id)).

### Alternative N: Series go by the newest entry, like books

*   **Pros:** one rule for books and series.
*   **Cons:** a catch-up note about an older issue moves me back.
*   **Rejected:** series go by the furthest issue
    ([decision](./decisions.md#a-series-goes-by-the-furthest-issue)).

### Alternative O: Writing counts as accepting the suggested issue

*   **Pros:** one less keypress.
*   **Cons:** a note about #14 written in a #15 entry saves #15 without me
    seeing it.
*   **Rejected:** ask instead
    ([decision](./decisions.md#if-i-didnt-confirm-the-issue-ask)).

### Alternative P: Read again, carrying the place over

*   **Pros:** stats start fresh ("day 1") with the right next issue.
*   **Cons:** one more rule, a reading that starts with a copied mark.
*   **Rejected:** Resume reopens the reading
    ([decision](./decisions.md#resume-a-stopped-series)).

### Alternative Q: Follow-up questions in the command bar

*   **Pros:** fewer keystrokes.
*   **Cons:** the bar hides when it loses focus, so a half-answered question
    gets lost.
*   **Rejected:** the bar stays a text box
    ([decision](./decisions.md#the-command-bar-stays-a-text-box)).

### Alternative R: Series only get Stop reading

*   **Cons:** no closing review or rating for a series that ended.
*   **Rejected:** both actions stay
    ([decision](./decisions.md#finish-and-stop-reading-both-work-on-a-series)).

## Future Improvements

*   **Camera scanning**, through Continuity Camera or the iOS app.
*   **A stable signing identity.** A long-lived self-signed code-signing
    certificate would keep the keychain approval across updates without a
    paid account. It's a release decision for v1-core.
*   **Trades marking their issues read.** If Metron lists the issues a trade
    collects (not checked yet), finishing a trade could offer "Mark Absolute
    Batman #6 read?".

## Detailed Implementation Plan

### Before starting

*   **Order.** The comics work is four steps, CA to CD. CA runs right after
    v1-core build step 2 and before v1-core step 3, so step 3's logic is
    written once with comics in it. The other three run together with v1-core
    steps:

    | Step | Runs with | Entries | Done when |
    | --- | --- | --- | --- |
    | CA. Kit: data and lookup | after v1-core step 2 | C1-C9 | All RememberKit tests pass, including the CA tests and the step 1 and 2 tests changed as entry C9 lists. |
    | CB. Kit: logic | v1-core step 3 | C10-C17 | All RememberKit tests pass, and v1-core's iOS build check (`xcodebuild` builds RememberKit for an iOS Simulator destination) passes. |
    | CC. App: settings and windows | v1-core steps 4-5 | C18-C25 | All RememberKit tests still pass. The build has no warnings. Manual checks M1-M7 pass. |
    | CD. App: command bar and docs | v1-core steps 6-7 | C26-C31 | All RememberKit tests still pass. Manual checks M8-M10 pass. The README steps work from a fresh clone. |

*   **Which text wins.** Where a C entry and any v1-core entry it modifies
    differ, the C entry wins. Entry C29 lists the v1-core text to update.
*   **Metron account.** Recording the Metron fixtures needs the maintainer's
    own Metron login, read from the environment (`METRON_USER`,
    `METRON_PASS`) by the `curl` commands in C9. `FixtureSecretsTests` (C9)
    fails if a fixture contains the login, the key, or an `Authorization:`
    header.
*   **Metron API.** The base URL is `https://metron.cloud/api`. Lists are
    paginated as `{ count, next, previous, results }`. The fields used:
    *   **issue:** `id`, `number`, `cover_date`, `store_date`, `image`,
        `series { id, name, volume, year_began }`, and
        `credits [{ creator, role [{ name }] }]`
    *   **series list item:** `id`, `series` (a display name that includes
        the year), `year_began`, `issue_count`
    *   **series detail:** `id`, `name`, `year_began`, `publisher { name }`,
        `issue_count`
    *   **issue list item:** `id`, `number`, `cover_date`, `store_date`,
        `image`

    The C9 fixtures confirm these names. Where a recorded response differs,
    the recorded field names are used, and the difference goes in DEVLOG.
*   **Placeholders.** `<n>`, `<label>`, `<date>`, and `<title>` stand for
    values filled in at run time.

### Target Files to Create/Modify

#### Step CA: Kit data and lookup

##### C1. `Packages/RememberKit/Sources/RememberKit/Models/Values.swift` (Modify)

*   **Changes:**
    *   `EntryKind` gains `.mark` (`"mark"`).
    *   `ProgressUnit` gains `.issue` (`"issue"`).
    *   `BookSource` gains `.metron` (`"metron"`).
    *   New `BookFormat`: `.book`, `.collected`, `.series`, and
        `.unknown(String)`, with `init(rawString:)` and `rawString`, like
        the other enums.
*   **Why:** comics need the new unit, kind, source, and format, and each
    stored string keeps its `unknown` fallback. `ProgressUnit`'s doc comment,
    which calls `"issue"` a future unit, is updated.
*   **Tests:** each new case round-trips, and `"comic"` gives
    `BookFormat.unknown("comic")`. The changes to existing tests are in C9.

##### C2. `Packages/RememberKit/Sources/RememberKit/Models/RememberSchemaV1.swift` (Modify)

*   **Changes:**
    *   `Book` gains `format: String = "book"`, `publisher: String?`,
        `startYear: Int?`, `issueList: Data?` (inline, with no external
        storage), and `issueListFetchedAt: Date?`.
    *   `Entry` gains `progressLabel: String?` and
        `progressSourceID: String?`.
    *   The version stays `1.0.0`.
*   **Why:** the fields in the Technical Plan's Data model section.

##### C3. `Packages/RememberKit/Sources/RememberKit/Models/Model+Helpers.swift` (Modify)

*   **New helpers:**
    *   `Book.formatValue: BookFormat`
    *   `Book.isSeries` (`formatValue == .series`)
    *   `Book.issues: IssueList?`, which decodes `issueList` and gives nil
        when it's missing or unreadable
    *   `Entry.isMark`
    *   `Book.currentStop(in reading: Reading) -> (value: Int, label: String?)?`.
        This is the "where I stopped" rule from the data model: for books, the
        newest entry with a stopping point; for series, the entry with the
        highest position from `IssueList.position(for:)`. `value` is that
        worked-out position for series, not the stored `progressValue`. C14's
        stats, C12's check, and the footer's suggestion use it.
    *   `Book.navigableEntries` gives the entries that aren't marks, oldest
        first, across all readings. Back/forward (C22) and `remember` (C26)
        use it.
*   `hasProgress` already counts any entry with a `progressValue`, so marks
    count with no change.
*   **Why:** the views, stats, and check share one rule.
*   **Tests:** `currentStop` on a book (newest wins), and on a series
    (furthest wins, even when an older issue was written later).
    `navigableEntries` leaves out marks.

##### C4. `Packages/RememberKit/Sources/RememberKit/Comics/IssueList.swift` (Create)

*   **Type:** `public struct IssueList: Codable, Equatable, Sendable` with
    `items: [Item]`.
    *   Each `Item` is `{ metronID: Int, label: String, coverURL: URL?,
        coverDay: String?, storeDay: String? }`.
    *   `Item.releaseDay` is `storeDay ?? coverDay`.
*   **Building and saving:**
    *   `init(items:)` sorts by release day, then the label's leading number
        (`\d+(\.\d+)?`), then the label. Nil days go last, and a label with no
        number goes after the numbered ones.
    *   `init(data:) throws` decodes, then re-sorts the same way.
    *   `encoded() -> Data`.
*   **Positions:**
    *   `position(ofMetronID:) -> Int?` and `position(ofLabel:) -> Int?`
        give the 1-based place. Labels match ignoring case, a leading `#`,
        and spaces.
    *   `position(for entry: Entry) -> Int?` uses the source ID, then the
        label, then `entry.progressValue`.
    *   `static func placeholderPosition(label: String, highest: Int?) -> Int`
        gives the label's leading whole number, else `(highest ?? 0) + 1`.
*   **Next and out since:**
    *   `next(after position: Int?) -> Item?`. With nil, it's the first item.
    *   `outSince(after position: Int?, today: String) -> Int` counts the
        items after `position` whose release day is `<= today`. With a nil
        position it's 0.
*   **Days:**
    *   `static func day(_ date: Date, calendar: Calendar) -> String` gives
        `"yyyy-MM-dd"` in that calendar's time zone.
    *   `static func displayDay(_ day: String, today: String) -> String` gives
        "Dec 10", or "Dec 10, 2027" when the year differs from today's. It
        uses a fixed `en_US_POSIX` formatter in UTC on the day string alone,
        so no time zone can shift it.
*   **Tests (`IssueListTests`):**
    *   sorting, with mixed days, a nil day, "1.1" after "1", and "Annual 1"
        placed by its day
    *   finding a position by ID, by label (`"#14"`, `" 14"`, `"annual 1"`),
        and falling back to the stored value
    *   `placeholderPosition` with `label: "14"` and `label: "Annual 1"`
    *   `next(after: nil)`, and `next` after the last item
    *   `outSince` when caught up, with 2 newer out, and with a future one
    *   `day()` in `America/Los_Angeles` at 23:30 gives that local day
    *   `displayDay("2026-12-10", today: "2026-12-04")` is "Dec 10", and with
        today in 2027 it's "Dec 10, 2026"
    *   encode then decode gives an equal list

##### C5. `Packages/RememberKit/Sources/RememberKit/Comics/UPC.swift` (Create)

*   **Type:** `public enum UPC` with `normalize(_:) -> String?`.
*   **Rules:**
    *   Strip spaces and hyphens. If anything left isn't a digit, the result
        is nil.
    *   If there are 13 or 18 digits and the first is `0`, drop the `0`. This
        is the EAN-13 form of a UPC-A, with or without the add-on. The code is
        then checked by the 12- or 17-digit rule.
    *   **12 or 17 digits:** the first 12 must pass the UPC-A check: 3 × (the
        sum of the digits in places 1, 3, …, 11) + (the sum of the digits in
        places 2, 4, …, 12) must be a multiple of 10. The add-on has no check
        digit. Return all the digits.
    *   **Any other length:** nil.
*   **Tests (`UPCTests`):** a valid 12, a valid 17, the 17 typed as "12 digits
    space 5 digits", a bad check digit, the 13- and 18-digit leading-0 forms,
    letters, and 15 digits.

##### C6. `Packages/RememberKit/Sources/RememberKit/Lookup/` (Modify): `HTTPClient.swift`, `GoogleBooksClient.swift`

*   **`HTTPClient`:**
    *   The requirement becomes
        `get(_ url: URL, headers: [String: String]) async throws -> Data`.
    *   An extension keeps `get(_ url:)`, which calls it with `[:]`.
    *   `URLSessionHTTPClient` sets each header. `Authorization` is one of
        the headers URLSession reserves. Setting it by hand is expected to
        work for Basic auth, and M1's Metron Check confirms it.
    *   `LookupError` gains `.missingLogin`, `.unauthorized`, and `.busy`.
        `MetronClient` throws `.missingLogin` itself, and is the only place
        that maps statuses to the other two (401 → `.unauthorized`, 429 →
        `.busy`).
    *   `LookupError` gains `userMessage(forUPC: Bool) -> String`, the texts
        in the Technical Plan's Metron problems table. The add screen uses
        it.
*   **`GoogleBooksClient`:**
    *   `init(http:credentials: (any CredentialStore)? = nil)`.
    *   When `googleBooksKey` is set and not blank, every request adds
        `key=<key>`.
    *   The "No API key" doc comment is updated.

##### C7. `Packages/RememberKit/Sources/RememberKit/Credentials/CredentialStore.swift` (Create)

*   **Types:**
    *   `public enum CredentialKey: String, Sendable`, with
        `googleBooksKey`, `metronUsername`, and `metronPassword`.
    *   `public protocol CredentialStore: Sendable`, with
        `get(_: CredentialKey) -> String?` and
        `set(_: String?, for: CredentialKey) throws`.
*   **`KeychainCredentialStore`** is a stateless `final class`, so it's
    `Sendable`.
    *   It uses generic passwords with service `com.peds24.remember` and the
        key's raw value as the account.
    *   It uses the file-based keychain, not the data-protection keychain,
        which needs an entitlement an ad-hoc app doesn't have.
    *   `set` adds the item, and updates it on `errSecDuplicateItem`.
        `set(nil)` or `""` deletes it, and `errSecItemNotFound` on delete
        counts as success.
    *   `get` uses `kSecReturnData` with `kSecMatchLimitOne`. Any failure,
        including a denied prompt, returns nil, which shows as a missing
        login.
*   **`InMemoryCredentialStore`** is a `final class` that holds a
    `Mutex<[CredentialKey: String]>` (from Synchronization). It's for tests
    and previews.
*   **Tests (`CredentialStoreTests`):** the in-memory store round-trips, and
    `""` clears a value. The keychain store is checked by hand (M1), since
    `swift test` runs unsigned and can't count on keychain access.

##### C8. `Packages/RememberKit/Sources/RememberKit/Lookup/` (Create): `MetronClient.swift`, `ComicCandidates.swift`; (Rename and modify) `BookLookupService.swift` → `LookupService.swift`

*   **`ComicCandidates.swift`** (both types `Equatable` and `Sendable`):
    *   `SeriesCandidate { metronID: Int, name: String, startYear: Int?,
        publisher: String?, issueCount: Int? }`
    *   `IssueCandidate { metronID: Int, label: String, series:
        SeriesCandidate, coverURL: URL?, writers: String, coverDay: String?,
        storeDay: String? }`
*   **`MetronClient`** is a `public struct MetronClient: Sendable`, made
    with `init(http:credentials:)`:
    *   **Auth:** every request sends `Authorization: Basic
        <base64(user:pass)>`. With no username or password, it throws
        `.missingLogin` before sending anything.
    *   **`issues(upc:) -> [IssueCandidate]`:**
        *   `GET /issue/?upc=<code>`, then `GET /issue/<id>/` for the first 5
            results, in parallel. `LookupService` runs the whole call under
            `providerDeadline`.
        *   A failed detail request drops only that issue. If every one fails,
            the first error is thrown.
    *   **`series(name:) -> [SeriesCandidate]`:** `GET /series/?name=<q>`,
        first 10. `name` is the display `series` with a trailing ` (<year>)`
        removed.
    *   **`seriesDetail(id:) -> SeriesCandidate`:** `GET /series/<id>/`.
        Maps `name`, `year_began`, `publisher.name`, and `issue_count`.
    *   **`issueList(seriesID:) -> IssueList`:**
        *   `GET /series/<id>/issue_list/`, following `next` until it's nil.
        *   It accepts a paginated object or a plain array.
        *   The page size is whatever Metron returns (C9 records it). There's
            no page cap, because the refresh deadline bounds it.
    *   **Fields:** days are kept as the `yyyy-MM-dd` strings Metron sends.
        `label` is `number`, and `coverURL` is `image`.
    *   **Writers:** the credits whose role names contain "writer" (ignoring
        case). If none do, every credit. Duplicates are removed, the order is
        kept, and they're joined with ", ".
*   **`LookupService`** (replaces `BookLookupService`; the `LookupResult`
    enum is deleted):
    *   **Init:**
        `init(openLibrary:googleBooks:metron:http:providerDeadline: Duration = .seconds(8), coverDeadline: Duration = .seconds(5), refreshDeadline: Duration = .seconds(30))`.
        The step 2 `convenience init(http:)` becomes
        `convenience init(http: HTTPClient = URLSessionHTTPClient(), credentials: any CredentialStore)`.
    *   **Results:** `lookup(_:) async -> LookupResults`, where
        `LookupResults` is `Equatable` with
        `{ books: [BookCandidate], series: [SeriesCandidate], issues:
        [IssueCandidate], metronProblem: LookupError? }`. `isEmpty` is true
        when all three lists are empty, whatever `metronProblem` holds.
    *   **Routing:** follows the Lookup table, after trimming.
        *   A blank query → empty.
        *   A title search runs the book chain and `metron.series(name:)`
            together (`async let`), with Metron under its own
            `providerDeadline`. The call returns when both are done.
    *   **Metron errors** go in `metronProblem`, and Metron's results stay
        empty:
        *   a `LookupError` as it is
        *   a timeout → `.timedOut`
        *   anything else → `.network`
    *   **Cancellation:** a cancelled lookup returns empty without asking the
        next source, as in step 2.
    *   **Other calls:** `seriesDetail(id:) async -> SeriesCandidate?` runs
        with `providerDeadline`. `issueList(seriesID:) async -> IssueList?`
        runs with `refreshDeadline`. Both give nil on failure. A
        `sourceID` that isn't a number means there's nothing to fetch, and
        gives nil. `downloadCover` is unchanged.

##### C9. Step CA tests and fixtures under `Packages/RememberKit/Tests/RememberKitTests/`

*   **Fixtures** (Create, under `Fixtures/`). Each is recorded with
    `curl -u "$METRON_USER:$METRON_PASS" -A "Remember (macOS)" '<url>' -o <file>`.

    | File | Request |
    | --- | --- |
    | `metron-upc-absolute-batman-1.json` | `/issue/?upc=<UPC plus add-on of Absolute Batman #1, read off a real copy or its Metron page>` |
    | `metron-issue-<id>.json` | `/issue/<id>/` for that issue |
    | `metron-series-search-absolute-batman.json` | `/series/?name=absolute batman` |
    | `metron-series-<id>.json` | `/series/<id>/` |
    | `metron-issue-list-<id>.json` | `/series/<id>/issue_list/` |
    | `metron-issue-list-two-pages-p1.json`, `-p2.json` | Made by hand from the recorded list: split in two, with `next` pointing at p2 |
    | `metron-upc-empty.json` | `/issue/?upc=<a valid UPC Metron doesn't have>` |
    | `metron-upc-12-digit.json` | Made by hand from `metron-upc-absolute-batman-1.json`: the same request with only the 12-digit UPC, and `results` holding two issues (#1 and a variant-cover issue). The second issue gets a `metron-issue-<id>.json` made by hand from the first. |

*   **Existing files that change:**
    *   **`ValuesTests.swift` (Modify):** `unknownUnitIsKeptAsIs` uses
        `"volume"`, since `"issue"` is now known.
    *   **`Support/StubHTTPClient.swift` (Modify):**
        *   It implements `get(_:headers:)`.
        *   It keeps `calls: [URL]` and adds a separate
            `headers: [[String: String]]`, one entry per call.
        *   `.badStatus(401)` and `.badStatus(429)` responses are supported
            as they are.
    *   **`GoogleBooksClientTests.swift` (Modify):** the existing tests
        compile unchanged, because `credentials:` defaults to nil. New tests
        cover the `key=` parameter: present when a key is set, absent when
        not.
    *   **`BookLookupServiceTests.swift` → `LookupServiceTests.swift`
        (Rename and modify):**
        *   `== .nothing` becomes `.isEmpty`.
        *   `case .found(let books)` becomes `results.books`.
        *   The test helper builds the service with
            `MetronClient(http: stub, credentials: InMemoryCredentialStore())`.
        *   Title queries now also expect `metronProblem == .missingLogin`.
*   **New test files:**
    *   **`MetronClientTests`:**
        *   a UPC gives one issue with its series name (no year), a writer,
            and a label
        *   the Basic header is sent
        *   no login → `.missingLogin`, with no request made
        *   401 → `.unauthorized`, and 429 → `.busy`
        *   one failed detail request drops that issue
        *   a series search maps `year_began` and strips the year from the
            name
        *   a two-page list gives every item, sorted
    *   **`LookupServiceTests` additions:**
        *   a 17-digit UPC goes to Metron only
        *   a title search returns books and series
        *   Metron delayed past its deadline still returns the books, with
            `metronProblem == .timedOut`
        *   a UPC with no login gives empty results with
            `metronProblem == .missingLogin`
        *   an unknown UPC (`metron-upc-empty.json`) gives empty results and
            no problem
        *   a 12-digit UPC (`metron-upc-12-digit.json`) gives both issues
    *   **`FixtureSecretsTests`:** fails if any file in `Fixtures/`
        contains `Authorization:`, `key=`, or the values of `METRON_USER` or
        `METRON_PASS` when they're set. It doesn't look for the word "Basic",
        which can show up in comic descriptions.
    *   **Also:** `IssueListTests`, `UPCTests`, and `CredentialStoreTests`
        (C4, C5, C7), and the `currentStop` tests (C3).

#### Step CB: Kit logic (with v1-core step 3)

##### C10. `Packages/RememberKit/Sources/RememberKit/Library/LibraryError.swift` (Modify)

*   **New cases, with `errorDescription`:**
    *   `.progressOnMark`: "A mark can't change. Delete it and mark again."
    *   `.useIssue`: "Series use issues, not pages."
    *   `.notASeries`: "Only series have issues."
    *   `.blankIssue`: "Type an issue number."
    *   `.issueNeeded`: "Type the issue, like #15."
    *   `.notStopped`: "This series is still being read."
*   A blank series name uses the existing `.blankTitle`.

##### C11. `Packages/RememberKit/Sources/RememberKit/Library/Library.swift` (Modify)

Every new method saves and `throws`, like the existing ones.

*   **Adding:**
    *   `addBook(_:unit:chapterCount:cover:format: BookFormat = .book)`.
        Passing `.series` is a programmer error (`precondition`).
    *   `addSeries(_ series: SeriesCandidate, writers: String, issues:
        IssueList?, cover: Data?) throws -> Book` sets:
        *   `format "series"` and unit `"issue"`
        *   source `"metron"`, with `sourceID` set to the series ID as a
            string
        *   `startYear`, `publisher`, `author = writers`, `issueList`, and
            `issueListFetchedAt` (now when `issues` is given, else nil)

        It also creates the first reading.
    *   `addManualSeries(name: String, publisher: String?) throws -> Book`
        works the same, with source `"manual"` and no list. A blank name
        throws `.blankTitle`.
    *   `setCoverIfMissing(_ data: Data, on book:) throws` is for the
        refresher, which fills in a series-search cover later.
*   **Stopping points:**
    *   `addMark(on book: Book, value: Int?, label: String?) throws -> Entry`
        (`addMark(on:value:label:)`):
        *   **Pages or chapters:** `value` is required, and it's checked like
            `setProgress`.
        *   **Series with a label:** the label is cleaned and matched as for
            `setIssue` below.
        *   **Series with no label:** it uses `issues.next(after:
            currentStop?.value)`. With no list or no next issue, it throws
            `.issueNeeded`.
        *   It throws `.noOpenReading` when there's no open reading.
    *   `setIssue(_ label: String, on entry:) throws`:
        *   It trims the label and drops a leading `#`. A blank label throws
            `.blankIssue`.
        *   On a list match, it stores the list's spelling of the label, the
            Metron ID in `progressSourceID`, and the list position in
            `progressValue`.
        *   With no match, it stores the cleaned label and
            `IssueList.placeholderPosition(label:highest:)`, where `highest`
            is `currentStop?.value` for the entry's reading.
        *   It sets `progressUnit = "issue"`.
        *   It throws `.notASeries` on a book, and `.progressOnReview` on a
            review.
    *   `setIssue(metronID:label:on:) throws` is used by the add flow's
        "Write", which already knows the ID. It works the same, using the ID
        for the match.
    *   `setProgress` throws `.progressOnMark` on a mark and `.useIssue` on a
        series.
*   **The issue list:** `replaceIssueList(_ list: IssueList, on book:)
    throws` saves it and sets `issueListFetchedAt = now`. It never touches
    entries.
*   **Series:**
    *   `resume(_ book:) throws` reopens the newest ended reading, keeping its
        review entry if there is one. It throws `.notStopped` if a reading is
        open. It shares a private helper with the existing `undoFinish(_:)`,
        which does the same thing but throws `.nothingToUndo`.
    *   `updateSeries(_:title:publisher:) throws` checks the title like
        `updateBook`.
*   **Duplicates:**
    *   `duplicate(ofSeriesNamed name: String, metronID: Int?) throws ->
        DuplicateMatch?` is new code:
        *   **Hard match:** when `metronID` is given, a book with source
            `"metron"` and that `sourceID`.
        *   **Possible match:** `LibraryOrdering.normalizedKey(title:
            author: "")` on the name, against the same key for every book
            with `format == "series"`.
        *   A manual series passes `metronID: nil`.
    *   The existing `duplicate(of: BookCandidate)` leaves out books with
        `format == "series"` from its possible-match step. Its hard match
        doesn't change.
*   **Tests (`LibraryTests` additions):**
    *   `addSeries` gives a current read with unit issue
    *   `addMark` by label finds the ID and takes the list's spelling of the
        label, and `"#15"` is stored as `"15"`
    *   a typed label missing from the list gets a placeholder, then the real
        position once `replaceIssueList` adds it, with no entry rewritten
    *   `addMark` with no label marks the next issue, and with no list throws
        `.issueNeeded`
    *   the series stopping point is the furthest issue: mark #15, then a note
        on #14, still gives #15. Deleting #15 gives #14.
    *   `resume` reopens and keeps the entries, and throws `.notStopped` when
        a reading is open
    *   a series duplicate is a hard match, a manual series is a possible
        match by name, and a book named the same is neither
    *   `addMark` on a page book checks against the total
    *   `setProgress` on a series throws `.useIssue`, and `setIssue` on a book
        throws `.notASeries`

##### C12. `Packages/RememberKit/Sources/RememberKit/Comics/NextIssueCheck.swift` (Create)

*   **Type:** `public enum NextIssueResult: Equatable`, with these cases:
    *   `askToStart(IssueList.Item)`
    *   `comesOut(IssueList.Item, day: String)`
    *   `noDate(IssueList.Item)`
    *   `nothing`
*   **Function:** `NextIssueCheck.result(list: IssueList?, position: Int?,
    today: String) -> NextIssueResult`. It compares day strings, so an issue
    whose release day is today gives `askToStart`. With a nil position, the
    next issue is the first one.
*   **Tests (`NextIssueCheckTests`):** out yesterday, out today, out tomorrow,
    no date, at the last issue, a nil position, and a nil list.

##### C13. `Packages/RememberKit/Sources/RememberKit/Comics/IssueListRefresher.swift` (Create)

*   **Type:** `@MainActor public final class IssueListRefresher`, made with
    `init(library:lookup:now: @escaping () -> Date = Date.init)`.
*   **Methods:**
    *   `refreshIfStale(_ book:) async` refreshes when `book.isSeries`, the
        source is `"metron"`, and `issueListFetchedAt` is nil or more than 24
        hours before `now()`.
    *   `refresh(_ book:) async`:
        1.  It calls `lookup.issueList(seriesID:)`, then
            `library.replaceIssueList` when the call works.
        2.  If the book has no cover and the list's first item has a
            `coverURL`, it calls `lookup.downloadCover`, then
            `library.setCoverIfMissing`.
    *   A failure leaves the old list. A manual series is never refreshed.
    *   A book that's already refreshing isn't refreshed twice. It keeps a
        set of the book IDs in flight.
*   **Tests:**
    *   a stale list refreshes, and a fresh one doesn't
    *   a manual series doesn't refresh
    *   a failure keeps the old list
    *   two calls at once make one request
    *   a series with no cover gets the first issue's cover

##### C14. `Packages/RememberKit/Sources/RememberKit/Stats/BookStats.swift` (Modify, created in v1-core step 3)

*   **Changes:**
    *   It gains `issueLabel: String?` and `outSince: Int?`.
    *   It uses `Book.currentStop(in:)` for the position.
    *   For a series:
        *   `issueLabel` is the label of the stopping point.
        *   `outSince` comes from `IssueList.outSince`, with `today` written
            as a day string.
        *   There's no percent, remaining, or estimate.
    *   `displayParts()` for a series gives `"#<label>"`, then `"<n> out
        since"` when n > 0, then `"day <n>"`.
    *   For pages, marks count for the position and for the reading-time
        jumps.
*   **Tests:**
    *   "#15 · 2 out since · day 61"
    *   caught up → "#15 · day 61"
    *   no stopping point → "day 1"
    *   a 320-page book with entries at 100 and then a mark at 142 → position
        142, percent 44

##### C15. `Packages/RememberKit/Sources/RememberKit/Navigation/` (Modify, created in v1-core step 3): `EntryExitGuard.swift`, `Navigator.swift`

*   **`EntryExitGuard`:**
    *   `ExitDecision` gains `.askForIssue(suggested: String?)`. The
        suggestion is the label of the next issue after `currentStop`.
    *   A mark → `.leave`.
    *   A series session entry with text and no saved issue →
        `.askForIssue`.
    *   A series session entry with no text and no saved issue →
        `.deleteThenLeave`.
*   **`Navigator`:**
    *   **`init(library:today:calendar:)`**, where `today: () -> Date`
        defaults to `Date.init` and `calendar` defaults to
        `Calendar.current`. It has no network access.
    *   **`requestExit(for:)`** handles `.askForIssue` the same way as
        `.askForProgress`: it sets `pendingExit`, calls
        `host?.showMainWindow()`, and returns `.blocked`.
    *   **`PendingExit`** gains `decision: ExitDecision`, so the sheet knows
        whether to ask for a page or an issue, and what to suggest.
    *   **`PendingOutcome`** gains `.savedIssue(String)`.
        `resolvePendingExit(.savedIssue(label))` calls `library.setIssue`,
        then carries out the pending reason (navigate, command, or quit), as
        v1-core does for `.saved`. It doesn't set `notice` (decided
        2026-12-04): the result shows on the series overview's "Next" line.
    *   **`notice: NextIssueResult?`** is what the entry view's banner shows.
        It's cleared when the selected entry changes.
    *   **`didSaveIssue(on book:)`** runs `NextIssueCheck` on the saved list
        and `currentStop`, then sets `notice`. It's called only where the
        banner can show:
        *   after the footer's `setIssue`, on the entry being shown
        *   after the add flow's "Write", once the host has selected the new
            entry (the order is: select the entry, then `didSaveIssue`)
    *   Marks from the overview or the add flow don't call it. The overview's
        "Next" line already shows the result. A mark from the bar goes
        through `CommandRunner` (C26).
    *   **`startNextIssue()`** goes through `requestExit(for: .command { … })`,
        like `newEntry`. It creates a session entry on the same book and
        navigates to it. The footer shows the next issue as its suggestion.
    *   **`dismissNotice()`** clears the banner.
*   **Tests:**
    *   the guard rows for a mark, and for a series entry with and without
        text
    *   `.askForIssue` blocks and stores the decision in `pendingExit`
    *   `.savedIssue` saves the label, carries out a `.navigate` reason, and
        leaves `notice` nil
    *   `didSaveIssue` with the next issue out → `.askToStart`, and with it
        in the future → `.comesOut`, using a fixed `today` and a UTC calendar
    *   `startNextIssue` waits for the guard

##### C16. `Packages/RememberKit/Sources/RememberKit/Commands/` (Modify, created in v1-core step 3): `CommandParser.swift`, `BookMatcher.swift`

*   **`CommandParser`:**
    *   `CommandVerb` gains `.mark`. Its prefix `m` is unique.
    *   `ParsedCommand` doesn't change. For `mark`, its `query` holds the
        whole text after the verb.
    *   The v1-core test "empty text gives all four" now expects five.
*   **`BookMatcher`:**
    *   New: `matchMark(_ query: String, in books: [Book]) -> [MarkMatch]`,
        where `MarkMatch` is `{ book: Book, location: String? }`. It only
        looks at current reads. The steps:
        1.  **Series split:** if the query has a `#`, the title is the text
            before the last `#` and the location is the text after it,
            trimmed. The title is matched against series.
        2.  **Book split:** if the query ends in a space and a whole number,
            the title is the text before it and the location is the number.
            The title is matched against books that aren't series.
        3.  **Whole query:** matched against every current read, with no
            location.
    *   **Ranking:** a whole-query match whose normalized title equals the
        query comes first. Then the matches from steps 1 and 2, then the
        rest of step 3, each ranked by v1-core's rules. A book shows once
        (its first place wins). The top 5 are kept.
    *   So `mark x-men 97`, with a book "X-Men" and a series "X-Men 97",
        puts the series first, with no location, and offers "X-Men" at page
        97 second.
    *   Series suggestions read `"<title> (<startYear>) · #<next label>"`,
        or `"… · #<location>"` when one was typed. Book suggestions read
        `"<title> · page <location>"`.
*   **Tests:**
    *   `mark batman #15`
    *   `mark absolute batman #annual 1`
    *   `mark x-men 97` with both books (series first)
    *   `mark dune 142`
    *   `mark dune` (no location)
    *   `mark 1984` (matches the title "1984")
    *   `mark catch-22` (no split)
    *   `m` → mark

##### C17. `Packages/RememberKit/Sources/RememberKit/Adding/AddBookFlow.swift` (Modify, created in v1-core step 3)

*   **Init and results:**
    *   `init(query:previous:lookup: LookupService, library:, refresher:
        IssueListRefresher)`, which keeps v1-core's `query:` and `previous:`.
    *   `results: LookupResults`. There's one `.results` state, which holds
        books, series, and issues.
    *   `metronNote: String?` holds the title-search note, from
        `userMessage(forUPC: false)`. A UPC problem goes in the existing
        `error: String?`, from `userMessage(forUPC: true)`.
*   **States:**
    *   `.duplicate(DuplicateMatch, Pick)`, where `Pick` is one of:
        *   `.book(BookCandidate)` (including the manual book form)
        *   `.series(SeriesCandidate)`
        *   `.issue(IssueCandidate)`
        *   `.manualSeries(name: String, publisher: String?)`
    *   `.askIssue(bookID: UUID, IssueCandidate)`
    *   `.needsMetronLogin`
*   **Picking:**
    *   `pick(series:)`:
        1.  It runs `duplicate(ofSeriesNamed:metronID:)`.
        2.  With no match, it goes to `.saving`. The cover and
            `seriesDetail` aren't fetched yet: a series from a search has no
            cover, and the publisher comes from the detail request in this
            same step, under `providerDeadline`.
        3.  It calls `addSeries(writers: "", issues: nil)`.
        4.  It starts `refresher.refresh(book)` in a separate task, without
            waiting for it.
        5.  It goes to `.askWrite(book)`, v1-core's "Write an entry now?".
    *   `pick(issue:)`:
        1.  It runs the same duplicate check, with the issue's series.
        2.  With no match, the issue's cover and `seriesDetail` are fetched
            at the same time, each under its own deadline. A failure leaves
            it nil.
        3.  It calls `addSeries(writers: issue.writers, issues: nil)`.
        4.  It starts the refresh the same way.
        5.  It goes to `.askIssue`.
    *   `submitManualSeries(name:publisher:)`:
        *   A blank name sets `error` from `.blankTitle` and stays on
            `.manualForm`.
        *   A possible match goes to `.duplicate(.possible, .manualSeries)`.
        *   Otherwise it calls `addManualSeries` and goes to `.askWrite`.
*   **Duplicate actions,** by pick:
    *   `addAnyway()`: `.book` → `.chooseUnit`, as in v1-core.
        `.series`, `.issue`, and `.manualSeries` save as above, skipping
        the check.
    *   `openExisting()` gives `.done(.book(existing.id))` for every pick.
    *   `readAgain()` applies to `.book` only. Series use `resumeExisting()`.
    *   `resumeExisting()` on a stopped or finished series calls
        `library.resume`. From an issue, it goes to `.askIssue` on that
        book. Otherwise it gives `.done(.book(id))`.
    *   `logIssue()` on a series being read goes to `.askIssue` on the
        existing book.
    *   `back()` returns to `.results`, or to `.manualForm` for a manual
        pick, as in v1-core.
*   **Answering "Write about #N now?":** `answerIssue(_: IssueAnswer)`, where
    `IssueAnswer` is `.write`, `.markRead`, or `.notNow`.
    *   `.write` makes a session entry and calls `setIssue(metronID:label:)`
        on it. It gives `.done(.entry(id))`. The host selects the entry,
        then calls `navigator.didSaveIssue`.
    *   `.markRead` calls `addMark` and gives `.done(.book(id))`.
    *   `.notNow` gives `.done(.book(id))`.
    *   The list may not have arrived yet. In that case the issue gets a
        placeholder position, which corrects itself once the list arrives,
        and the next-issue check gives nothing.
*   **Other changes:** `chooseUnit(_:chapterCount:isComic:)` passes
    `format: .collected` when `isComic` is set.
*   **Metron problems:**
    *   A UPC query with `.missingLogin` → `.needsMetronLogin`.
    *   Any other `metronProblem` on a UPC query → `.results`, with
        `error` set.
    *   A title search sets `metronNote` only when `metronProblem` is set.
*   **Tests:**
    *   the UPC fixture → `.askIssue`, then `.markRead` → one mark
    *   the 12-digit fixture → `.results` with both issues
    *   a series pick → `.askWrite`, and the refresh is started
    *   a duplicate series being read → `logIssue` → `.askIssue`
    *   a stopped series → `resumeExisting` keeps the entries
    *   `addAnyway` on a possible series match saves a second series
    *   no login on a UPC → `.needsMetronLogin`
    *   `isComic` → collected
    *   `submitManualSeries("  ")` → `.blankTitle` error,
        `submitManualSeries` → a manual series

#### Step CC: App settings and windows (with v1-core steps 4-5)

##### C18. `Remember/App/AppServices.swift` (Modify, created in v1-core step 4)

*   It builds one `KeychainCredentialStore`, one `URLSessionHTTPClient`, a
    `LookupService(http:credentials:)`, and an `IssueListRefresher`.
*   It exposes the store and the HTTP client, so Settings can build
    `GoogleBooksClient` and `MetronClient` for its Check buttons.
*   It passes the service and the refresher to `AddBookFlow` and the views.

##### C19. `Remember/Settings/SettingsView.swift` (Modify) and `Remember/Settings/AccountsSettingsView.swift` (Create)

*   **`SettingsView`** becomes a `TabView` with two tabs:
    *   **General:** v1-core's existing form, unchanged.
    *   **Accounts.**
*   **Accounts:**
    *   **Fields:** a secure field for the Google Books key, and fields for
        the Metron username and password. They save to the store when they
        lose focus. If saving throws, the field shows "Couldn't save to the
        keychain".
    *   **Google's "Check":**
        *   With no saved key, it shows "No key set" and sends nothing.
        *   Otherwise it calls `GoogleBooksClient.lookup(isbn13:
            "9780593135204")` (Project Hail Mary; any known ISBN works)
            directly, with the saved key. `LookupService` returns no error
            for Google failures, so it can't be used here.
    *   **Metron's "Check"** calls `MetronClient.series(name: "batman")`
        with the saved login.
    *   **Messages.** These are deliberately shorter than the add screen's:
        *   success → "Works"
        *   Google `.badStatus(400)` or `.badStatus(403)` → "Google didn't
            accept the key"
        *   Google `.badStatus(429)` → "Google is busy, try again later"
        *   `.unauthorized` → "Metron didn't accept your login"
        *   `.busy` → "Metron is busy, try again in a minute"
        *   `.missingLogin` → "Fill in both fields"
        *   anything else → "Couldn't reach it"
    *   **Footnote:** "Saved in your Mac's keychain. After an update, macOS
        may ask to let Remember use it again."

##### C20. `Remember/MainWindow/` (Modify): `SidebarView.swift`, `BinderTabsView.swift`

*   Series and collected editions show the comic icon, which is the
    `book.pages` SF Symbol. Replacing it is part of the theme work.
*   Series titles show the start year.
*   Marks show as sidebar rows in the secondary text style, at single-line
    height ("Read #15 · Dec 4", "Read to page 142 · Dec 4"). A context menu
    has "Delete mark".

##### C21. `Remember/MainWindow/SeriesOverviewView.swift` (Create); `BookOverviewView.swift` (Modify)

*   **`BookOverviewView`:**
    *   It shows `SeriesOverviewView` when `book.isSeries`.
    *   For books, mark rows show in the entry list as thin lines, with a
        "Delete mark" context menu.
*   **Series overview:**
    *   cover, title and year, publisher, and stats
    *   the "Next" line, using `IssueList.displayDay` for dates:
        *   "Next: #<label> · out now"
        *   "Next: #<label> · comes out <date>"
        *   "Next: #<label> · no date yet"
        *   no line when there's no next issue
    *   entries and marks grouped under issue headers, furthest first. Each
        mark row has a "Delete mark" context menu.
*   **Actions:**
    *   reading now: New entry, Mark #<next> read, Refresh issues, Finish,
        Stop reading, Edit series, Delete series. "Mark #<next> read" is
        disabled when there's no next issue.
    *   stopped or finished: Resume, Edit series, Delete series
*   **On appear:** it calls `refresher.refreshIfStale`.

##### C22. `Remember/MainWindow/` (Modify): `EntryFooterView.swift`, `StoppedAtSheet.swift`, `EntryDetailView.swift`

*   **Footer:**
    *   Back/forward step through `book.navigableEntries`, so they skip
        marks.
    *   For series, "Issue [ ]" is a text field. Its `.textInputSuggestions`
        list holds up to 5 list labels on each side of `currentStop`.
    *   The next issue after `currentStop` is placeholder text, and Tab or
        Enter accepts it. A manual series with no list has no suggestions.
    *   Accepting calls `library.setIssue`, then `navigator.didSaveIssue`.
*   **Sheet:** reads `navigator.pendingExit.decision`.
    *   For `.askForIssue(suggested:)` it reads "Which issue?", with the field
        filled in with the suggestion.
    *   Save resolves `.savedIssue(label)`.
*   **Entry view:** shows `navigator.notice` as a banner above the editor,
    with dates from `IssueList.displayDay`:
    *   `askToStart`: "#<label> is out. Start it?" with Start and Not now
    *   `comesOut`: "#<label> comes out <date>" with a close button
    *   `noDate`: "#<label> has no date yet" with a close button

    The editor keeps focus while the banner shows.

##### C23. `Remember/MainWindow/` (Modify): `AddBookView.swift`, `EditBookSheet.swift`

*   **Add screen:**
    *   the "Series" section above "Books"
    *   issue rows: cover, "Absolute Batman #14", the year, and the writers
    *   the `metronNote` line above the books, when it's set
    *   the `.askIssue` screen, with the buttons "Write", "Just mark it read",
        and "Not now"
    *   on the duplicate screen, "Resume" for a stopped or finished series.
        The wording comes from `latestReading.endedReasonValue`: "You stopped
        this at #<label>" or "You finished this on <date>".
    *   the `.needsMetronLogin` message, with "Open Settings" and "Add by
        hand"
    *   a "Comic (collected edition)" checkbox on the unit step
    *   a "Book / Series" switch on the manual form
*   **Edit sheet:** for a series, the title and publisher, through
    `updateSeries`.

##### C24. `Remember/MainWindow/MainView.swift` and `Remember/App/RememberApp.swift` (Modify, extends v1-core entry 51's Debug menu)

The Debug menu (Debug builds only) gains three items. They're for step CC's
manual checks, and they go away with the rest of the Debug menu when v1-core
entry 46 removes it in step 6.
*   **"Add by code…":** a small sheet with a text field that opens the add
    screen with that query.
*   **"Load stub issue list (next out)":** for the selected series:
    1.  It copies its current list. With no list, it builds items labeled 1
        to (current position + 2), with made-up IDs.
    2.  It sets the release day of the issue after `currentStop` to
        yesterday, and the one after that to 60 days from today.
    3.  It saves the result with `replaceIssueList`.

    IDs and labels are kept, so existing entries keep their places. With no
    stopping point, "the issue after" is the first one. The item is
    disabled when no series is selected.
*   **"Load stub issue list (next later)":** the same, with the issue after
    `currentStop` dated 30 days from today.

##### C25. Manual checks M1-M7 (step CC's gate)

*   **M1.** Save a Metron login in Settings, quit, and relaunch.
    *   The values are still there, and Metron's "Check" says Works. If it
        says "Metron didn't accept your login" with a login that works on the
        Metron website, the hand-set `Authorization` header isn't being sent.
        In that case `URLSessionHTTPClient` switches to a session delegate
        that answers the auth challenge.
    *   Google's "Check" says "No key set". After saving a key, it says
        Works.
    *   Keychain Access shows 2 items under `com.peds24.remember`, or 3 with
        the Google key.
*   **M2.** Debug → "Add by code…" with Absolute Batman #1's real UPC plus
    add-on (76194138584600111; the one in C9's fixture is made up) → Metron's
    hit shows as a result. Picking it creates the series tab, and "Write about
    #1 now?" appears. "Just mark it read" shows "Read #1" in the overview.
*   **M3.** On that series, "Load stub issue list (next out)", then New entry,
    then accept the suggested issue (#<N>) in the footer → the banner says
    "#<N+1> is out. Start it?". Start opens a new entry with #<N+1>
    suggested, the issue that's out.
*   **M4.** "Load stub issue list (next later)", then New entry and accept
    the suggested issue (#<N>) → the banner says "#<N+1> comes out <date>",
    and the editor keeps focus.
*   **M5.** On a series at #14 (from M3's entries), click "Mark #15 read" on
    the overview. Then New entry, type 14 in the issue field, accept it, and
    write a note → the stats still say #15. Delete the #15 mark → the stats
    say #14.
*   **M6.** Debug → "Add by code…" with a trade's ISBN, with "Comic
    (collected edition)" checked → its own tab with page stats and the comic
    icon.
*   **M7.** Stop reading a series, then add it again → "You stopped this at
    #N", and Resume keeps the entries and the place.

#### Step CD: Command bar and docs (with v1-core steps 6-7)

##### C26. `Remember/CommandBar/CommandRunner.swift` and `CommandBarView.swift` (Modify, created in v1-core step 6)

*   **`CommandOutcome`** (declared in `CommandRunner.swift`): `.close`,
    `.message(String)`, or `.hint(String)`.
*   **`run`** becomes `run(_ c: ParsedCommand, book: Book?, location: String?)
    -> CommandOutcome`. Every verb except `mark` behaves as in v1-core and
    returns `.close`: hide the panel, show the window, then `requestExit`.
*   **`mark`:**
    1.  If the match is a book with no location, or a series with no
        location and no next issue, it returns `.hint`: "type the page: mark
        dune 142" or "type the issue: mark <title> #15". Nothing is saved.
    2.  Otherwise it calls `navigator.requestExit(for: .command { … })`
        without hiding the panel or showing the window first. The closure
        calls `library.addMark`, and for a series runs `NextIssueCheck`. It
        writes the result line, or the `LibraryError`'s `errorDescription`,
        into a local variable.
    3.  If `requestExit` ran the closure right away (`.proceeded`), `run`
        returns `.message` with that line.
    4.  If it returned `.blocked`, the main window and its sheet are already
        showing, and the panel hides as it loses focus. `run` returns
        `.close`. The mark is saved after the sheet. Its result shows on the
        series overview's "Next" line, and an error goes to
        `navigator.lastError`, as in v1-core.
*   **`CommandBarView`:**
    *   On `.message`, it shows the text in place of the suggestions. It owns
        a 3-second timer, and closes when the timer ends or on any key.
    *   On `.hint`, it shows the text below the field and stays open, and
        Enter does nothing.
    *   With no match, `mark` shows "No current read matches '…'", like
        `write`.
*   **`remember`** opens the newest of `book.navigableEntries`, or the
    overview when it's empty.
*   **`write <series>`:** the new entry shows the next issue as its
    suggestion.

##### C27. `README.md` (Modify)

*   A Comics section, written in first person to match decisions.md:
    *   single issues by barcode through Metron, which needs a free account
    *   collected editions by ISBN
    *   series tabs and marks
*   Setup: Settings → Accounts for the Metron login and an optional Google
    Books key, both kept in the Keychain.

##### C28. `CONTRIBUTING.md` (Modify)

*   How to record the Metron fixtures with your own login through the
    environment variables.
*   That `FixtureSecretsTests` must pass before committing fixtures.

##### C29. `docs/design/v1-core.md` (Modify)

*   **Non-Goals:** strike "Comics" and point here.
*   **Data model:** point to this doc's comics fields.
*   **Future Improvements:** strike the "Comics" item.
*   **Build order:** insert CA-CD as this doc's table shows.
*   **NFRs and Risks:** apply "Changes to v1-core's NFRs and risks" above.
*   **Package rule (entry 1):** RememberKit may also import Security and
    Synchronization.
*   **Lookup names:** change every occurrence of `BookLookupService`,
    `BookLookupServiceTests`, and `LookupResult` to `LookupService`,
    `LookupServiceTests`, and `LookupResults`. That includes entry 16's
    heading and init, and entry 17's test file name. Every `.nothing` and
    `.found` in entries 16, 17, 20, and 21 becomes `isEmpty` or
    `results.books`.
*   **Entry 21:** the ValuesTests case says `"volume"` is unknown, not
    `"issue"`.
*   **Entries C15-C26 replace:**
    *   v1-core's text for back/forward (entry 37)
    *   v1-core's text for `remember` (entry 45)
    *   `CommandRunner.run`'s signature (entry 45)
    *   `PendingExit` (entry 19)

    Each of those v1-core entries gets a line pointing to the C entry.

##### C30. `DEVLOG.md` and `docs/design/decisions.md` (Modify)

*   DEVLOG gets an entry for each step's session.
*   Any call made during the build goes into decisions.md under its date.

##### C31. Manual checks M8-M10 (step CD's gate)

*   **M8.** From another app, `mark absolute batman` → the bar shows
    "Marked #<N> · #<N+1> is out" (or "comes out <date>", "has no date
    yet", or just "Marked #<N>"), and the tab updates.
*   **M9.** `mark absolute batman #annual 1` on a series with Annual 1 in its
    list → a mark at Annual 1's place.
*   **M10.**
    *   `mark dune 142` → "Read to page 142" on Dune, and the stats show page
        142.
    *   `mark dune` → the hint "type the page: mark dune 142", and nothing is
        saved.
    *   With an unfinished Dune entry open, `mark dune 150` → the "Where did
        you stop?" sheet shows first, then the mark is saved.
