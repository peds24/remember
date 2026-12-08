# Where you left off

Status: built, 2026-12-08. Direction C from the UX mockups
(`docs/design/mockups/ux-directions.html`), picked by Pedro over "Paper"
(writing first) and "Shelf" (covers first).

## Why

The whole point of Remember is not forgetting what happened between
reading sessions. Today, the main window with nothing open says "Press ⌃⌥R
and type add", and an empty command bar lists commands. Both could be
catching me up instead.

## Goals

*   The main window with nothing open shows "Where you left off": every book
    I'm reading, with my last line, where I stopped, and one button to keep
    going.
*   The command bar, before I type anything, shows the same list, so ⌃⌥R
    alone catches me up.

## Non-goals

*   No change to the sidebar, tabs, book pages, or the editor.
*   Finished and stopped books aren't on it.
*   No new saved data. Everything comes from entries and marks I already
    have.

## Anti-goals

*   It must not get slower to start writing. The button on each card is one
    click to a new entry, the same as today's "New entry".
*   It must not turn into a dashboard (streaks, goals, charts).

## The page (main window, nothing open)

*   Title: "Where you left off", in Literata.
*   One card per current read, most recently active first (today's sidebar
    order). Each card has:
    *   the cover (or the placeholder)
    *   the title, and for a series a pill when the next issue is out
        ("#16 is out"), or comes out within 7 days ("#16 comes out Friday")
    *   the first line of my latest entry (not a mark), in Literata, in
        quotes. With no entries: "No entries yet".
    *   a small line: where I stopped and when ("p. 212 · Tuesday", "#15 · 2
        days ago"). With a mark newer than my last entry, the mark's place
        counts ("Read #16 · today").
    *   one button:
        *   a series whose next issue is out: "Read #16" (a new entry, with
            #16 already suggested, as `write` does today)
        *   a book or series with entries: "Continue" (a new entry)
        *   no entries and no marks: "Start" (a new entry)
*   Clicking the card anywhere but the button opens the book's page.
*   **Nothing being read:** the page says "Nothing on the go" and offers
    "＋ Add a book" (my call: today's "Press ⌃⌥R and type add" line moves
    under it, smaller).
*   **Many books:** the page scrolls. No limit.

## Getting back to it (decided 2026-12-08)

*   A "Where you left off" row at the top of the sidebar, above Reading,
    bold while the page is showing.
*   ⌘0, as "Where You Left Off" in the View menu.
*   Both go through the exit guard like any other move away from an entry.

## The command bar, before I type

*   With the field empty, the list under it shows my current reads, the
    same order, up to 5 rows: cover, title, and the small "where and when"
    line (with "#16 is out" for a series).
*   ↑/↓ move, Return runs `remember <book>`: the window opens on my latest
    entry (my call: the bar is for catching up, and `write` is one word
    away).
*   As soon as I type, it's today's behavior: commands, then books.
*   With nothing being read, it shows today's command list.

## Parts

### RememberKit

*   `PickUp` (new, `Entries/PickUp.swift`): builds the cards from books.
    *   `PickUp.Card`: book ID, title, cover data, `lastLine: String?`,
        `whereAndWhen: String?`, `pill: String?`, and
        `action: .readNext(label) | .continue | .start`.
    *   `PickUp.cards(for books: [Book], today: Date, calendar: Calendar)
        -> [Card]`, using `LibraryOrdering.currentReads`,
        `DisplayText.firstLine`, `DisplayText.stoppedAt`, the mark line, and
        `NextIssueCheck`.
    *   Relative days: "today", "yesterday", the weekday within 6 days, then
        "Dec 2" (my call).
    *   Tests: a book with entries, a book with only a mark, a new book, a
        series with the next issue out, coming out in 3 days, and in 30 days
        (no pill), the order, and finished books left out.
*   `CommandSuggestions`: an empty query with no verb gives `.book` rows for
    current reads (up to 5), whose choice is `.run(.remember, book)`.
    Tests: empty with books, empty with none, and one letter typed gives
    today's verb rows.

### App

*   `PickUpView` (new, `MainWindow/`) replaces `EmptyStateView`.
*   `CommandBarView`: the book rows show the "where and when" line and the
    cover when the query is empty.
*   UI tests: the page with a sample book (Continue opens a new entry, the
    card opens the book), and the bar's empty list (Return opens the latest
    entry).

## Left to the builder

*   The exact card spacing and the pill colors, within the mockup.
