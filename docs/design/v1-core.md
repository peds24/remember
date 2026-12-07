# Remember v1 Core

*   **Author:** pedrosh
*   **Status:** Revised after two Stage 9 rounds. The round 2 findings in
    [implementation_readiness_report.md](./reviews/v1-core/implementation_readiness_report.md)
    are applied (see [goldfish_review_report.md](./reviews/v1-core/goldfish_review_report.md)).
*   **Date:** 2026-12-01

--------------------------------------------------------------------------------

## Overview

Remember is a macOS app for keeping short notes on the books I'm reading right
now, so I can pick a book back up and remember what happened. After a reading
session I write an entry and record where I stopped (a page or a chapter). The
app keeps the entries per book, shows the latest one when I come back, and
works out progress stats from the stopping points and the book's page count.

This doc covers the **v1 core**:
*   the data model
*   the command bar and its four commands
*   book lookup
*   navigation (binder tabs and sidebar)
*   stats
*   local storage
*   the two themes

It does **not** cover how the writing editor renders markdown. That gets its
own design after the editor spike, a throwaway test of the hidden-markdown
approach. This doc only defines what the core hands the editor and what it
gets back.

Source context: [brainstorm.md](./brainstorm.md) and
[decisions.md](./decisions.md).

## The Problem

I read in sessions spread over days or weeks, often with several books going at
once. When I come back to one, I've lost track of who's who and what just
happened. Rereading earlier chapters wastes the session.

General note apps (Bear, Obsidian) can hold the notes, but they don't know about
books:
*   nothing ties a note to a book or to where I was in it
*   I'd have to make every folder by hand
*   I'd have to work out my progress myself

Reading trackers (Goodreads, StoryGraph) know about books, but they're built
around shelves, backlogs, and public reviews, not private session notes.

What I want sits between the two: a writing app that knows which book each note
belongs to and where I was when I wrote it, and that opens straight to "what do
I want to do with which book."

## Goals

1.  **Add a book by title or ISBN.** `add <query>` searches Open Library first
    and falls back to Google Books. Picking a result saves title, author(s),
    page count, cover, and ISBN. I pick whether I track the book by pages
    (the default) or chapters. The day I add it counts as the start date. If
    the lookup gets something wrong, I can edit the book later.
2.  **Write an entry tied to a book.** `write <book>` makes a new entry for
    that book and opens it in the editor. When I'm done I record where I
    stopped, in the book's unit (page or chapter).
3.  **Get caught up fast.** `remember <book>` opens the book's most recent
    entry. I can step back and forward through older entries in order, and
    start a new one from there.
4.  **Finish, stop, or reread a book.**
    *   `finish <book>` marks the current reading finished with today's date
        and opens a review entry with an optional 1 to 5 rating. A finish can
        be undone.
    *   "Stop reading" ends a reading without a review.
    *   Finished and stopped books move to a "Finished" section with all their
        entries.
    *   "Read again" starts a new reading of the same book, with its own stats
        and rating.
5.  **Show book stats instead of word counts.** For each book:
    *   percent done
    *   pages (or chapters) left
    *   days since I started
    *   for page-tracked books, an estimated reading time labeled as an
        estimate

    Everything is calculated from data already stored, with no timer.
6.  **Navigate by book.** Binder-style tabs for current reads, and a sidebar
    that goes book → entries. Clicking a book's tab opens that book's
    overview: all its entries, its stats, and "New entry". `remember` skips
    the overview and goes straight to the newest entry.
7.  **Command bar from anywhere.** A global hotkey opens the command bar as a
    floating panel over whatever app is in front. Remember keeps running in
    the background, so the hotkey works whenever the app is running.
8.  **Keep everything local, and keep sync possible.** Data lives in a local
    SwiftData store on this Mac, with no iCloud and no paid Apple Developer
    account. The model still follows CloudKit's rules, so turning on iCloud
    sync later doesn't need the data reshaped. The steps are under
    [Storage](#storage).
9.  **Leave room for comics.** Progress is stored as two plain fields, a unit
    and a number, not as a bare page count. Issue-based progress can be added
    later as a lightweight schema version (a new unit value plus one optional
    field). Existing records don't change.
10. **Keep logic out of views.** Models, lookup, and stats live in a package
    with no SwiftUI or AppKit imports, so the iOS app can reuse them.
11. **One light and one dark theme.** They follow macOS appearance and are
    based on Bear's High Contrast and Dark Notes.

## Non-Goals

*   **The editor's rendering.** These belong to the separate editor design:
    *   hiding markdown symbols while typing
    *   how the faded prompts behave
    *   Tab to keep a prompt and write under it

    v1 core uses a plain text editor (see [Editor boundary](#editor-boundary)).
    Entries are stored as markdown text either way.
*   ~~**Comics.** No issues, series, or collected editions in v1. The model only
    has to leave room for them (Goal 9).~~ Comics are in v1 now. See
    [comics.md](./comics.md).
*   **Backlog or want-to-read lists.** A book exists in the app only from the
    day I start it.
*   **Reading timer.** Reading time is estimated, never measured.
*   **iOS app.** Later. v1 only has to keep shared code free of macOS UI.
*   **Export.** Planned, not in v1.
*   **Anything social.** No sharing, accounts, or public reviews.
*   **Sync between devices.** No iCloud in v1. It needs the $99/yr Apple
    Developer account, and so does the iOS app.
*   **Distribution.** The Homebrew cask in `peds24/tap` is release work and
    gets its own plan. That plan also decides whether the cask clears macOS's
    quarantine flag. Clearing it means no System Settings approval on first
    open, but it skips a Gatekeeper check for whoever installs it.

## Open Questions

These have a working default in this design, so they don't block building.
Each can be changed later without changing the structure.

*   **Chapter counts.** If a book is tracked by chapters, `add` asks for a
    chapter count, which can be skipped and filled in later with Edit book.
    Without one, the book shows only the current chapter, with no percent or
    chapters left.
*   **Reading pace.** 1.5 min per page, changeable in Settings.
*   **Theme colors.** For v1, values are picked by eye from the screenshots in
    [attachments/](./attachments/). Exact matching happens during the theme
    pass.
*   **Prompt text.** v1 core uses placeholder prompts. The real wording is part
    of the editor design.

## Critical User Journeys (CUJs)

### CUJ 1: Add a new book

*   **Given**: The command bar is open, with no books yet.
*   **When**: I type `add project hail mary`.
*   **Then**:
    *   Remember comes to the front with the add screen, showing the search
        results.
    *   I pick the right one and keep "pages".
    *   The book is saved with title, author, page count, cover, and today as
        the start date.
    *   It shows up as a binder tab, and the app asks if I want to write an
        entry now.

### CUJ 2: Write after a reading session

*   **Given**: The book is in my current reads.
*   **When**: I type `write hail`, pick the book, write my notes, and record
    that I stopped at page 142.
*   **Then**: The entry is saved with the date and page 142. The book's stats
    update: percent done, pages left, and estimated reading time.

### CUJ 3: Pick a book back up

*   **Given**: The book has several entries, and I haven't opened it in a week.
*   **When**: I type `remember hail`.
*   **Then**: The newest entry opens. I can go back through older entries one
    at a time, and a "New entry" button starts the same flow as `write`.

### CUJ 4: Finish a book

*   **Given**: I'm on the last pages of a book in my current reads.
*   **When**: I type `finish hail`.
*   **Then**:
    *   The reading is marked finished with today's date, and the book leaves
        the current-reads tabs right away.
    *   A review entry opens with an optional 1 to 5 rating.
    *   The book keeps all its entries under "Finished".
    *   If I finished the wrong book, "Undo finish" on its overview puts it
        back.

### CUJ 5: Come back after quitting

*   **Given**: I wrote entries yesterday and then quit Remember (or restarted
    the Mac).
*   **When**: I open Remember and type `remember hail`.
*   **Then**: All books, entries, progress, and covers are there, read from the
    local store, with no network and no account needed. Lookup and cover
    downloads are the only things that need the internet.

### CUJ 6: Jot a note from another app

*   **Given**: Remember is running in the background and I'm in Safari, right
    after reading.
*   **When**: I press the hotkey (⌃⌥R by default) and type `write hail`.
*   **Then**: The command bar appears over Safari without switching apps. On
    Enter, Remember comes to the front with a new entry open for that book.

### CUJ 7: Read a book again

*   **Given**: A book is under "Finished", with a review from my first read.
*   **When**: I open its overview and click "Read again".
*   **Then**:
    *   A new reading starts today, and the book is back in the tabs.
    *   Stats start from zero, and a new entry opens.
    *   The first read's entries and rating stay under a "1st read" header in
        the overview.

## Technical Plan (Architecture)

### Shape of the app

Two pieces:

*   **`RememberKit`**, a local Swift package. It holds:
    *   the SwiftData models
    *   `Library` (all data changes)
    *   book lookup
    *   stats
    *   command parsing
    *   `Navigator`: what's selected, and the entry exit guard (see
        [Required progress](#required-progress))
    *   `AddBookFlow`: the steps of adding a book

    It imports Foundation and SwiftData only, with no SwiftUI or AppKit, so the
    iOS app can reuse all of it (Goal 10).
*   **`Remember`**, the macOS app target (macOS 15+). It holds:
    *   the SwiftUI views
    *   the AppKit command panel
    *   the global hotkey
    *   `CommandRunner`, which runs commands
    *   `AppServices`, which creates and owns the shared objects
    *   app lifecycle

```text
           global hotkey
                │
                ▼
┌───────────────────────────────┐            ┌────────────────────────────┐
│ CommandPanel (NSPanel)        │            │ Main window                │
│  └ CommandBarView             │            │  NavigationSplitView       │
│     text field + suggestions  │            │   ├ Sidebar (@Query)       │
│        │                      │            │   └ Detail                 │
│        ▼                      │            │      ├ Binder tabs (@Query)│
│  CommandParser ─► CommandRunner ─────┐     │      ├ Book overview       │
└───────────────────────────────┘      │     │      ├ Entry view + editor │
                                       │     │      ├ Add screen ─────────┼──► AddBookFlow
                                       ▼     │      └ Stats bar           │       │
                                   Navigator ◄──── selection ─────────────┤       ▼
                          (selection + exit guard)                        │  LookupService
                                       │     └──────────────┬─────────────┘  ├ OpenLibraryClient
                                       │                    │ reads           └ GoogleBooksClient
                                       ▼ writes             ▼
              ┌──────────────────────────────────────────────────────┐
              │ Library ──► SwiftData ModelContainer (mainContext)   │
              │             Book, Reading, Entry; local store only   │
              └──────────────────────────────────────────────────────┘
                       ▲
                       │ read-only
                  BookStats (pure calculation, no storage)
```

### Data model

v1 doesn't sync, but every model follows SwiftData's rules for CloudKit anyway,
so turning on sync later doesn't need the data reshaped:

1.  No `@Attribute(.unique)`. CloudKit can't enforce uniqueness.
2.  Every property is optional or has a default value.
3.  Every relationship is optional and has an inverse.

The models are defined inside a versioned schema (`RememberSchemaV1`, a
SwiftData `VersionedSchema`) from day one. Later changes go in as a new
lightweight schema version. The comics fields went straight into
`RememberSchemaV1`, since no store existed yet. See
[comics.md](./comics.md) entry C1 for them.

**`Book`**

| Field | Type | Notes |
| --- | --- | --- |
| `id` | `UUID` | Default `UUID()`. Used for routing, not uniqueness. |
| `title` | `String` | Default `""`. |
| `author` | `String` | Default `""`. Multiple authors joined with ", ". One string instead of an array keeps the CloudKit field plain. |
| `isbn` | `String?` | ISBN-13 (see [Field mapping](#book-lookup)). |
| `pageCount` | `Int?` | From the API, editable. Nil if unknown. |
| `chapterCount` | `Int?` | Asked for during `add` if the book is tracked by chapters. Skippable, editable. |
| `progressUnit` | `String` | `"page"` (default) or `"chapter"`. Set at `add`. Can be changed with Edit book only while no entry has a stopping point. Later: `"issue"`. |
| `coverImage` | `Data?` | `@Attribute(.externalStorage)`, so the image sits outside the main database file (and becomes a file attachment if CloudKit is turned on). |
| `source` | `String` | Default `"manual"`. Otherwise `"openlibrary"` or `"googlebooks"`. |
| `sourceID` | `String?` | The API's own ID for the book (see Field mapping), used to spot duplicates. |
| `addedAt` | `Date` | Default `.now`. When the book was first added. |
| `readings` | `[Reading]?` | Cascade delete. Inverse of `Reading.book`. |

**`Reading`** (one time through the book: the first read, then each reread)

| Field | Type | Notes |
| --- | --- | --- |
| `id` | `UUID` | Default `UUID()`. |
| `book` | `Book?` | Optional, as CloudKit requires. |
| `startedAt` | `Date` | Default `.now`. Set by `add` or "Read again". Stats count days from this. |
| `endedAt` | `Date?` | Set by `finish` or "Stop reading". Nil means this reading is in progress. |
| `endedReason` | `String?` | `"finished"` or `"stopped"`. Nil while in progress. |
| `rating` | `Int?` | 1 to 5, optional, set on the `finish` review. Each read gets its own rating. |
| `entries` | `[Entry]?` | Cascade delete. Inverse of `Entry.reading`. |

**`Entry`**

| Field | Type | Notes |
| --- | --- | --- |
| `id` | `UUID` | Default `UUID()`. |
| `reading` | `Reading?` | Optional, as CloudKit requires. The book is `reading.book`. |
| `createdAt` | `Date` | Default `.now`. Entries sort by this. |
| `body` | `String` | Default `""`. Markdown text. The editor reads and writes this. |
| `kind` | `String` | `"session"` (default) or `"review"`. |
| `progressUnit` | `String?` | Copied from the book's unit when progress is saved. Kept per entry to stay literal to the "two plain fields" decision ([decisions](./decisions.md#where-i-stopped-is-two-plain-fields)). |
| `progressValue` | `Int?` | Where I stopped. Required before leaving a `session` entry (see "Required progress"). Always nil on `review` entries. |

Units are stored as strings, not as a Swift enum. That way an older app
version that gets an unknown unit from sync reads it as an unknown string and
skips it, instead of failing to decode. In code, a `ProgressUnit` enum wraps
the string, with an `unknown` fallback.

**Current, finished, stopped, and rereads.**
*   A book is a **current read** if its newest `Reading` has
    `endedAt == nil`.
*   It's **finished** if every reading has a `endedAt`. In the sidebar and
    overview, a reading with `endedReason == "stopped"` is labeled "Stopped".
*   **Read again** creates a new `Reading` with `startedAt = now`, and the
    book moves back into current reads with stats starting from zero. It's a
    button on a finished book, and `add` offers it when the lookup matches a
    finished book.
*   **Undo finish** works only on the book's newest reading. It clears
    `endedAt` and `endedReason`. A review entry, if there is one, is kept.
*   Only one reading per book can be open at a time.
*   A book always has at least one reading: `add` creates the book and its
    first reading together.
*   **Deleting** a book removes its readings and entries (cascade). Deleting
    an entry removes only that entry. Both ask to confirm first.

### Command bar

**Panel.** `CommandPanelController` owns an `NSPanel` set up like this:
*   Non-activating, so it doesn't pull focus away from the app I'm in until I
    act on a command.
*   Floating, and it appears on whichever Space I'm on.
*   Holds `CommandBarView` (SwiftUI) inside an `NSHostingView`.
*   Hides when I press Esc, when it loses focus, or after a command runs.
*   Holds only the text field and a short list of suggestions. Anything
    with more than one step, like adding a book, happens in the main window
    ([decisions](./decisions.md#adding-a-book-happens-in-the-main-window)),
    so the panel hiding never loses work.

**Hotkey.** Uses the `KeyboardShortcuts` package (MIT license, works with
GPL). The shortcut is named `toggleCommandBar`, with a default of ⌃⌥R.
Settings has a recorder for it, and the package saves the choice and
registers it again at launch. It doesn't need Accessibility permission.

**At launch.** Opening Remember from the Dock or Finder shows the command
bar, not the main window. A launch at login starts hidden: only the hotkey and
the menu bar icon are ready. The window opens when a command needs it, or
from "Open Remember" in the menu bar icon. Clicking the Dock icon while no
window is open shows the bar again.

**Staying alive.** `applicationShouldTerminateAfterLastWindowClosed` returns
`false`, so closing the main window leaves the app (and the hotkey) running.
It's a normal app, with a Dock icon while running. A `MenuBarExtra` icon
offers "Open Remember", "Settings…", and "Quit". Launch at login is a Settings
toggle, off by default, using `SMAppService.mainApp`.

**Parsing (in RememberKit).** `CommandParser` turns the text into a command:

*   The first word is the command: `add`, `write`, `remember`, or `finish`.
    Matching is case-insensitive, and any unique prefix works (`w` → `write`,
    `r` → `remember`).
*   The rest is the query.
*   For `write` and `finish`, the query is matched against current reads.
    For `remember`, it's matched against all books.
*   A book matches if its title contains the query, ignoring case and
    accents. Results are ranked with title-prefix matches first, then by the
    most recent entry.
*   The top 5 show up under the bar as I type, and Enter picks the
    highlighted one.
    *   With an empty query, `write` and `remember` still suggest the
        most recent books.
    *   With an empty query, `finish` shows suggestions but Enter does
        nothing until I type something. A stray `f` + Enter can't finish a
        book.
*   While the first word could still be more than one command, the
    suggestions are commands. Enter fills in the highlighted one.
*   For `add`, if the query is 10 or 13 digits (an `X` allowed at the end of
    10-digit ones) after stripping hyphens and spaces, it's an ISBN lookup.
    Anything else is a title search.

**Running commands.** `CommandRunner` takes the parsed command and either
changes data or routes the main window:

| Command | What happens |
| --- | --- |
| `add <q>` | Hands off to the main window: activates the app and opens the add screen with the query, where the lookup runs (see [Adding a book](#adding-a-book)). |
| `write <book>` | Creates an `Entry` (kind `session`) on the book's open reading, activates the app, and opens the main window on that entry. |
| `remember <book>` | Matches current *and* finished books. Activates the app and opens the main window on the book's newest entry. If the book has no entries yet, it opens the book's overview. |
| `finish <book>` | Sets the open reading's `endedAt = now` and `endedReason = "finished"`, creates an `Entry` (kind `review`) on it, and opens it. If the reading already has a review entry (after an Undo finish), that one is reopened instead of making a second. The rating control is on the review entry and writes `Reading.rating`. |

Every command that leaves the current entry checks the exit guard before
changing any data (see [Required progress](#required-progress)).

Navigation goes through `Navigator` (in RememberKit), which holds one
selection: nothing, a book (its overview), an entry, or the add screen. The
main window reads from it, and commands, tab clicks, and sidebar clicks all
change it, so they share one selection state.

**Empty or missing.** If nothing matches, `write` and `finish` show "No
current read matches '…'", and `remember` shows "No book matches '…'". Each
offers `add` with the same text.

### Book lookup

`LookupService` (in RememberKit) does a search and returns up to 10
`BookCandidate` values. Each has: title, author, ISBN, page count, cover URL,
year, source, and sourceID.

*   **Open Library first.**
    *   Title search: `https://openlibrary.org/search.json?q=<q>&limit=10`,
        with `fields=key,title,author_name,first_publish_year,number_of_pages_median,isbn,cover_i`
        so the response shape doesn't depend on Open Library's defaults.
    *   ISBN: the edition (`/isbn/<isbn-13>.json`). Then the author records
        for the author names, taken from the edition's `authors`, or from
        its work's `authors` if the edition has none. That's up to 3 authors,
        fetched in parallel.
    *   Covers: `https://covers.openlibrary.org/b/id/<cover_i>-M.jpg`.
*   **Google Books fallback.** Used only if Open Library errors out, runs out
    of time, or returns no results. Endpoint:
    `https://www.googleapis.com/books/v1/volumes?q=<q>` (ISBN searches use
    `isbn:<isbn>`). No API key, so it's limited by Google's shared quota.
*   **ISBNs.** Every ISBN is turned into ISBN-13 before it's used or
    stored:
    *   Hyphens and spaces are stripped, and `x` is made uppercase.
    *   An ISBN-10 has to pass its check digit. It's then converted by
        putting `978` in front of the first 9 digits and working out a new
        ISBN-13 check digit.
    *   An ISBN-13 has to start with `978` or `979` and pass its check digit.

    The ISBN-13 is what gets sent to both APIs.
*   **Field mapping.**

    | Path | `sourceID` | `isbn` | Page count | Author | Title | Year | Cover |
    | --- | --- | --- | --- | --- | --- | --- | --- |
    | Open Library title search | `key` (work) | first 13-digit entry in `isbn` | `number_of_pages_median` | `author_name`, joined | `title` | `first_publish_year` | `cover_i` → covers URL |
    | Open Library ISBN | edition's `works[0].key` | the typed ISBN, as ISBN-13 | `number_of_pages` | author records' `name`, joined | `title` | first 4-digit year in `publish_date` | `covers[0]` → covers URL |
    | Google Books | `id` | `ISBN_13` identifier, else `ISBN_10` converted, else none | `pageCount` | `authors`, joined | `title` | first 4 characters of `publishedDate`, if they're digits | `imageLinks.thumbnail`, as https |

    `sourceID` on the ISBN path comes from the edition itself. If an author
    request fails, the result keeps everything else and the author is left
    blank, to be fixed with Edit book.
*   **Timeouts.**
    *   Each HTTP request gives up after 5 s with no data (an idle timeout).
    *   Each provider's whole lookup has an 8 s deadline, including the ISBN
        requests.
    *   Cover download has its own 5 s deadline, after I pick a result.
*   **Requests.**
    *   They send a generic `User-Agent` ("Remember (macOS)") with no personal
        details.
    *   Google cover URLs are rewritten from `http` to `https`.
*   **Cover download** happens once, when I pick a result. The bytes are
    stored in `coverImage`, so covers show offline.
*   **Duplicates.** Checked when I pick a result or save the manual form,
    against all books.
    *   **Hard match:** the same ISBN-13, or the same `source` and `sourceID`.
        *   If it's a current read: "Already reading this", with "Open it"
            (goes to its overview) and "Back to results". Nothing is saved.
        *   If it's a finished book: "You finished this on <date>. Read
            again?" Yes starts a new reading and opens a new entry, like
            CUJ 7. No goes back to the results.
    *   **Possible match:** the same title and author after normalizing. That
        means lowercasing, removing accents, turning every character that
        isn't a letter or number into a space, and squeezing runs of spaces
        into one. Shows "Possible duplicate: <title>
        by <author>", with "Add anyway", "Open existing", and "Back". This
        also catches books added by hand.

    It's a plain check, not a unique constraint, so it still works if sync is
    added later.
*   **Add by hand.** Always offered under the results on the add screen,
    and it's the only option when the lookup finds nothing. The form has:
    *   title (required, can't be blank)
    *   author
    *   page count (a whole number of 1 or more, or empty)

    Pages vs. chapters and the chapter count are asked in the same unit step
    a search result goes through.

    It saves with `source = "manual"`, no ISBN, no sourceID, and no cover. A
    manual book with no page count shows no percent or pages left, same as
    the no-total case under Stats.

### Adding a book

`add <query>` opens the add screen in the main window. Its steps are run by
`AddBookFlow` (RememberKit), so each step can be tested:

1.  **Searching.** The lookup runs with a spinner. Esc or "Cancel" at any
    step goes back to whatever was showing before `add` ran.
2.  **Results.** Up to 10 rows (cover, title, author, year, pages), then
    "Add by hand". If nothing was found, only "Add by hand" shows.
3.  **Duplicate check** on the picked result, or on the manual form's title
    and author. The outcomes are listed under Duplicates. "Back" returns to
    the results or the manual form, whichever I came from.
4.  **Unit.** Pages (selected) or chapters. If chapters: an optional chapter
    count.
5.  **Saving.** The cover downloads (up to 5 s) while a spinner shows. A
    failed download saves the book without a cover. Then the `Book` and its
    first `Reading` are saved.
6.  **"Write an entry now?"** Yes opens a new entry. "Not now" opens the
    book's overview.

### Stats

`BookStats` is a pure function in RememberKit. It takes the book, one of its
readings, the pace, and today's date, and reads that reading's entries.

*   It's worked out for **one reading**:
    *   the open reading for current reads
    *   the newest reading for finished books
    *   the reading an entry belongs to when that entry is showing

    So a reread starts from zero, and an old entry shows its own read's
    stats.
*   It's never stored. It's recalculated whenever the reading or its entries
    change, which is fine for tens of books and hundreds of entries (see
    Performance).

The stats:
*   **Current position**: the `progressValue` of the newest entry (by
    `createdAt`) that has one in the book's unit.
*   **Percent done**: position ÷ total, where total is `pageCount` or
    `chapterCount`. Clamped to 0 to 100, rounded down. Hidden if there's no
    total.
*   **Left**: total − position. Hidden if there's no total.
*   **Days since started**: shown as "day N", where the start date is day 1.
    It counts to today, or to `endedAt` if the reading has ended.
*   **Estimated reading time** (page-tracked books only):
    *   Go through the entries in order, starting from page 0.
    *   Add up each forward jump in pages, and skip backward jumps (typos or
        rereading).
    *   Multiply the total by the pace in minutes per page.
    *   Shown as "≈ 4 h 10 m read (estimate)".
*   **Pace** is stored in `UserDefaults`. Default 1.5 min per page.
    Estimated minutes are pages × pace, rounded to the nearest minute.

**How it's shown.** The parts are joined with " · ", and any part that
doesn't apply is left out:
*   position: "page 142" or "chapter 7". Left out until an entry has a
    stopping point.
*   percent: "42%". Needs a total and a position.
*   left: "186 pages left" or "12 chapters left". Needs a total and a
    position.
*   day: "day 12". Always shown.
*   estimate: "≈ 35 m read (estimate)" or "≈ 4 h 10 m read (estimate)" ("≈
    4 h read (estimate)" on the hour). Left out when it's 0 minutes or the
    book is tracked by chapters.

For example: "page 142 · 42% · 186 pages left · day 12 · ≈ 3 h 33 m read
(estimate)". A chapter book with no count shows "chapter 7 · day 12".

### Main window

*   **Refreshing.** The sidebar, tabs, overview, and entry view read their
    data with SwiftData's `@Query`, so they redraw by themselves when
    anything changes, including books added or finished from the command bar
    ([decisions](./decisions.md#screens-watch-the-database)). `Library`
    makes every change except typing in an entry: the editor writes
    `entry.body` directly, and `Library.save()` runs when I leave the entry
    and when the app quits.
*   **`NavigationSplitView`.**
    *   Sidebar:
        *   Current reads, each expandable to its entries (newest first).
        *   Below that, a collapsed "Finished" section, ordered by most recent
            finish. Each book expands to its entries, and stopped books are
            labeled "Stopped".
        *   Clicking a book name opens its overview, and clicking an entry
            opens the entry.
    *   Detail: the book overview or the entry view.
*   **Book overview.** Shown when a book is selected with no entry (a tab
    click, or a book name in the sidebar):
    *   Cover, title, author, and the stats for the current or newest
        reading.
    *   Every entry across all readings, newest first. Each row shows the
        date, kind, "Stopped at" value, and the first line of the body.
        Readings are grouped under "1st read", "2nd read" headers when
        there's more than one.
    *   Actions for current reads: "New entry", "Finish", "Stop reading",
        "Edit book", "Delete book". "Finish" does the same as `finish`.
    *   Actions for finished books: "Read again", "Undo finish" (newest
        reading only), "Edit book", "Delete book".
    *   Each ended reading's dates, rating, and whether it was finished or
        stopped.
*   **Add screen.** Shown in the detail area while adding a book. Follows
    [Adding a book](#adding-a-book).
*   **Edit book.** A sheet with:
    *   title, author, page count, and chapter count
    *   pages or chapters, which can only be changed while no entry has a
        stopping point
*   **Binder tabs.** A row of tabs along the top of the detail area, one per
    current read, ordered by most recent entry (a book with no entries
    counts its `addedAt`). It's a custom SwiftUI view,
    not macOS window tabs, because each tab is a book and not a window.
*   **Entry view**, top to bottom:
    *   Date and kind.
    *   The editor.
    *   A footer with:
        *   "Stopped at page [ ]" (or chapter)
        *   back/forward buttons that step through this book's entries across
            all its readings, in date order
        *   "New entry" (current reads only)
        *   "Delete entry"

        On a reread, each entry's date line also says which read it's from
        ("2nd read").
*   **Stats bar.** A strip at the bottom of the entry view and the book
    overview. (In Ulysses this spot shows word count.) It shows the
    `BookStats` for the reading being shown.

### Required progress

Session entries need a stopping point. Entries save automatically as I type
(SwiftData autosave), so "required" is enforced when I try to **leave** an
entry, not when it's saved. Leaving means any of these:
*   picking another entry, tab, or sidebar item
*   back/forward
*   "New entry"
*   running `add`, `write`, `remember`, or `finish` from the command bar
*   `add` → "Write an entry now?" → Yes
*   quitting the app

Closing the main window doesn't count as leaving. The app keeps running, the
entry stays selected, and the next real way of leaving runs the guard.

`EntryExitGuard` (in RememberKit, no UI) decides what happens. `Navigator`
calls it and carries out the result:

| Entry state | Result |
| --- | --- |
| `review` kind, or an unknown kind | Leave. |
| `session`, `progressValue` set | Leave. |
| `session`, no progress, body empty or only whitespace | Delete the entry without asking, then leave. |
| `session`, no progress, body has text | Block. Show "Where did you stop?" as a sheet with a number field and "Save" / "Delete entry" / "Cancel". |

**Commands wait for the guard.** Every command that leaves an entry asks
`EntryExitGuard` first, and only changes data once leaving is allowed. If the
guard blocks, Remember comes to the front with the main window and the sheet.
*   After Save or Delete, the command that was waiting runs.
*   Cancel (or Esc) keeps me on the entry, unchanged, and drops the waiting
    command ([decisions](./decisions.md#the-where-did-you-stop-sheet-has-a-cancel)).
*   While the sheet is up, any other attempt to leave (another command, a
    second ⌘Q) is ignored. The first request keeps its place.

**Rules for the number.**
*   Whole number, 0 or more.
*   It may be lower than the last entry (going back to reread a part is
    allowed).
*   If the book has a total and the number is higher, both the sheet and
    the entry footer say "This book has 320 pages" (or chapters) and offer
    "Change to N pages" (or chapters). That updates the book's total and
    saves the stopping point.

**Quitting.**
*   The current entry is saved first, every time.
*   When I quit (⌘Q or the menu bar's Quit), `applicationShouldTerminate`
    returns `.terminateLater` while the sheet is up. After Save or Delete the
    app quits. Cancel cancels the quit and the app stays open.
*   During logout, restart, or shutdown, the app doesn't block. The entry is
    left without progress and handled like a crash.

**Crashes.** An entry can still end up without progress, for example after a
crash, a force quit, or a logout. Opening it shows the field highlighted, and
the guard runs again when I leave. Stats skip entries without progress.

### Editor boundary

The core treats the editor as one swappable view:

```text
EntryEditor(text: Binding<String>, prompt: String?)
```

In v1 core this is a plain SwiftUI `TextEditor` in Literata, bundled with the
app under the SIL Open Font License. The prompt shows as gray text while the
entry is empty. The separate editor design replaces only this view. Entry
bodies are markdown strings in both versions, so the data doesn't change when
the editor does.

### Storage

*   **Where the data lives.** `ModelContainer` uses
    `ModelConfiguration(cloudKitDatabase: .none)`. The app isn't sandboxed in
    v1, so SwiftData keeps one store file in
    `~/Library/Application Support/Remember/`.
*   **Saving.** `Library` works on the container's `mainContext`, which
    autosaves as I type. Every `Library` change also calls `save()`. So does
    leaving an entry, and the app saves once more before it quits.
*   **Signing and sandbox.** No App Sandbox in v1 (turned off with the
    `ENABLE_APP_SANDBOX = NO` build setting). It's only required for the
    Mac App Store, and Remember ships through Homebrew. Xcode signs the app
    with a free "Sign to Run Locally" (ad-hoc) signature, which Apple Silicon
    requires, and no paid account is needed.

    Each build's ad-hoc identity is different. A sandbox container would be
    tied to the build that created it, so an update could be refused access
    to the only copy of the notes. Without a sandbox, there's no container
    to check. (See [Risks & Mitigations](#risks--mitigations).)
*   **One copy.** The store on this Mac is the only copy. See Risks &
    Mitigations.
*   **If the store won't open** (a damaged file, or a schema migration that
    fails), the app shows an alert before any window: "Remember couldn't
    open your notes", the file's path, and "Show in Finder" / "Quit". Show
    in Finder reveals the file (so it can be restored from Time Machine)
    and then quits. The app never deletes the file or creates a new empty
    store in its place
    ([decisions](./decisions.md#if-my-notes-wont-open-tell-me-and-let-me-find-the-file)).
*   **Turning sync on later.** The steps:
    1.  Get the paid Apple Developer account.
    2.  Create a CloudKit container.
    3.  Add the iCloud and push notification entitlements.
    4.  Sign with the account's Team ID.
    5.  Switch to `cloudKitDatabase: .private("iCloud.<bundle id>")`.
    6.  Deploy the CloudKit schema to production.

    The data model won't need reshaping. Existing local records are expected
    to upload as they are, but this hasn't been verified. Once sync is on,
    two Macs editing the same entry before syncing means the last save wins.

### Themes

The colors are color sets in the asset catalog, each with a light and a dark
value, so the app follows macOS appearance without extra code.
*   The accent is the standard `AccentColor` set (used through `.tint` and
    `Color.accentColor`).
*   The others are `RememberBackground`, `RememberText`,
    `RememberSecondaryText`, `RememberSidebar`, `RememberTab`, and
    `RememberTabSelected`. The prefix keeps their generated symbols
    (`Color.rememberBackground`, and so on) from clashing with SwiftUI's own
    names.
*   Code uses the symbols Xcode generates, so there's no second list to keep
    in sync.
Exact values are still open (see Open Questions).

## Alternatives Considered

These come from [decisions.md](./decisions.md) and from the calls made while
drafting this doc. The license decision (GPL-3.0 over MIT or a noncommercial
license) is in `decisions.md` too, but it doesn't affect the design, so it's
left out here.

### Alternative A: Plain markdown files on disk instead of SwiftData

*   **Pros**: Notes open in Obsidian or any editor. No lock-in, and export
    isn't needed.
*   **Cons**:
    *   The app would have to handle sync (iCloud Drive file coordination)
        itself.
    *   It would also have to handle edits made outside the app and
        conflicts between files.
    *   Book metadata and progress would need sidecar files or front matter
        that other apps could break.
*   **Reason for Rejection**: Rejected by author, twice
    ([decisions: Data lives in the app](./decisions.md#data-lives-in-the-app-swiftdata--icloud),
    [decisions: Everything stays local](./decisions.md#everything-stays-local-no-99-account)).
    *   First rejected because sync to the phone working with no effort
        mattered more than opening notes in other apps.
    *   Looked at again after dropping iCloud. Files would have given free
        Mac-to-Mac sync through an iCloud Drive folder.
    *   Still rejected, because it's the biggest rewrite and brings file
        watching, outside edits, and iCloud Drive conflict copies. Local
        SwiftData keeps the plan as it is and keeps the model ready for sync
        (see Storage).

### Alternative B: iCloud sync through CloudKit in v1

*   **Pros**: Books and entries show up on every Mac, and on iOS later, with
    no setup. Data has a second copy in iCloud.
*   **Cons**: Needs the $99/yr Apple Developer account just to create the
    CloudKit container, even for development.
*   **Reason for Rejection**: Rejected by author
    ([decisions: Everything stays local](./decisions.md#everything-stays-local-no-99-account)).
    Not paying for it until there's a real need, like the iOS app. The model
    stays ready for it.

### Alternative C: Local SwiftData that also writes `.md` copies

*   **Pros**: Notes become readable files I can open or back up anywhere,
    while the app keeps its database.
*   **Cons**: The files are copies only. Edits made in Obsidian get ignored and
    then overwritten on the next save, without warning.
*   **Reason for Rejection**: Rejected by author
    ([decisions: Everything stays local](./decisions.md#everything-stays-local-no-99-account)).
    Edits made to the copies outside the app would be silently overwritten.
    Export covers getting notes out later.

### Alternative D: A reading timer for reading time

*   **Pros**: Gives actual reading time, not an estimate.
*   **Cons**:
    *   It's only accurate if I remember to start and stop it, which I won't
        do.
    *   It needs UI that's open during reading, but the app is meant for
        after reading.
*   **Reason for Rejection**: Rejected by author
    ([decisions: Stats come from progress](./decisions.md#stats-come-from-progress--the-books-info)).
    Logging where I stopped is enough, and the estimate is labeled as one.

### Alternative E: Command bar inside the app window only

*   **Pros**: Plain SwiftUI. No background process, hotkey, or `NSPanel`. The
    same pattern carries over to iOS.
*   **Cons**: I'd have to switch to Remember before typing a command.
*   **Reason for Rejection**: Rejected by author
    ([decisions: The command bar works from anywhere](./decisions.md#the-command-bar-works-from-anywhere)).
    Jotting a note right after reading, from whatever app is open, is the main
    reason for the command bar. The extra macOS-only code is accepted.

### Alternative F: Store progress as a Swift enum (`.page(142)`)

*   **Pros**: The most natural Swift. The compiler forces every unit to be
    handled.
*   **Cons**: When comics add a new case, an older app version receiving it
    through sync (once sync exists) can't decode the record.
*   **Reason for Rejection**: Rejected by author
    ([decisions: Where I stopped is two plain fields](./decisions.md#where-i-stopped-is-two-plain-fields)).
    Two plain fields (unit string and number) sync cleanly and stay readable
    across app versions. The enum still exists in code as a wrapper over the
    string.

### Alternative G: Progress as a separate `ProgressMark` record

*   **Pros**: The most room for comics, such as an issue inside a volume.
*   **Cons**:
    *   One extra CloudKit record per entry once sync is on.
    *   The mark and the entry can sync in either order, so code has to
        handle an entry with no mark, and stats can be briefly stale.
*   **Reason for Rejection**: Rejected by author
    ([decisions: Where I stopped is two plain fields](./decisions.md#where-i-stopped-is-two-plain-fields)).
    Adding one optional field later covers collected editions without the
    sync-ordering problems.

### Alternative H: Progress unit chosen per entry

*   **Pros**: Most flexible. I could log a page one day and a chapter the
    next.
*   **Cons**: Stats break when units mix:
    *   percent done can't come from a chapter number without a chapter count
    *   the reading time estimate only works between page entries
    *   the progress line jumps between units
*   **Reason for Rejection**: Rejected by author
    ([decisions: Pages or chapters is set per book](./decisions.md#pages-or-chapters-is-set-per-book)).
    This was the earlier call, replaced on 2026-12-01 by a unit set per book
    so stats stay consistent. Chapter-tracked books give up the reading time
    estimate.

### Alternative I: Design the editor in this same doc

*   **Pros**: One doc for all of v1, and the core and the editor are designed
    together.
*   **Cons**: Hiding markdown while typing is the riskiest, least-proven part
    of the app. If the spike shows the approach doesn't work, a design built
    around it has to be reworked.
*   **Reason for Rejection**: Rejected by author
    ([decisions: The editor gets its own design doc](./decisions.md#the-editor-gets-its-own-design-doc)).
    The editor gets its own design after the spike. This doc only fixes the
    boundary: a view that reads and writes a markdown string.

--------------------------------------------------------------------------------

## Non-Functional Requirements

*   **Privacy.** Everything stays on the Mac.
    *   The only network calls are book lookups, cover downloads, Metron
        lookups, and issue-list refreshes. They send the search text, ISBN,
        or barcode to Open Library, Google Books as a fallback, and Metron.
    *   Every client sends the same generic User-Agent. Metron also gets my
        login. Nothing else about me is sent.
    *   A Metron login and a Google key, both optional and kept in the
        Keychain. No analytics or crash reporting.
*   **Data safety.** The local store is the only copy. See Risks &
    Mitigations.
*   **Performance.** One person's library is tens of books and hundreds of
    entries, so stats are recalculated on the fly. Each lookup provider gets
    8 s at most, so the worst case before only "Add by hand" is offered is
    16 s. The Metron search runs alongside the book search, so that doesn't
    change. An issue-list refresh can take up to 30 s, in the background.
*   **Rollout.** Ships as an ad-hoc signed, not notarized, Homebrew cask from
    `peds24/tap`. The schema is versioned from day one (`RememberSchemaV1`),
    so later model changes go in as new schema versions.

## Risks & Mitigations

| Risk | Impact | Mitigation or accepted limit |
| --- | --- | --- |
| The local store is the only copy | Notes lost if the Mac dies without a backup | Time Machine backs up `~/Library/Application Support/`. Export is the planned fix. Accepted for v1. |
| Each update has a new ad-hoc signing identity | With a sandbox, an update could be refused access to the store | No App Sandbox in v1, so there's no container to check. Revisit if the app moves to the App Store or a paid Team ID. |
| Store corruption or a failed schema migration | App can't open the notes | Versioned schema from V1, with only lightweight (additive) changes planned. The app shows the file's path with "Show in Finder" and never replaces the file, so it can be restored from Time Machine. |
| Google Books quota (HTTP 429), or Open Library changing its response format | Lookup finds nothing | Each provider falls back to the other, then to "Add by hand". My own Google key avoids the shared quota. Decode tests run against saved responses so format changes show up as test failures. |
| An author request in the Open Library ISBN path fails | Missing author name | Keep what the edition returned. The book can be fixed with Edit book. |
| Lookup page count is wrong for my edition | Can't record my real page | The over-total prompt offers "Change to N pages". Edit book covers the rest. |
| Hotkey clashes with another app or a system shortcut | Command bar doesn't open | The default ⌃⌥R avoids Spotlight, Raycast, and macOS's input-source shortcut (⌃⌥Space). Any clash can be fixed in Settings. |
| macOS blocks the first open (not notarized) | Extra step on install | The README explains the System Settings → Privacy & Security → Open Anyway step. The cask quarantine question is in the cask plan. |
| An entry ends up without progress (crash, force quit, logout) | Stats skip that session | The field is highlighted when opened, and the guard runs again on leave. |
| Reading time counts pages read before the book was added | Estimate too high for books added mid-read | Accepted. Fixing it would need a "starting page" field on `add`. |
| A wrong `finish` | Book leaves the tabs | An empty `finish` query never picks a book. "Undo finish" on the overview covers the rest. |
| An ad-hoc signed update may need the login item approved again | Hotkey not ready after login until approved | Settings shows the login item's real status, with a button that opens System Settings → Login Items. |
| Metron is down or rate-limits me | No new series or issues found | Every problem has a message and "Add by hand". Writing and marking never need Metron. Next-issue dates, "out since", and suggestions use the last saved list. |
| macOS asks for keychain access after updates | An extra prompt | Accepted while the app is ad-hoc signed (decided 2026-12-04). A stable signing identity is a future improvement. |
| My login or key ends up in a test fixture in the public repo | A leaked login | `FixtureSecretsTests` (comics entry C9) fails if a fixture contains an `Authorization:` header, `key=`, or the `METRON_USER` or `METRON_PASS` values when they're set. |

## Additional Resources

*   [brainstorm.md](./brainstorm.md): the original idea and screenshots.
*   [decisions.md](./decisions.md): every product call, with dates.
*   Theme references:
    [theme-light.png](./attachments/theme-light.png),
    [theme-dark.png](./attachments/theme-dark.png).

## Future Improvements

*   **Editor design.** Hidden-markdown rendering, faded prompts, and Tab to
    keep a prompt and write under it. Replaces `EntryEditor` only.
*   **Export.** Get entries out as markdown files. Also covers the one-copy
    risk.
*   **iCloud sync.** The steps under [Storage](#storage), once there's a paid
    Apple Developer account.
*   ~~**Comics.** An `issue` unit and an optional volume field on `Entry`, added
    in `RememberSchemaV2`.~~ Done in v1. See [comics.md](./comics.md).
*   **iOS app.** Reuses RememberKit as-is.

--------------------------------------------------------------------------------

## Detailed Implementation Plan

### Before starting

*   **Editor spike.** Per `decisions.md`, the throwaway test of the
    hidden-markdown editor runs before build step 1. It's separate work with
    its own design. Nothing in this plan changes based on its result, because
    the core only uses `EntryEditor` (see Editor boundary).
*   **Toolchain.**
    *   Xcode 27 or later.
    *   Swift 6 language mode.
    *   Deployment target macOS 15.0.
    *   XcodeGen (`brew install xcodegen`), which generates
        `Remember.xcodeproj` from `project.yml`
        ([decisions](./decisions.md#xcode-project-comes-from-xcodegen)).
    *   The iOS platform installed in Xcode (`xcodebuild -downloadPlatform
        iOS`), for the RememberKit iOS build check.
*   **Signing.** Ad-hoc ("Sign to Run Locally"), with no paid account and no
    App Sandbox. The build settings are in entry 22.
*   **Bundle ID.** `com.peds24.remember`. Settings (`UserDefaults`) are tied
    to it, so it shouldn't change after the first release.
*   **Dependencies.** One: `KeyboardShortcuts`
    (`https://github.com/sindresorhus/KeyboardShortcuts`). It's pinned to an
    exact version: the newest 2.x tag when step 4 starts, written into
    `project.yml` and DEVLOG. It's added to the app target only. RememberKit
    has no dependencies.
*   **Font.** Literata, a variable font under the SIL Open Font License. The
    OFL allows bundling it with GPL-3.0 software. The font stays under the
    OFL and ships with its `OFL.txt`. It's registered at launch with
    `CTFontManagerRegisterFontsForURL`, so there's no Info.plist font key and
    no folder-layout dependency.
*   **Placeholders.** In this plan, `<n>`, `<unit>`, `<title>`, and
    `<shortcut>` stand for values filled in at run time.

### Build order

| Step | Entries | Done when |
| --- | --- | --- |
| 1. Kit core | 1-12 | `swift test --package-path Packages/RememberKit` passes the step 1 test files (entry 12). |
| 2. Lookup | 13-17 | The step 2 test files pass (entry 17). |
| CA. Comics kit: data and lookup | [comics](./comics.md) C1-C9 | Runs after step 2. All RememberKit tests pass. |
| 3. Logic (with comics CB, C10-C17) | 18-21 | All RememberKit tests pass, and the iOS build check passes. |
| 4. App shell (with comics C18-C19) | 22-31 | `xcodegen generate` and the macOS build succeed with no warnings. Manual checks 16 and 18 pass. |
| 5. Main window (with comics C20-C25) | 32-41, 51 | The build has no warnings. Manual checks 3, 4, 5, 13, 14, and 15 pass, using the Debug menu (entry 51) and the overview. |
| 6. Command bar (with comics C26) | 42-46 | The build has no warnings. Manual checks 1, 2, 6, 7, 8, 9, 10, 11, 12, and 17 pass, and comics M8-M10. |
| 7. Docs (with comics C27-C31) | 47-50 | The README build steps work from a fresh clone. |

Each entry below belongs to exactly one step. Entries 46 and 51 change files
created in earlier steps. Entry 21 is the list of test cases that entries 12,
17, 19, and 20 implement. It's not a separate file.

### Target Files to Create/Modify

Paths are relative to the repo root.

#### Step 1: RememberKit core

##### 1. `Packages/RememberKit/Package.swift` (Create)

*   **Type / Scope**: Swift package manifest.
*   **Proposed Changes**:
    *   `swift-tools-version: 6.0`.
    *   Platforms `.macOS(.v15)` and `.iOS(.v18)`. The iOS build check
        (Verification) is what catches macOS-only APIs.
    *   One library product `RememberKit`.
    *   One test target `RememberKitTests` (Swift Testing), with
        `resources: [.copy("Fixtures")]`, so files load from
        `Bundle.module.url(forResource:withExtension:subdirectory: "Fixtures")`.
    *   Sources import Foundation, SwiftData, and Observation only. Comics
        (C29) adds Security and Synchronization.
    *   Every type and member the app uses is `public`.

##### 2. `Packages/RememberKit/Sources/RememberKit/Models/RememberSchemaV1.swift` (Create)

*   **Type / Scope**: SwiftData versioned schema and the V1 models.
*   **Proposed Changes**:
    *   `enum RememberSchemaV1: VersionedSchema`. Both of these are computed,
        not stored, so Swift 6 doesn't flag them:
        *   `static var versionIdentifier: Schema.Version { .init(1, 0, 0) }`
        *   `static var models: [any PersistentModel.Type] { [Book.self,
            Reading.self, Entry.self] }`
    *   The three `@Model final class`es are nested inside it, with the
        fields from the Data model tables.
    *   Every model follows all three CloudKit rules: no unique attributes, a
        default value on every attribute (or optional), and every
        relationship optional with an inverse.
    *   Top-level `public typealias Book = RememberSchemaV1.Book` (and the
        same for `Reading` and `Entry`).
    *   `enum RememberMigrationPlan: SchemaMigrationPlan`, with `schemas`
        and `stages` as computed properties: `[RememberSchemaV1.self]` and
        `[]`.

##### 3. `Packages/RememberKit/Sources/RememberKit/Models/Model+Helpers.swift` (Create)

*   **Type / Scope**: Computed helpers on the models.
*   **Proposed Changes**:
    *   **`Book`:**
        *   `unit: ProgressUnit`.
        *   `total: Int?`: `pageCount` or `chapterCount`, depending on the
            unit.
        *   `openReading: Reading?`.
        *   `latestReading: Reading?`, the reading with the latest
            `startedAt`.
        *   `isCurrent: Bool`.
        *   `allEntriesByDate: [Entry]`, ascending by `createdAt`.
        *   `latestActivity: Date`, the newest entry's `createdAt`, or
            `addedAt` if there are no entries.
        *   `hasProgress: Bool`.
    *   **`Reading`:**
        *   `endedReasonValue: EndedReason?`.
        *   `entriesByDate: [Entry]`.
        *   `reviewEntry: Entry?`.
        *   `ordinal: Int`, the reading's 1-based position by `startedAt`.
    *   **`Entry`:**
        *   `kindValue: EntryKind`.
        *   `unitValue: ProgressUnit?`.
        *   `isBlank: Bool`, true when the body is empty or only whitespace.
        *   `book: Book?`.

##### 4. `Packages/RememberKit/Sources/RememberKit/Models/Values.swift` (Create)

*   **Type / Scope**: Plain Swift enums stored as strings in the model fields
    named below.
*   **Proposed Changes**: Each enum has `init(rawString:)` and `rawString`.
    Unknown strings round-trip unchanged.

    | Enum | Stored in | Case → string |
    | --- | --- | --- |
    | `ProgressUnit` | `Book.progressUnit`, `Entry.progressUnit` | `page` → `"page"`, `chapter` → `"chapter"`, `unknown(s)` → `s` |
    | `EntryKind` | `Entry.kind` | `session` → `"session"`, `review` → `"review"`, `unknown(s)` → `s` |
    | `BookSource` | `Book.source` | `openLibrary` → `"openlibrary"`, `googleBooks` → `"googlebooks"`, `manual` → `"manual"`, `unknown(s)` → `s` |
    | `EndedReason` | `Reading.endedReason` | `finished` → `"finished"`, `stopped` → `"stopped"`, `unknown(s)` → `s` |

##### 5. `Packages/RememberKit/Sources/RememberKit/Persistence/ModelContainerFactory.swift` (Create)

*   **Type / Scope**: Storage setup.
*   **Proposed Changes**:
    *   `static let storeURL: URL` is
        `~/Library/Application Support/Remember/Remember.store`. It's built
        from `FileManager.default.urls(for: .applicationSupportDirectory, in:
        .userDomainMask)`.
    *   `static func make(inMemory: Bool = false) throws -> ModelContainer`.
        *   It uses `Schema(versionedSchema: RememberSchemaV1.self)`,
            `RememberMigrationPlan`, and `cloudKitDatabase: .none`.
        *   On disk, it creates the `Remember` folder if it's missing and
            uses `storeURL`. Without an explicit URL, a non-sandboxed app
            would share `default.store` with other apps.
        *   `inMemory: true` uses `isStoredInMemoryOnly`.
    *   It never deletes or replaces an existing store. A failure is thrown
        to the caller (entry 24).

##### 6. `Packages/RememberKit/Sources/RememberKit/Lookup/BookCandidate.swift` (Create)

*   **Type / Scope**: `Sendable` value.
*   **Proposed Changes**:
    *   Fields: `title: String`, `author: String`, `isbn: String?`
        (ISBN-13), `pageCount: Int?`, `coverURL: URL?`, `year: Int?`,
        `source: BookSource`, `sourceID: String?`.
    *   `static func manual(title:author:pageCount:)` gives source `.manual`,
        with no ISBN or sourceID.

##### 7. `Packages/RememberKit/Sources/RememberKit/Lookup/ISBN.swift` (Create)

*   **Type / Scope**: Pure functions.
*   **Proposed Changes**: `ISBN.normalize(_ query: String) -> String?`
    returns an ISBN-13 or nil, following the rules under "ISBNs" in Book
    lookup:
    *   Strip hyphens and spaces, and uppercase `x`.
    *   **10 characters:** 9 digits plus a digit or `X`, and the ISBN-10
        check must pass (weights 10 to 1, sum mod 11 = 0). Convert by
        putting `978` in front of the first 9 digits and computing the
        ISBN-13 check digit.
    *   **13 digits:** must start with `978` or `979`, and the ISBN-13 check
        must pass (weights 1 and 3, alternating; sum mod 10 = 0).
    *   Anything else returns nil.

##### 8. `Packages/RememberKit/Sources/RememberKit/Entries/ProgressValidator.swift` (Create)

*   **Type / Scope**: Pure function.
*   **Proposed Changes**: `validate(_ value: Int, total: Int?, unit:
    ProgressUnit) -> Result<Int, ProgressError>`.
    *   `ProgressError.negative`, with the message "Can't be below 0."
    *   `ProgressError.overTotal(total, unit)`, with the message "This book
        has <n> <unit>." The unit is singular when n is 1 ("1 page").
    *   On `overTotal`, the UI offers "Change to <n> <unit>".

##### 9. `Packages/RememberKit/Sources/RememberKit/Library/LibraryError.swift` (Create)

*   **Type / Scope**: Error type with user-facing messages.
*   **Proposed Changes**: `enum LibraryError: Error, LocalizedError`, with
    these messages:

    | Case | Message |
    | --- | --- |
    | `blankTitle` | "Title can't be empty." |
    | `invalidCount` | "Page and chapter counts have to be 1 or more." |
    | `noOpenReading` | "You're not reading this book right now." |
    | `alreadyOpen` | "You're already reading this." |
    | `nothingToUndo` | "There's nothing to undo." |
    | `unitLocked` | "Can't switch between pages and chapters after you've logged progress." |
    | `invalidRating` | "Ratings go from 1 to 5." |
    | `progressOnReview` | "Review entries don't have a stopping point." |
    | `progress(ProgressError)` | the `ProgressError` message |
    | `saveFailed(String)` | "Couldn't save: <reason>" |

##### 10. `Packages/RememberKit/Sources/RememberKit/Library/LibraryOrdering.swift` (Create)

*   **Type / Scope**: Pure sorting and filtering, shared by `Library` and the
    `@Query` views.
*   **Proposed Changes**:
    *   `currentReads(_:)`: keep `isCurrent`, sort by `latestActivity`
        descending, then `title` ascending.
    *   `finished(_:)`: keep `!isCurrent`, sort by the latest reading's
        `endedAt` descending, then `title` ascending.
    *   `normalizedKey(title:author:) -> String`, in this order:
        1.  Lowercase.
        2.  `folding(options: .diacriticInsensitive, locale: nil)`.
        3.  Replace every character that isn't a letter or number with a
            space.
        4.  Collapse runs of whitespace to one space, and trim.
        5.  Join title and author with `"|"`.

##### 11. `Packages/RememberKit/Sources/RememberKit/Library/Library.swift` (Create)

*   **Type / Scope**: `@MainActor final class`. It makes every data change
    except typing in an entry body, which the editor binds to `entry.body`
    directly.
*   **Proposed Changes**:
    *   `init(context: ModelContext)`. The app passes
        `container.mainContext`.
    *   Every method that changes data is `throws` and ends with
        `try save()`. `save()` wraps a `context.save()` failure in
        `LibraryError.saveFailed`.
    *   **Queries** (the command bar uses these; views use `@Query`):
        *   `allBooks()`.
        *   `currentReads()` and `finishedBooks()`, through
            `LibraryOrdering`.
        *   `book(id:) -> Book?` and `entry(id:) -> Entry?`.
    *   **Duplicates:** `duplicate(of: BookCandidate) -> DuplicateMatch?`.
        *   Hard matches come first: the same ISBN-13, or the same
            `(source, sourceID)` when both are set. They return
            `.current(Book)` or `.finished(Book)`.
        *   Otherwise, equal `LibraryOrdering.normalizedKey` values return
            `.possible(Book)`.
        *   `DuplicateMatch` is declared in this file.
    *   **Adding:**
        *   `addBook(_ c: BookCandidate, unit: ProgressUnit, chapterCount:
            Int?, cover: Data?) throws -> Book`. Creates the `Book` and its
            first `Reading`. Throws `.blankTitle` or `.invalidCount`.
    *   **Entries:**
        *   `startEntry(for: Book) throws -> Entry`. Throws `.noOpenReading`.
        *   `setProgress(_ value: Int, on: Entry, raisingTotal: Bool = false)
            throws`.
            *   A review entry throws `.progressOnReview`.
            *   With `raisingTotal`, it first sets the book's total to
                `value`.
            *   Then it validates, sets `progressValue`, and copies the
                book's unit.
        *   `delete(_ entry: Entry) throws`.
    *   **Readings:**
        *   `finish(_ book: Book) throws -> Entry`. Throws `.noOpenReading`.
            Sets `endedAt = now` and `endedReason = "finished"`. Returns the
            reading's existing review entry if it has one, or creates one.
        *   `stopReading(_ book: Book) throws`. Throws `.noOpenReading`.
        *   `undoFinish(_ book: Book) throws`. Clears `endedAt` and
            `endedReason` on the latest reading. Throws `.nothingToUndo`
            when the latest reading is still open.
        *   `readAgain(_ book: Book) throws -> Reading`. Throws `.alreadyOpen`.
        *   `setRating(_ r: Int?, on: Reading) throws`. Throws
            `.invalidRating` outside 1...5. Nil clears it.
    *   **Books:**
        *   `updateBook(_ b: Book, title: String, author: String, pageCount:
            Int?, chapterCount: Int?, unit: ProgressUnit) throws`. Throws
            `.blankTitle`, `.invalidCount`, or `.unitLocked`.
        *   `deleteBook(_ b: Book) throws`. Cascades to its readings and
            entries.
    *   `save() throws`. It's called by `Navigator.requestExit` and by
        `AppDelegate` before quitting.

##### 12. Step 1 test files (Create)

*   **Type / Scope**: Swift Testing files under
    `Packages/RememberKit/Tests/RememberKitTests/`: `ValuesTests.swift`,
    `ISBNTests.swift`, `ProgressValidatorTests.swift`, and
    `LibraryTests.swift`.
*   **Proposed Changes**: The cases are listed in entry 21.

#### Step 2: Lookup

##### 13. `Packages/RememberKit/Sources/RememberKit/Lookup/HTTPClient.swift` (Create)

*   **Type / Scope**: Protocol, errors, and the `URLSession` implementation.
*   **Proposed Changes**:
    *   `public protocol HTTPClient: Sendable { func get(_ url: URL) async
        throws -> Data }`.
    *   `public enum LookupError: Error`, with these cases:
        *   `.badStatus(Int)`
        *   `.network`
        *   `.decoding`
        *   `.timedOut`
    *   `public struct URLSessionHTTPClient: HTTPClient`:
        *   It builds a `URLRequest` with `timeoutInterval = 5` (an idle
            timeout) and `User-Agent: Remember (macOS)`.
        *   Non-2xx → `.badStatus(code)`.
        *   A `URLError` → `.network`.

##### 14. `Packages/RememberKit/Sources/RememberKit/Lookup/OpenLibraryClient.swift` (Create)

*   **Type / Scope**: API client.
*   **Proposed Changes**: `init(http: HTTPClient)`. URLs are built with
    `URLComponents.queryItems`.
    *   `search(title:)` uses the search URL and `fields=` from Book lookup.
    *   **`lookup(isbn13:)`** returns zero or one result:
        1.  Fetch `https://openlibrary.org/isbn/<isbn13>.json`.
            `.badStatus(404)` → `[]`.
        2.  Get the author keys:
            *   The edition's `authors` decodes as `[{ "key": String }]`.
            *   If the edition has none, fetch
                `https://openlibrary.org` + `works[0].key` + `.json`. Its
                `authors` decodes as `[{ "author": { "key": String } }]`.
        3.  Fetch up to 3 author records in parallel, from
            `https://openlibrary.org` + key + `.json`. A key already starts
            with `/authors/`. A failed fetch leaves that name out.
    *   The mapping follows Book lookup's table.
        *   Covers come from `https://covers.openlibrary.org/b/id/<id>-M.jpg`.
            Cover IDs ≤ 0 are skipped.
        *   The year is the first match of `\d{4}` in `publish_date`.
        *   Decode failures → `.decoding`.

##### 15. `Packages/RememberKit/Sources/RememberKit/Lookup/GoogleBooksClient.swift` (Create)

*   **Type / Scope**: API client.
*   **Proposed Changes**: `init(http: HTTPClient)`.
    *   `search(title:)` uses `volumes?q=<q>&maxResults=10`.
    *   `lookup(isbn13:)` uses `volumes?q=isbn:<isbn13>&maxResults=10`.
    *   `items` is optional in the response. If it's missing, the result is
        `[]`.
    *   The mapping follows Book lookup's table. An ISBN-10-only result goes
        through `ISBN.normalize`.
    *   `http://` thumbnails are rewritten to `https://`.

##### 16. `Packages/RememberKit/Sources/RememberKit/Lookup/LookupService.swift` (Create)

*   **Type / Scope**: `public final class`, which handles fallback and
    deadlines.
*   **Proposed Changes**:
    *   `init(openLibrary:googleBooks:providerDeadline: Duration = .seconds(8),
        coverDeadline: Duration = .seconds(5))`.
    *   `convenience init(http: HTTPClient = URLSessionHTTPClient())`.
    *   `lookup(_ query: String) async -> LookupResults`.
        *   `LookupResults` is declared here. `results.books` holds at most 10
            `BookCandidate`s, and `isEmpty` is true when nothing was found.
            Comics (C29) adds series and issues to it.
        *   If `ISBN.normalize(query)` returns a value, it uses
            `lookup(isbn13:)`. Otherwise it uses `search(title:)`.
        *   Open Library runs under `providerDeadline`. If it throws,
            returns nothing, or misses the deadline, Google Books runs under
            its own `providerDeadline`.
        *   It never throws.
    *   `downloadCover(_ url: URL) async -> Data?` runs under
        `coverDeadline` and returns nil on any failure.
    *   `withDeadline(_:_:)` is declared here, built on
        `withThrowingTaskGroup`. It races the work against
        `Task.sleep(for:)`, throws `.timedOut`, and cancels the loser.

##### 17. Step 2 test support, fixtures, and test files (Create)

*   **Type / Scope**: The test-target files under
    `Packages/RememberKit/Tests/RememberKitTests/`.
*   **Proposed Changes**:
    *   **`Support/StubHTTPClient.swift`:** an `actor StubHTTPClient:
        HTTPClient`.
        *   A request matches a registered URL when the host, the path, and
            the set of decoded query items are all equal. Query order
            doesn't matter.
        *   Each registered URL has one response:
            *   `.fixture(String)`
            *   `.error(LookupError)`
            *   `.delayed(Duration, then: Response)`
        *   An unknown URL throws `.network`.
        *   `calls: [URL]` records every request.
    *   **`Fixtures/`:** recorded once with `curl -A "Remember (macOS)"
        '<url>' -o <file>`.

        | File | Request |
        | --- | --- |
        | `ol-search-project-hail-mary.json` | `https://openlibrary.org/search.json?q=project hail mary&limit=10&fields=key,title,author_name,first_publish_year,number_of_pages_median,isbn,cover_i` |
        | `ol-search-good-omens.json` | the same, with `q=good omens` |
        | `ol-search-empty.json` | the same, with `q=zzqqxxnotabook` |
        | `ol-edition-9780593135204.json` | `https://openlibrary.org/isbn/9780593135204.json` |
        | `ol-edition-no-authors.json` | a copy of the edition fixture with `authors` removed, for the work fallback |
        | `ol-work-project-hail-mary.json` | `https://openlibrary.org` + that edition's `works[0].key` + `.json` |
        | `ol-author-andy-weir.json` | `https://openlibrary.org` + the edition's author key + `.json` |
        | `gb-search-project-hail-mary.json` | `https://www.googleapis.com/books/v1/volumes?q=project hail mary&maxResults=10` |
        | `gb-isbn-9780593135204.json` | `https://www.googleapis.com/books/v1/volumes?q=isbn:9780593135204&maxResults=10` |
        | `gb-isbn10-only.json` | a copy of the ISBN fixture with only the `ISBN_10` identifier kept |
        | `gb-empty.json` | `https://www.googleapis.com/books/v1/volumes?q=zzqqxxnotabook&maxResults=10` |

        Spaces in the table stand for whatever `curl` and `URLComponents`
        encode. The stub compares decoded query items, so `+` and `%20`
        match.
    *   **Test files:** `OpenLibraryClientTests.swift`,
        `GoogleBooksClientTests.swift`, and `LookupServiceTests.swift`.
        The cases are in entry 21.

#### Step 3: Logic

##### 18. `Packages/RememberKit/Sources/RememberKit/Stats/` (Create): `BookStats.swift`, `ReadingPace.swift`

*   **Type / Scope**: Pure value, calculation, and formatting.
*   **Proposed Changes**:
    *   **`struct BookStats`:**
        *   `unit`
        *   `position: Int?`
        *   `total: Int?`
        *   `percentDone: Int?`
        *   `remaining: Int?`
        *   `dayNumber: Int`
        *   `estimatedMinutes: Int?`
    *   **`static func make(book:reading:minutesPerPage:today:calendar:)`:**
        *   `percentDone = position * 100 / total`, using integer division,
            clamped to 0...100.
        *   `remaining = max(0, total − position)`.
        *   `dayNumber` is the calendar days from `startedAt` to today (or
            `endedAt`), plus 1.
        *   `estimatedMinutes = Int((Double(pages) * pace).rounded())`.
            It's nil for chapter books.
    *   **Formatting:**
        *   `static func formatEstimate(minutes: Int) -> String?` returns
            nil for 0.
        *   `func displayParts() -> [String]` and `var displayString`
            (joined with " · ") follow "How it's shown" in Stats.
    *   **`enum ReadingPace`:**
        *   `defaultMinutesPerPage = 1.5`
        *   `range = 0.5...5.0`
        *   `step = 0.1`
        *   `defaultsKey = "minutesPerPage"`

##### 19. `Packages/RememberKit/Sources/RememberKit/Navigation/` (Create): `EntryExitGuard.swift`, `Navigator.swift`, and test files `EntryExitGuardTests.swift`, `NavigatorTests.swift`

*   **Comics:** [C15](./comics.md#c15-packagesrememberkitsourcesrememberkitnavigation-modify-created-in-v1-core-step-3-entryexitguardswift-navigatorswift) replaces `PendingExit` below. It gains `decision: ExitDecision`.

*   **Type / Scope**: The exit guard and navigation state. They live in
    RememberKit so they can be unit tested
    ([decisions](./decisions.md#the-where-did-you-stop-logic-lives-in-rememberkit)).
*   **Proposed Changes**:
    *   **`EntryExitGuard.decide(for: Entry) -> ExitDecision`.**
        `ExitDecision` is declared here: `.leave`, `.deleteThenLeave`, or
        `.askForProgress`, as in the Required progress table. An unknown
        kind gets `.leave`.
    *   **`enum Destination: Equatable`:** `.none`, `.book(UUID)`,
        `.entry(UUID)`, `.add(query: String)`.
    *   **`enum ExitReason`:** `.navigate(Destination)`,
        `.command(@MainActor @Sendable () -> Void)`, `.quit`.
    *   **`enum ExitResult`:** `.allowed`, `.blocked`.
    *   **`struct PendingExit: Identifiable`:** `id: UUID`, `entryID: UUID`,
        `reason: ExitReason`.
    *   **`enum PendingOutcome`:** `.saved(Int, raisingTotal: Bool)`,
        `.deleted`, `.cancelled`.
    *   **`@MainActor protocol NavigatorHost: AnyObject`:**
        *   `func showMainWindow()`
        *   `func replyToTerminate(_ shouldQuit: Bool)`
    *   **`@MainActor @Observable final class Navigator`:**
        *   `init(library: Library)`, with `weak var host: NavigatorHost?`.
        *   `private(set) var selection: Destination = .none`.
        *   `selectedEntry: Entry?` and `selectedBook: Book?` (for `.entry`,
            the book is `entry.book`).
        *   `private(set) var pendingExit: PendingExit?`.
        *   `private(set) var previousSelection: Destination`. It records
            the selection from just before the selection became `.add`.
        *   `var lastError: LibraryError?`. It's cleared whenever the
            selection changes.
        *   **`requestExit(for reason: ExitReason) -> ExitResult`:**
            1.  If `pendingExit` is already set, return `.blocked` and drop
                this request. The first request keeps its place.
            2.  Call `try? library.save()`.
            3.  If the selection isn't `.entry`, or the entry no longer
                exists, the decision is `.leave`. Otherwise use
                `EntryExitGuard`.
            4.  On `.leave`, carry out the reason. On `.deleteThenLeave`,
                delete through `Library`, then carry out the reason. On
                `.askForProgress`, set `pendingExit`, call
                `host?.showMainWindow()`, and return `.blocked`.

            "Carry out" means:

            | Reason | Allowed right away | After Save or Delete | After Cancel |
            | --- | --- | --- | --- |
            | `.navigate(d)` | `selection = d` | `selection = d` | nothing |
            | `.command(f)` | run `f` | run `f` | nothing (`f` is dropped) |
            | `.quit` | nothing (the caller returns `.terminateNow`) | `host?.replyToTerminate(true)` | `host?.replyToTerminate(false)` |
        *   **`navigate(to destination: Destination)`:** does nothing if
            `destination == selection`. Otherwise it's
            `requestExit(for: .navigate(destination))`. Tabs, the sidebar,
            and back/forward use it.
        *   **`select(_ destination: Destination)`:** sets the selection
            without the guard. It may only be called when the current
            selection isn't `.entry`, or right after the selected entry was
            deleted. That covers `.command` closures, the add screen
            finishing, Read again from the overview, and after Delete entry.
        *   **`resolvePendingExit(_ outcome: PendingOutcome) -> LibraryError?`:**
            *   It applies `.saved` or `.deleted` through `Library`.
            *   If that throws, it keeps `pendingExit` and returns the error.
            *   Otherwise it clears `pendingExit`, carries out the reason
                from the matching column, and returns nil.
        *   **`newEntry(in book: Book)`** is used by the footer, the
            overview, and the Debug menu. It runs
            `requestExit(for: .command { do { select(.entry(try
            library.startEntry(for: book).id)) } catch { lastError = error
            } })`. `lastError: LibraryError?` is shown by the caller.

##### 20. `Packages/RememberKit/Sources/RememberKit/` (Create): `Commands/Command.swift`, `Commands/CommandParser.swift`, `Commands/BookMatcher.swift`, `Adding/AddBookFlow.swift`, and test files `CommandParserTests.swift`, `BookMatcherTests.swift`, `BookStatsTests.swift`, `AddBookFlowTests.swift`

*   **Type / Scope**: Command parsing, matching, and the add flow's states.
*   **Proposed Changes**:
    *   **Command types:**
        *   `enum CommandVerb: CaseIterable { add, write, remember, finish }`.
        *   `struct ParsedCommand { verb: CommandVerb?; query: String;
            verbCandidates: [CommandVerb] }`.
    *   **`CommandParser.parse(_ text: String) -> ParsedCommand`:**
        *   Trim the text and split it at the first run of whitespace.
        *   The first word is matched as a case-insensitive prefix of each
            verb.
        *   `verb` is set only when exactly one verb matches.
        *   `verbCandidates` lists every verb that still matches. Empty text
            gives all four.
    *   **`BookMatcher.match(_ query:, in books:, limit: 5) -> [Book]`:**
        *   It compares with `.caseInsensitive` and `.diacriticInsensitive`.
        *   Prefix matches come first, then contains matches. Within each
            group, sort by `latestActivity` descending, then title.
        *   An empty query returns the first `limit` books in activity
            order.
    *   **`@MainActor @Observable final class AddBookFlow`:**
        *   `init(query:, previous: Destination, lookup: LookupService,
            library: Library)`.
        *   **Stored:**
            *   `results: [BookCandidate]`
            *   `manualDraft: (title: String, author: String, pageCount:
                Int?)`
            *   `origin` (`.results` or `.manual`)
            *   `error: String?`
        *   **`state`:**
            *   `.searching`
            *   `.results`
            *   `.manualForm`
            *   `.duplicate(DuplicateMatch, BookCandidate)`
            *   `.chooseUnit(BookCandidate)`
            *   `.saving`
            *   `.askWrite(Book)`
            *   `.done(Destination)`
        *   **Methods:**
            *   `start()`: `.searching`, then the lookup, then `results` is
                stored, then `.results`.
            *   `pick(_ c:)`: sets `origin = .results`, then the duplicate
                check, then `.duplicate` or `.chooseUnit(c)`.
            *   `openManualForm()`: `.manualForm`.
            *   `submitManual(title:author:pageCount:)`: if the title is
                blank, it sets `error = "Title can't be empty."` and stays.
                Otherwise it sets `origin = .manual`, then
                `BookCandidate.manual`, then the duplicate check, then
                `.duplicate` or `.chooseUnit`.
            *   `addAnyway()`: `.chooseUnit(candidate)`.
            *   `openExisting()`: `.done(.book(id))`.
            *   `readAgain()`: `library.readAgain`, then `startEntry`, then
                `.done(.entry(id))`.
            *   `chooseUnit(_ unit:, chapterCount:)`: `.saving`, then the
                cover download (skipped for manual books), then `addBook`,
                then `.askWrite(book)`.
            *   `answerWrite(_ yes: Bool)`: Yes → `startEntry`, then
                `.done(.entry(id))`. No → `.done(.book(id))`.
            *   `back()`: from `.duplicate` or `.chooseUnit`, it goes to
                `.results` if `origin == .results`, or `.manualForm` if
                `origin == .manual`. From `.manualForm` it goes to
                `.results`.
            *   `cancel()`: `.done(previous)`.

##### 21. Test cases (the list entries 12, 17, 19, and 20 implement)

*   **Type / Scope**: Each case is input → expected result. Dates use the
    `Calendar` of `TimeZone(identifier: "UTC")`.
*   **Proposed Changes**:
    *   **`ValuesTests`:**
        *   each known string → its case, and back
        *   `"volume"` → `ProgressUnit.unknown("volume")`, which stores back
            as `"volume"` (`"issue"` is a known unit now)
    *   **`ISBNTests`:**
        *   `"0-306-40615-2"` → `"9780306406157"`
        *   `"080442957x"` → `"9780804429573"`
        *   `"978-0-306-40615-7"` → `"9780306406157"`
        *   `"9780306406158"` → nil
        *   `"1234567890123"` → nil
        *   `"project hail mary"` → nil
    *   **`ProgressValidatorTests`** (total 320):
        *   0 → ok
        *   320 → ok
        *   321 → `.overTotal(320, .page)`, "This book has 320 pages."
        *   −1 → `.negative`
        *   total nil, 9999 → ok
        *   total 1 → "This book has 1 page."
        *   chapters, 12 → "This book has 12 chapters."
    *   **`LibraryTests`** (in-memory container):
        *   **`addBook`:**
            *   1 book and 1 open reading
            *   a blank title → `.blankTitle`
            *   `pageCount: 0` → `.invalidCount`
        *   **Queries:**
            *   `allBooks` after 2 adds has count 2
            *   `book(id:)` and `entry(id:)` find them, and a random UUID
                gives nil
        *   **`duplicate`:**
            *   the same ISBN on a current book → `.current`
            *   on a finished book → `.finished`
            *   `("openlibrary", "/works/OL1W")` with no ISBNs → `.current`
            *   "Project  Hail-Mary" by "andy weir" vs. "Project Hail Mary"
                by "Andy Weir" → `.possible` (both normalize to
                "project hail mary|andy weir")
            *   a manual candidate with the same title and author →
                `.possible`
            *   different books → nil
        *   **Ordering:**
            *   `currentReads`: the newer entry first, and a book with no
                entries by `addedAt`
            *   `finishedBooks`: the newest `endedAt` first, and equal dates
                by title
        *   **`startEntry`:** on a finished book → `.noOpenReading`.
        *   **`setProgress`:**
            *   copies the unit
            *   321 of 320 → `.progress(.overTotal)`
            *   `raisingTotal: true` → `pageCount == 321`
            *   on a review entry → `.progressOnReview`
        *   **`finish`:**
            *   sets `endedAt` and `"finished"` and returns a review
            *   no open reading → `.noOpenReading`
            *   `finish` → `undoFinish` → `finish` gives the same review
                entry ID, and the reading has 1 review
        *   **`undoFinish`:**
            *   after `finish`, `endedAt` is nil and `isCurrent` is true
            *   on an open reading → `.nothingToUndo`
        *   **`stopReading`:**
            *   gives `"stopped"` and no review
            *   no open reading → `.noOpenReading`
        *   **`readAgain`:**
            *   gives ordinal 2, and `startEntry` then works
            *   on an open reading → `.alreadyOpen`
        *   **`setRating`:** 0 or 6 → `.invalidRating`. Nil clears it.
        *   **`updateBook`:** changing the unit after progress →
            `.unitLocked`. Before any progress, it works.
        *   **Deleting:**
            *   `deleteBook` gives Reading and Entry fetch counts of 0
            *   `delete(entry)` removes only that entry
        *   **`save`:** after `addBook`, a second `ModelContext` on the same
            container fetches the book.
    *   **`OpenLibraryClientTests`:**
        *   **Search fixture, first result:**
            *   title "Project Hail Mary"
            *   author "Andy Weir"
            *   `isbn` has 13 digits
            *   `pageCount` > 0
            *   year 2021
            *   `coverURL` starts with `https://covers.openlibrary.org/b/id/`
        *   **Good Omens:** the author contains ", ".
        *   **Empty:** `[]`.
        *   **ISBN path:**
            *   edition and author fixtures → 1 result, with `sourceID`
                starting `/works/` and author "Andy Weir"
            *   the edition with no authors, plus the work and author
                fixtures → author "Andy Weir"
            *   the author URL registered as `.error(.network)` → 1 result,
                with an empty author and `sourceID` still set
            *   the edition URL registered as `.error(.badStatus(404))` →
                `[]`
    *   **`GoogleBooksClientTests`:**
        *   **Search fixture, first result:**
            *   title "Project Hail Mary"
            *   author "Andy Weir"
            *   `isbn` "9780593135204"
            *   `pageCount` > 0
            *   year 2021
            *   `coverURL` starts with `https://`
        *   **ISBN fixture:** 1 result.
        *   **`gb-isbn10-only`:** the ISBN-10 is converted to the
            ISBN-13 `isbn`.
        *   **Empty:** `[]`.
    *   **`LookupServiceTests`:**
        *   **Fallback:**
            *   an Open Library hit → the stub's `calls` has no
                googleapis.com URL
            *   Open Library `.error(.network)` → Google's results
            *   Open Library empty → Google's results
            *   both empty → `isEmpty`
            *   Open Library `.delayed(.seconds(1), then: …)` with
                `providerDeadline: .milliseconds(100)` → Google's results
        *   **ISBN path:** `"978-0-593-13520-4"` → requests go to
            `/isbn/9780593135204.json`, and there's 1 result.
        *   **Covers:** `downloadCover` with `.error(.network)` → nil.
    *   **`BookStatsTests`** (a 320-page book, pace 1.5, started 2026-12-01):
        *   no entries, today 2026-12-01 → position nil, percent nil,
            remaining nil, `dayNumber` 1, estimate nil, `displayParts()` =
            `["day 1"]`
        *   entries 0, 100, 80, 142, today 2026-12-12 → position 142,
            percent 44, remaining 178, `dayNumber` 12, estimate 243, and
            `displayString` = "page 142 · 44% · 178 pages left · day 12 · ≈
            4 h 3 m read (estimate)"
        *   no total → percent and remaining are nil
        *   a chapter book at chapter 7 with no count, today 2026-12-12 →
            `displayString` "chapter 7 · day 12"
        *   a reading ended 2026-12-12, today 2027-01-05 → `dayNumber` 12
        *   a 2nd reading started 2026-12-20 with entries 0, 50, today
            2026-12-20 → position 50, percent 15, estimate 75, day 1. The
            1st reading's entries are ignored.
        *   Edit book lowers the total to 100 at position 142 → remaining 0,
            percent 100
        *   `formatEstimate`:
            *   35 → "≈ 35 m read (estimate)"
            *   250 → "≈ 4 h 10 m read (estimate)"
            *   240 → "≈ 4 h read (estimate)"
            *   0 → nil
    *   **`EntryExitGuardTests`:** each row of the Required progress table,
        plus an unknown kind → `.leave`.
    *   **`NavigatorTests`** (in-memory `Library`, and a fake host that
        records calls):
        *   **Navigating:**
            *   from `.none`, `.book`, or `.add`, `navigate(to:)` changes the
                selection
            *   `navigate(to:)` the current destination does nothing
            *   a blank session entry → it's deleted and the selection
                changes
        *   **Blocking:**
            *   a session entry with text and no progress → `.blocked`,
                `pendingExit` set, `showMainWindow` called once, selection
                unchanged
            *   a second `requestExit` while pending → `.blocked`, and
                `pendingExit.reason` is unchanged
        *   **Resolving the sheet:**
            *   `.saved(142, raisingTotal: false)` → progress saved, then
                the selection changes
            *   `.saved(400, raisingTotal: false)` on 320 pages → returns
                `.progress(.overTotal)`, and `pendingExit` is kept
            *   `.saved(400, raisingTotal: true)` → `pageCount == 400`, and
                the selection changes
            *   `.deleted` → the entry is gone, and the selection changes
            *   `.cancelled` → the selection is unchanged, the entry is
                unchanged, and `pendingExit` is nil
        *   **Commands:**
            *   a `.command` that finishes a book doesn't run while blocked,
                and the book's `endedAt` is nil
            *   it runs after `.saved`
            *   it never runs after `.cancelled`
        *   **Quitting:**
            *   allowed → no `replyToTerminate`
            *   blocked, then `.saved` → `replyToTerminate(true)` once
            *   blocked, then `.cancelled` → `replyToTerminate(false)` once
        *   **`select`:** after the selected entry is deleted, `select` →
            no guard and no crash.
        *   **`newEntry`:** on a finished book → `lastError ==
            .noOpenReading`.
    *   **`CommandParserTests`:**
        *   `"w hail"` → write, "hail"
        *   `"REMEMBER  the  hobbit "` → remember, "the  hobbit"
        *   `""` → nil, with all four candidates
        *   `"x foo"` → nil, with no candidates
        *   `"fin"` → finish, ""
    *   **`BookMatcherTests`:**
        *   `"ham"` → "Hamnet" before "The Hamlet Fire"
        *   `"cafe"` finds "Café"
        *   two prefix matches → the newer activity first
        *   7 matches → 5
        *   empty → the first 5 by activity
    *   **`AddBookFlowTests`** (stub lookup and in-memory library):
        *   **Normal path:**
            *   `start` with the OL search fixture → `.results`, and
                `results.count` matches the fixture's `docs` count (at most
                10)
            *   `pick(results[0])` → `.chooseUnit`
            *   `chooseUnit(.page, nil)` → `.askWrite`, and the book exists
            *   `answerWrite(true)` → `.done(.entry(_))`
            *   `answerWrite(false)` → `.done(.book(id))`
        *   **Duplicates:**
            *   current → `.duplicate(.current)`, then `openExisting` →
                `.done(.book(id))`
            *   finished → `readAgain` → `.done(.entry(_))`, with 2 readings
            *   `.possible` → `addAnyway` → `.chooseUnit`
        *   **Back and cancel:**
            *   `back()` from `.duplicate` after `pick` → `.results`
            *   `back()` from `.duplicate` after `submitManual` →
                `.manualForm`
            *   `openManualForm` → `.manualForm`, then `back()` → `.results`
            *   `cancel()` → `.done(previous)`
        *   **Failures:**
            *   an empty lookup (`isEmpty`) → `.results` with an empty `results`
            *   cover `.error` → the book is saved with `coverImage` nil
            *   `submitManual(title: "  ")` → `error == "Title can't be
                empty."`, and the state is still `.manualForm`

#### Step 4: App shell

##### 22. `project.yml` (Create)

*   **Type / Scope**: XcodeGen spec. `xcodegen generate` creates
    `Remember.xcodeproj`.
*   **Proposed Changes**:
    *   `name: Remember`, with `options.deploymentTarget.macOS: "15.0"`.
    *   **Packages:**
        *   `RememberKit: { path: Packages/RememberKit }`
        *   `KeyboardShortcuts: { url:
            https://github.com/sindresorhus/KeyboardShortcuts, exactVersion:
            <2.x tag> }`
    *   **Target `Remember`:**
        *   `type: application`, `platform: macOS`.
        *   `sources: [Remember]`.
        *   `dependencies`: both packages.
        *   `info`: `path: Remember/Info.plist` (generated), with the
            properties `LSApplicationCategoryType:
            public.app-category.productivity` and `CFBundleDisplayName:
            Remember`.
        *   No entitlements file.
    *   **Build settings:**
        *   `PRODUCT_BUNDLE_IDENTIFIER: com.peds24.remember`
        *   `MARKETING_VERSION: 0.1.0`
        *   `CURRENT_PROJECT_VERSION: 1`
        *   `SWIFT_VERSION: 6.0`
        *   `ENABLE_APP_SANDBOX: NO`
        *   `ENABLE_HARDENED_RUNTIME: NO`
        *   `CODE_SIGN_STYLE: Manual`
        *   `CODE_SIGN_IDENTITY: "-"`
        *   `DEVELOPMENT_TEAM: ""`
        *   `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS:
            YES`
    *   **Scheme:** `Remember`, which builds and runs. RememberKit's tests
        run with `swift test`.

##### 23. `.gitignore` (Modify)

*   **Type / Scope**: Repo config.
*   **Proposed Changes**: Add `Remember.xcodeproj/` and
    `Remember/Info.plist`, because both are generated.

##### 24. `Remember/App/AppServices.swift` (Create)

*   **Type / Scope**: `@MainActor final class`. It creates and owns the
    shared objects.
*   **Proposed Changes**:
    *   **`static func load() -> Result<AppServices, Error>`:**
        *   It calls `ModelContainerFactory.make()`.
        *   On success it builds:
            *   `container`
            *   `library` (`Library(context: container.mainContext)`)
            *   `navigator` (`Navigator(library:)`)
            *   `lookup` (`LookupService()`)
        *   As the last line of `init`, it sets `navigator.host = self`.
    *   **`NavigatorHost`:**
        *   `showMainWindow()` calls `NSApp.activate()`, then
            `openMainWindow?()`. If that's nil, it brings any window whose
            identifier starts with `"main"` to the front.
        *   `replyToTerminate(_ ok:)` calls
            `NSApp.reply(toApplicationShouldTerminate: ok)`.
    *   **Main window access:**
        *   `var openMainWindow: (() -> Void)?` is set by `MenuBarLabel`
            (entry 26).
        *   `var isMainWindowVisible: Bool` checks for a visible window
            whose `identifier?.rawValue` starts with `"main"`.
        *   Assumption: SwiftUI names the `Window(id: "main")` window with
            that prefix. Manual check 11 confirms it.
    *   **Environment:** `EnvironmentValues.services` is a custom
        `@Entry var services: AppServices?`. Views read
        `services.library` and `services.lookup` from it.

##### 25. `Remember/App/AppDelegate.swift` (Create)

*   **Type / Scope**: AppKit lifecycle.
*   **Proposed Changes**:
    *   **`init()`:**
        *   It calls `AppServices.load()` and keeps the result.
        *   `services` is set on success.
        *   This runs before SwiftUI builds any scene.
    *   **`applicationWillFinishLaunching`:**
        1.  `AppFonts.register()`.
        2.  If the load failed, run an `NSAlert`:
            *   message "Remember couldn't open your notes"
            *   informative text: the error, plus `storeURL.path`
            *   buttons "Show in Finder" and "Quit"
        3.  Show in Finder calls `NSWorkspace.shared.activateFileViewerSelecting
            ([storeURL])`.
        4.  Both buttons then call `NSApp.terminate(nil)`. The store file is
            never touched.
    *   **`applicationShouldHandleReopen(_:hasVisibleWindows:)`:** in step 4
        it calls `services.showMainWindow()` and returns `false`. Entry 46
        changes it for step 6.
    *   `applicationShouldTerminateAfterLastWindowClosed` returns `false`.
    *   **`applicationShouldTerminate`:**
        1.  If `services` is nil, return `.terminateNow`.
        2.  Call `try? services.library.save()`.
        3.  If the quit reason (`NSAppleEventManager.shared()
            .currentAppleEvent?.attributeDescriptor(forKeyword:
            kAEQuitReason)?.enumCodeValue`) is any of `kAELogOut`,
            `kAEReallyLogOut`, `kAEShowRestartDialog`, `kAERestart`,
            `kAEShowShutdownDialog`, or `kAEShutDown`, return
            `.terminateNow`.
        4.  Otherwise, `services.navigator.requestExit(for: .quit)`:
            `.allowed` → `.terminateNow`, `.blocked` → `.terminateLater`.
    *   **`applicationWillTerminate`:** `try? services?.library.save()`.

##### 26. `Remember/App/RememberApp.swift` (Create)

*   **Type / Scope**: SwiftUI `App`.
*   **Proposed Changes**:
    *   `@NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate`.
    *   If `appDelegate.services` is nil, the alert is up and every scene
        body is `EmptyView`.
    *   **`Window("Remember", id: "main")`:**
        *   Shows `MainView`.
        *   `.defaultLaunchBehavior(.suppressed)`.
        *   `.modelContainer(services.container)`.
        *   `.environment(services.navigator)`.
        *   `.environment(\.services, services)`.
    *   **`Settings`:** `SettingsView`, with the same environment.
    *   **`MenuBarExtra`:**
        *   `.menuBarExtraStyle(.menu)`.
        *   The label is `MenuBarLabel`: `Image(systemName: "book.closed")`.
            It reads `@Environment(\.openWindow)` and, in `.onAppear`, sets
            `services.openMainWindow = { openWindow(id: "main") }`.
        *   Assumption: the label appears at launch. Manual check 1 confirms
            it, and `showMainWindow` has a fallback if it doesn't.
        *   The items:
            *   `Button("Open Remember") { services.showMainWindow() }`
            *   `Button("Settings…") { NSApp.activate(); openSettings() }`,
                using `@Environment(\.openSettings)`
            *   `Button("Quit") { NSApp.terminate(nil) }`

##### 27. `Remember/App/Shortcuts.swift` (Create)

*   **Type / Scope**: KeyboardShortcuts name.
*   **Proposed Changes**: `KeyboardShortcuts.Name.toggleCommandBar`, with
    the default ⌃⌥R (`.init(.r, modifiers: [.control, .option])`)
    ([decisions](./decisions.md#default-hotkey-is-r)).

##### 28. `Remember/Theme/Font+Literata.swift` (Create)

*   **Type / Scope**: Font registration and helper.
*   **Proposed Changes**:
    *   `enum AppFonts { static func register() }` calls
        `CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)` for
        each `.ttf` in `Bundle.main.urls(forResourcesWithExtension: "ttf",
        subdirectory: nil)`.
    *   `extension Font { static func literata(size: CGFloat) -> Font }`
        uses `.custom("Literata", size:)`.

##### 29. `Remember/Resources/` (Create): `Assets.xcassets`, `Literata[opsz,wght].ttf`, `Literata-Italic[opsz,wght].ttf`, `OFL.txt`

*   **Type / Scope**: Resources, copied flat into `Contents/Resources/`.
*   **Proposed Changes**:
    *   **Color sets** (each with Any and Dark values):

        | Set | Light | Dark |
        | --- | --- | --- |
        | `AccentColor` | `#2F6FEB` | `#F2B33D` |
        | `RememberBackground` | `#FFFFFF` | `#1C1C1E` |
        | `RememberText` | `#1D1D1F` | `#E5E5E7` |
        | `RememberSecondaryText` | `#6E6E73` | `#98989D` |
        | `RememberSidebar` | `#F5F5F7` | `#232325` |
        | `RememberTab` | `#ECECEE` | `#2C2C2E` |
        | `RememberTabSelected` | `#FFFFFF` | `#1C1C1E` |

        These are starting values. The theme pass can change them.
    *   **`AppIcon`:** the macOS AppIcon template's sizes (16-1024 pt at
        1x/2x), each with a white `book.closed` symbol on `#2F6FEB`.
    *   **Font files:** from the latest release on
        github.com/googlefonts/literata when this step is done, with the
        version recorded in DEVLOG. The file names are in this entry's
        heading.

##### 30. `Remember/Settings/SettingsView.swift` (Create)

*   **Type / Scope**: SwiftUI settings.
*   **Proposed Changes**:
    *   `KeyboardShortcuts.Recorder("Command bar:", name: .toggleCommandBar)`.
    *   **Pace:** a stepper over `ReadingPace.range` by `ReadingPace.step`,
        stored in `@AppStorage(ReadingPace.defaultsKey)` with the default
        `ReadingPace.defaultMinutesPerPage`.
    *   **"Open at login":**
        *   A toggle that calls `SMAppService.mainApp.register()` /
            `unregister()`.
        *   It shows the `status` as "Enabled", "Off", or "Needs approval",
            re-read when the view appears.
        *   When the status is `.requiresApproval`, it shows the note "macOS
            needs you to approve this in System Settings." and a button that
            calls `SMAppService.openSystemSettingsLoginItems()`.

##### 31. `Remember/MainWindow/MainView.swift` (Create)

*   **Type / Scope**: SwiftUI root of the main window.
*   **Proposed Changes (step 4 version):**
    *   `NavigationSplitView`, with an empty sidebar and a detail area that
        shows the empty state.
    *   The empty state reads "Press <shortcut> and type add". The shortcut
        comes from `KeyboardShortcuts.getShortcut(for:
        .toggleCommandBar)?.description`.
    *   **The "Where did you stop?" sheet:**
        *   `.sheet(item: Binding(get: { navigator.pendingExit }, set: { _ in
            }))` shows `StoppedAtSheet` (entry 39).
        *   `.interactiveDismissDisabled()`, so the sheet only closes
            through `resolvePendingExit`.
    *   Entry 51 adds the real sidebar, tabs, and detail switch in step 5.

#### Step 5: Main window

##### 32. `Remember/MainWindow/SidebarView.swift` (Create)

*   **Type / Scope**: SwiftUI list.
*   **Proposed Changes**:
    *   `@Query var books: [Book]`, put through
        `LibraryOrdering.currentReads` and `.finished`.
    *   A "Reading" section, then a collapsed "Finished" section. Books whose
        latest reading is stopped get a "Stopped" label.
    *   Each book expands to its entries, newest first, each showing the date
        and the first line of the body.
    *   Rows call `navigator.navigate(to: .book(id))` or `.entry(id)`.

##### 33. `Remember/MainWindow/BinderTabsView.swift` (Create)

*   **Type / Scope**: Custom SwiftUI view.
*   **Proposed Changes**:
    *   `@Query` books, through `LibraryOrdering.currentReads`.
    *   One tab per book. The selected tab uses `RememberTabSelected`, and
        the others use `RememberTab`.
    *   The row scrolls sideways when the tabs are wider than the detail
        area.
    *   Clicking a tab calls `navigate(to: .book(id))`.

##### 34. `Remember/MainWindow/BookOverviewView.swift` (Create)

*   **Type / Scope**: SwiftUI view.
*   **Proposed Changes**:
    *   `init(id:)` builds `_books = Query(filter: #Predicate { $0.id == id
        })`.
    *   **Header:** cover, title, author, and `StatsBarView` for the open
        reading, or the latest one if the book is finished.
    *   **Entry rows:** `allEntriesByDate` reversed, showing the date, kind,
        "Stopped at" value, and first line. They're grouped under "1st read"
        / "2nd read" headers when there's more than one reading. A row calls
        `navigate(to: .entry(id))`.
    *   **Current read:**
        *   "New entry" calls `navigator.newEntry(in:)`.
        *   "Finish" calls `library.finish`, then `navigator.select(
            .entry(review.id))`.
        *   "Stop reading", after a confirm, calls `library.stopReading`.
    *   **Finished book:**
        *   Each reading's dates, rating, and "Finished" or "Stopped".
        *   "Read again" calls `readAgain`, then `startEntry`, then
            `select(.entry)`.
        *   "Undo finish" (or "Undo stop") calls `undoFinish`.
    *   **Always:**
        *   "Edit book" opens `EditBookSheet`.
        *   "Delete book" asks "Delete <title> and its <n> entries?", then
            calls `library.deleteBook` and `navigator.select(.none)`.
    *   Errors from these actions show inline under the buttons.

##### 35. `Remember/MainWindow/EditBookSheet.swift` (Create)

*   **Type / Scope**: SwiftUI sheet.
*   **Proposed Changes**:
    *   Fields: title, author, page count, chapter count, and pages or
        chapters.
    *   The unit picker is disabled when `book.hasProgress`, with
        `LibraryError.unitLocked`'s message shown below it.
    *   Save calls `library.updateBook` and shows errors inline.

##### 36. `Remember/MainWindow/EntryDetailView.swift` (Create)

*   **Type / Scope**: SwiftUI view.
*   **Proposed Changes**:
    *   `init(id:)` builds the `@Query` by ID.
    *   **Header:** date and kind, plus "2nd read" when the ordinal is above
        1.
    *   `EntryEditor` (entry 41) is bound to `entry.body`. This is the one
        data change that doesn't go through `Library`.
    *   `ReviewRatingView` shows for reviews.
    *   `EntryFooterView` and `StatsBarView` sit below, with stats for the
        entry's reading.

##### 37. `Remember/MainWindow/EntryFooterView.swift` (Create)

*   **Comics:** [C22](./comics.md#c22-remembermainwindow-modify-entryfooterviewswift-stoppedatsheetswift-entrydetailviewswift) replaces back/forward below. They step through `book.navigableEntries`, so they skip marks.

*   **Type / Scope**: SwiftUI view.
*   **Proposed Changes**:
    *   **"Stopped at <unit>" field:** hidden on reviews.
        *   Submitting a whole number calls `library.setProgress`.
        *   Submitting an empty field changes nothing.
        *   On `.overTotal`, it shows the message and a "Change to <n>
            <unit>" button, which calls `setProgress(raisingTotal: true)`.
        *   Other errors show inline in `RememberSecondaryText`.
        *   On a session entry with no progress, the field has a 2 pt
            `AccentColor` border.
    *   **Back/forward** use `allEntriesByDate` with `navigator.navigate`,
        and are disabled at either end.
    *   **"New entry"** (current reads only) calls `navigator.newEntry(in:)`
        and shows `lastError` if it's set.
    *   **"Delete entry"** asks "Delete this entry?", then calls
        `library.delete` and `navigator.select(.book(bookID))`.

##### 38. `Remember/MainWindow/StatsBarView.swift` (Create)

*   **Type / Scope**: SwiftUI view.
*   **Proposed Changes**: Shows `BookStats.make(...).displayString` in
    `RememberSecondaryText`, with the pace from
    `@AppStorage(ReadingPace.defaultsKey)` (default
    `ReadingPace.defaultMinutesPerPage`).

##### 39. `Remember/MainWindow/StoppedAtSheet.swift` (Create)

*   **Type / Scope**: SwiftUI sheet.
*   **Proposed Changes**:
    *   "Where did you stop?" with a number field.
    *   **"Save"** is the default action, and stays disabled until the
        field holds a whole number. It calls
        `resolvePendingExit(.saved(n, raisingTotal: false))`.
        *   On `.overTotal`, it shows the message and a "Change to <n>
            <unit>" button, which calls `.saved(n, raisingTotal: true)`.
        *   Other errors show inline.
    *   **"Delete entry"** calls `.deleted`.
    *   **"Cancel"** (`.keyboardShortcut(.cancelAction)`, so Esc works)
        calls `.cancelled`.

##### 40. `Remember/MainWindow/` (Create): `ReviewRatingView.swift`, `AddBookView.swift`

*   **Type / Scope**: SwiftUI views.
*   **Proposed Changes**:
    *   **`ReviewRatingView`:**
        *   Five stars. Clicking the current rating clears it.
        *   It calls `library.setRating`.
    *   **`AddBookView(query:)`:**
        *   `MainView` gives it `.id(query)`.
        *   It holds `@State var flow: AddBookFlow?`, built in `.task(id:
            query)` from the environment's `services`, with
            `previous: navigator.previousSelection`. Then it calls
            `flow.start()`.
        *   `Navigator` records `previousSelection` whenever the selection
            becomes `.add`.
        *   It renders each state inline, with no alerts:
            *   `.searching`: a spinner and "Cancel".
            *   `.results`: rows, then "Add by hand".
            *   `.manualForm`: title, author, page count, and Save (disabled
                while the title is blank).
            *   `.duplicate`: the message and buttons from Duplicates, plus
                "Back".
            *   `.chooseUnit`: a segmented pages/chapters control, an
                optional chapter count, "Add", and "Back".
            *   `.saving`: a spinner.
            *   `.askWrite`: Yes / Not now.
            *   `.done(d)`: `navigator.select(d)`.
        *   `.onExitCommand` (Esc) calls `flow.cancel()`.

##### 41. `Remember/Editor/EntryEditor.swift` (Create)

*   **Type / Scope**: SwiftUI view, a placeholder until the editor design.
*   **Proposed Changes**:
    *   `EntryEditor(text: Binding<String>, prompt: String?)`.
    *   A `TextEditor` with `.font(.literata(size: 17))` and
        `.lineSpacing(8)`, at most 680 pt wide and centered.
    *   While the text is empty, the prompt shows as an overlay in
        `RememberSecondaryText`.
    *   The placeholder prompts are "What happened? Who showed up?" and "How
        was it overall?".

##### 51. `Remember/MainWindow/MainView.swift` and `Remember/App/RememberApp.swift` (Modify, step 5)

*   **Type / Scope**: Finishing the main window, and a debug menu.
*   **Proposed Changes**:
    *   **`MainView`:**
        *   The sidebar becomes `SidebarView`.
        *   `BinderTabsView` goes above the detail.
        *   The detail switches on `navigator.selection`:
            *   `.none` → the empty state
            *   `.book` → `BookOverviewView`
            *   `.entry` → `EntryDetailView`
            *   `.add(q)` → `AddBookView(query: q).id(q)`
    *   **`RememberApp`** gets a `CommandMenu("Debug")` wrapped in `#if
        DEBUG`, with these items:
        *   "Add Book…" → `navigator.navigate(to: .add(query: "project hail
            mary"))`
        *   "Add Sample Book" → `library.addBook` with "Test Book", 320
            pages, then `navigate(to: .book(id))`
        *   "Write in Selected Book" → `navigator.newEntry(in:
            selectedBook)`
    *   Entry 46 removes this menu in step 6.

#### Step 6: Command bar

##### 42. `Remember/CommandBar/CommandPanel.swift` (Create)

*   **Type / Scope**: `NSPanel` subclass.
*   **Proposed Changes**:
    *   `init` uses `styleMask: [.borderless, .nonactivatingPanel]`.
    *   `override var canBecomeKey: Bool { true }`.
    *   `isFloatingPanel = true`, `level = .floating`, and
        `hidesOnDeactivate = false`.
    *   `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`.
    *   600 pt wide, centered horizontally, in the top third of the screen
        that contains the mouse pointer.
    *   `override func resignKey()` and `cancelOperation(_:)` both hide it.

##### 43. `Remember/CommandBar/CommandPanelController.swift` (Create)

*   **Type / Scope**: Owns the panel.
*   **Proposed Changes**:
    *   `init(services: AppServices)`, holding `unowned let services`.
    *   The panel is created lazily on the first `show()`. It hosts
        `CommandBarView()` with `.environment(\.services, services)` and
        `.environment(services.navigator)` in an `NSHostingView`.
    *   `show()` clears the text, makes the panel key, and focuses the field
        (`@FocusState` in the view).
    *   `hide()` and `toggle()`.

##### 44. `Remember/CommandBar/CommandBarView.swift` (Create)

*   **Type / Scope**: SwiftUI view.
*   **Proposed Changes**:
    *   A text field in Literata, with up to 5 suggestion rows under it.
    *   **The suggestions:**
        *   verb candidates while `verb` is nil
        *   `BookMatcher` results over `library.currentReads()` for
            `write`/`finish`, or `allBooks()` for `remember`
        *   nothing for `add`
    *   **No-match row:** "No current read matches '<query>'"
        (`write`/`finish`) or "No book matches '<query>'" (`remember`).
        Choosing it runs `add <query>`.
    *   **Keys:**
        *   ↑/↓ (`.onKeyPress`) moves the highlight.
        *   Return (`.onSubmit`) fills in the highlighted verb, or runs the
            command with the highlighted book.
        *   Return does nothing for:
            *   `finish` with an empty query
            *   `add` with an empty query
            *   `write`, `remember`, or `finish` with no rows

##### 45. `Remember/CommandBar/CommandRunner.swift` (Create)

*   **Comics:** [C26](./comics.md#c26-remembercommandbarcommandrunnerswift-and-commandbarviewswift-modify-created-in-v1-core-step-6) replaces `run`'s signature and `remember` below. `run` returns a `CommandOutcome`, `mark` stays in the bar, and `remember` opens the newest of `book.navigableEntries`.

*   **Type / Scope**: `@MainActor final class`.
*   **Proposed Changes**: `init(services: AppServices)`, holding `unowned
    let services`.
    *   `run(_ c: ParsedCommand, book: Book?)`:
        1.  Hide the panel.
        2.  `services.showMainWindow()`.
        3.  `navigator.requestExit(for: .command { ... })`.

        The actions:

        | Command | Action inside `.command` |
        | --- | --- |
        | `add q` | `select(.add(query: q))` |
        | `write b` | `startEntry`, then `select(.entry)` |
        | `remember b` | `select(.entry(newest))`, or `.book(id)` with no entries |
        | `finish b` | `library.finish`, then `select(.entry(review))` |
    *   A `LibraryError` thrown inside the closure is put in
        `navigator.lastError`, which `MainView` shows as a banner at the top
        of the detail area until the selection changes.

##### 46. `Remember/App/` (Modify, step 6): `AppServices.swift`, `AppDelegate.swift`, `RememberApp.swift`

*   **Type / Scope**: Turning on the command bar.
*   **Proposed Changes**:
    *   **`AppServices`:** add `commandRunner` and `panelController`, built
        at the end of `init` with `self`.
    *   **`AppDelegate.applicationDidFinishLaunching`:**
        1.  As the first line, read `launchedAtLogin =
            (NSAppleEventManager.shared().currentAppleEvent?
            .paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue ==
            keyAELaunchedAsLogInItem)`.
        2.  Log it once with `os_log` (checked in check 17).
        3.  Register `KeyboardShortcuts.onKeyUp(for: .toggleCommandBar) {
            services.panelController.toggle() }`.
        4.  If `!launchedAtLogin`, call `panelController.show()`.

        If the Apple event is nil on some macOS version, the bar shows at
        login. That's accepted.
    *   **`applicationShouldHandleReopen`:** if `isMainWindowVisible`, call
        `NSApp.activate()`. Otherwise call `panelController.show()`. It
        returns `false`.
    *   **`RememberApp`:** remove the `#if DEBUG` "Debug" menu (entry 51).

#### Step 7: Docs

##### 47. `README.md` (Modify)

*   **Type / Scope**: User-facing doc.
*   **Proposed Changes**:
    *   **"Building from source":**
        1.  `brew install xcodegen`
        2.  `xcodegen generate`
        3.  Open `Remember.xcodeproj` in Xcode 27 or later and run, or use
            `xcodebuild -project Remember.xcodeproj -scheme Remember build`.
    *   **First open:** System Settings → Privacy & Security → "Open
        Anyway".
    *   **Hotkey:** ⌃⌥R by default, changeable in Settings.
    *   **Data:** `~/Library/Application Support/Remember/`, backed up by
        Time Machine.
    *   **"What it does":**
        *   The editor line says notes are written in markdown, and that
            formatting as you type (with the symbols hidden) comes with the
            editor work.
        *   The status badge changes from "early design" to "in
            development".

##### 48. `CONTRIBUTING.md` (Modify)

*   **Type / Scope**: Contributor doc.
*   **Proposed Changes**:
    *   **"Pull requests" step 3:** name `xcodegen generate`, `swift test
        --package-path Packages/RememberKit`, and the `xcodebuild` build.
        Say that `project.yml` is the file to edit, not the Xcode project.
    *   **"Code style":**
        *   `Library` makes every data change except typing in an entry
            body.
        *   Models stay CloudKit-compatible: no unique attributes, a default
            on every attribute, and optional relationships with inverses.

##### 49. `DEVLOG.md` (Modify)

*   **Type / Scope**: Session log.
*   **Proposed Changes**: One entry per build session, matching the style
    of the existing entries (first person, plain). The first entry covers
    step 1.

##### 50. `docs/design/decisions.md` (Modify)

*   **Type / Scope**: Decision log.
*   **Proposed Changes**: Any new call made during the build goes here,
    dated, and "Still open" is kept current.

### Verification Plan

*   **Compilation/Build:** `xcodegen generate && xcodebuild -project
    Remember.xcodeproj -scheme Remember -destination 'platform=macOS'
    build`, with no warnings in Swift 6 mode.
*   **Unit Tests:** `swift test --package-path Packages/RememberKit`.
    *   Every case in entry 21 passes.
    *   No network: the API tests use the stub and fixtures.
*   **iOS check for the package:** `cd Packages/RememberKit && xcodebuild
    -scheme RememberKit -destination 'generic/platform=iOS' build` passes.
    This confirms RememberKit compiles for iOS (Goal 10).
*   **Static Analysis:** `xcodebuild -project Remember.xcodeproj -scheme
    Remember -destination 'platform=macOS' analyze`, with no issues.
*   **Test Coverage Requirement:** every public method (not computed
    properties) has at least one case in entry 21, in these types:
    *   `Library`
    *   `LibraryOrdering`
    *   `BookStats`
    *   `EntryExitGuard`
    *   `Navigator`
    *   `ProgressValidator`
    *   `CommandParser`
    *   `BookMatcher`
    *   `ISBN`
    *   the two clients
    *   `LookupService`
    *   `AddBookFlow`

    The SwiftUI and AppKit views are checked by hand.
*   **Manual checks** (run the built app and record the results in DEVLOG).
    The step that first runs each check is shown in brackets.
    1.  **CUJ 1 [6]:**
        *   From Safari, press ⌃⌥R and type `add project hail mary`.
        *   Remember comes to the front on the add screen with results.
        *   Pick the first one and keep pages, and a tab with that title
            appears.
        *   This also confirms that the menu bar label set
            `openMainWindow`.
    2.  **ISBN [6]:** `add 9780593135204` gives exactly one result titled
        "Project Hail Mary".
    3.  **Add by hand [5]:**
        *   Debug → Add Book…, then "Add by hand".
        *   Saving "Test Book" with 200 pages adds a tab with no cover.
    4.  **Required progress [5]:**
        *   Setup: Debug → Add Sample Book twice ("Test Book", 320 pages
            each).
        *   Debug → Write in Selected Book, type text, then click the other
            tab. The "Where did you stop?" sheet appears and the tab doesn't
            change.
        *   Enter 142. The stats bar starts with "page 142 · 44%".
    5.  **Blank entry [5]:** Debug → Write in Selected Book, then click the
        other tab without typing. No sheet appears, and the entry isn't in
        the sidebar.
    6.  **Quitting and commands [6]:**
        *   With a typed entry that has no progress, ⌘Q shows the sheet.
            Cancel: the app stays open on the entry. ⌘Q again, then Save:
            the app quits.
        *   Running `finish <same book>` in the same state shows the sheet
            first. The book is still under Reading until Save.
    7.  **CUJ 3 [6]:**
        *   `remember test` opens the newest entry, and back/forward step
            through older ones.
        *   Clicking the tab shows the overview with every entry, and
            clicking a row opens it.
        *   `remember` on a book with no entries opens its overview.
    8.  **CUJ 4 and 7 [6]:**
        *   `finish test`, then rate 4. The book moves under Finished with
            4 stars.
        *   "Read again" adds the tab back, and its stats bar reads "day 1".
        *   The old entries are under "1st read".
    9.  **CUJ 5 [6]:** quit, turn Wi-Fi off, and reopen. Every book, entry,
        stopping point, rating, and cover is still there.
    10. **Closing the window [6]:** close the main window. ⌃⌥R still opens
        the bar, and "Open Remember" brings the window back on the same
        entry.
    11. **Launching [6]:**
        *   Launch from Finder. Only the command bar appears.
        *   Esc, then click the Dock icon. The bar appears, and the main
            window doesn't.
        *   This also confirms the `"main"` window identifier prefix.
    12. **Hotkey [6]:** change it in Settings to ⌃⌥M and restart. ⌃⌥M opens
        the bar and ⌃⌥R doesn't.
    13. **Appearance [5]:** in light and in dark appearance:
        *   the editor background, text, and accent match entry 29's table
            (check with Digital Color Meter)
        *   the font panel shows Literata in the editor
    14. **Totals and editing [5]:**
        *   Setup: Debug → Add Sample Book (320 pages).
        *   Entering 400 offers "Change to 400 pages", and accepting it
            makes the stats show 100%.
        *   Edit book to 500 pages, and the stats bar shows "80%".
        *   The unit picker is disabled once a stopping point exists.
    15. **Undo, stop, finish, and delete [5]:**
        *   "Finish" on the overview moves the book under Finished, and
            "Undo finish" puts it back under Reading.
        *   "Stop reading" puts it under Finished labeled "Stopped".
        *   Delete entry asks first, then shows the overview without that
            entry.
        *   Delete book asks first, then shows the empty state, with the
            book gone from the sidebar and tabs.
    16. **Data location [4]:**
        *   Run, quit, change any line of code, rebuild, and run. No "access
            data from other apps" prompt appears.
        *   `~/Library/Application Support/Remember/Remember.store` exists.
        *   From step 5 on, repeat with a sample book added, and it's still
            there.
    17. **Launch at login [6]:**
        *   Turn on "Open at login", log out, and log back in. Neither the
            main window nor the bar appears, the hotkey works, and the
            `os_log` line shows `launchedAtLogin = true`.
        *   After installing a rebuilt copy, Settings shows "Enabled", or
            "Needs approval" with its button.
    18. **Broken store [4]:**
        *   Quit, then copy `Remember.store` aside and replace it with a text
            file.
        *   Launching shows "Remember couldn't open your notes" with the
            path. Show in Finder selects the file, and the app quits.
        *   The text file is unchanged.
        *   Restore the copy afterward.

--------------------------------------------------------------------------------

*Drafted with EGM*
