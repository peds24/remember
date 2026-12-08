# Better comic lookups: GCD for ISBNs, smarter search

Status: built, 2026-12-08. Builds on [comics](./comics.md) and
[scan-and-add](./scan-and-add.md). Research: a comparison of comic
databases, summarized under Approaches.

## Why

Two things I want from comic lookups: finding a trade (a collected edition)
by its ISBN, and a search that still finds the series when I type part of
the name or make a typo. Metron stays: it's the best source for barcodes,
issue lists with dates, and covers.

## Goals

*   An ISBN lookup also asks the Grand Comics Database (GCD), so comic
    trades are found with their real title, date, and what they collect.
*   A series search finds "absolute batmn" and "abs batman", with the closest
    match first.
*   A comic scan whose add-on didn't read still finds the issue, by the 12
    digits alone.

## Non-goals

*   Linking a trade to the series it collects (marking #1-4 read on that
    series). That stays on "Still open".
*   Replacing Metron, or using GCD for series, issue lists, or barcodes.
*   A GCD login. The free anonymous limit is enough for adding books.
*   Comic Vine or VerseDB.
*   Saving new fields on a book. "Collects #1-4" shows on the result only.

## Anti-goals

*   A novel's ISBN lookup getting noticeably slower or worse because of GCD.
*   Search sending so many Metron requests that I hit its limit (20 a
    minute) in normal use.

## Approaches

### Which databases (from the research)

*   **Keep Metron, add GCD for ISBNs, search smarts in the app.** Picked.
*   **Comic Vine** for search: needs my own key, non-commercial only, no
    ISBN or barcode lookup, and still no typo matching. Rejected.
*   **VerseDB**, which has everything on paper: new, non-commercial without
    paying, and wants a credit on every screen that shows its data. Rejected
    for now.
*   No database does typo-tolerant search, so that part is ours either way.

### When GCD is asked

*   **For every ISBN, alongside Open Library.** Picked. Both run at once, so
    a novel costs nothing extra in time, just one GCD miss.
*   **Only when Open Library and Google find nothing.** Rejected: trades
    Open Library half-knows (wrong title, no date) would never reach GCD.

### Search

*   **Looser queries to Metron, ranked in the app.** Picked.
*   **A second database for search.** Rejected, see above.

## How it works

### 1. ISBN lookups

*   **Hyphens.** GCD matches an ISBN only as it's stored, with hyphens
    (`978-1-79950-117-6`); the bare 13 digits find nothing, and its barcode
    field has the price add-on on the end. So RememberKit hyphenates the ISBN
    itself, from the ISBN agency's range table (`RangeMessage.xml`, free to
    use), bundled as a small JSON resource. An ISBN the table can't place
    skips GCD.
*   **The request:** `GET https://www.comics.org/api/v2/issues/?isbn=<hyphenated>&format=json`,
    no login, with the app's usual User-Agent. Under the normal provider
    deadline. GCD matches the stored text exactly. The official hyphens come
    first; if they miss, one more try with the publisher part one digit
    longer, because some publishers print it that way (DC's
    `978-1-79950-117-6`, where the table says `978-1-7995-0117-6`). So a miss
    costs 2 of the 30 an hour (my call, changed while building). A trade
    stored without hyphens or as ISBN-10 is still missed. If several issues come
    back, the first one is used.
*   **Running it:** GCD and Open Library are asked at the same time. Once
    the book sources are back, GCD gets at most 1 more second (changed while
    building, after review: otherwise a slow comics.org slowed every novel). Google
    is asked as today (when Open Library errors or finds nothing, and for a
    missing cover).
*   **Merging, when GCD finds it:**
    *   one result, marked as a comic
    *   title: GCD's series name, then " Vol. N" when the issue has a real
        number (anything but "[nn]"), then ": <title>" when the issue has a
        title (my call: otherwise Vol. 1 and Vol. 2 of a trade series get the
        same name, and the second looks like a duplicate)
    *   date: GCD's on-sale date (its year)
    *   ~~publisher: GCD's indicia publisher~~ Not kept: a book has no
        publisher field, and this change adds no saved fields.
    *   author, page count, and cover: from Open Library or Google for the
        same ISBN when they have them (GCD has no writers on the issue list,
        often no page count, and patchy covers)
    *   "Collects …": the first sentence of GCD's notes when it starts with
        "Collects", shown under the result
    *   the "Comic (collected edition)" choice is already on
    *   source and ID: Open Library's or Google's, when either knows the ISBN,
        so duplicate checks work as today. Only when GCD alone finds it, a new
        source `gcd` with the GCD issue ID (my call).
*   **When GCD finds nothing, is down, or is over its limit:** today's
    lookup, unchanged. GCD's limit (30 an hour per IP without a login) isn't
    shown to me; it just means no GCD extras for a while.
*   **Credit:** GCD's data is CC BY-SA. The README and the About window
    (through a `Credits.rtf`, since the About window is the standard one) say
    "Comic details from the Grand Comics Database (comics.org)".

### 2. Series search

*   **Looser queries.** Metron's series search already matches each word
    anywhere in the name ("abs batman" finds "Absolute Batman"), so only a
    typo needs more. For a title search, Metron is asked, one after another,
    stopping once there are 10 or more series, and never more than 3
    requests per search (my calls):
    1.  what I typed
    2.  with more than one word: all words but the last. With one word: its
        first 4 letters.
    3.  with more than one word: all words but the first.
*   Dropping a word instead of searching one common word ("superman")
    matters: Metron returns 100 series a page in alphabetical order, so a
    common word alone can miss the series. Only the first page of each query
    is used.
*   **Ranking.** All series found are put in order by how close their name
    is to what I typed, using both:
    *   word overlap: how many of my words match a word in the name, where a
        word matches if it's equal, a prefix (at least 3 letters), or 1 typo
        away (2 for words of 7 letters or more)
    *   closeness of the whole name, as an edit distance
*   Words run together count as a match too ("spiderman" for
    "Spider-Man").
*   Names are compared lowercased, without accents, punctuation, a leading
    "the", or a "(2024)"-style year.
*   Series that match none of my words at all are dropped. At most 10 are
    shown.
*   **The bar** uses the same search for `add <title>`, so it gets the same
    results.

### 3. A comic with no add-on

*   On the scanner's confirm card, when the add-on is empty after the
    3-second wait, the card looks up the 12 digits with Metron's
    `upc_starts_with`. Typing 12 digits after `add` in the bar does the same
    (my call: today that finds nothing).
*   Metron lists a run oldest first, 100 a page, so the app reads page 1
    and, for a longer run, the last page (never more than 2 requests), sorts
    by store date, and shows the newest 10 in the card's "several" list (my
    calls; corrected after review, which found the order in Metron's code). Picking one adds it, as today.
*   The rows use the list's own data (series, number, date, cover), with no
    writers: fetching each issue's details would be 10 more requests, half
    of Metron's minute. The series' publisher is filled in when it's added,
    as today.
*   Typing the 5 digits and pressing Return still looks up the exact issue.

## Parts

### RememberKit

*   `ISBNHyphenator` (new, `Lookup/`): hyphenates an ISBN-13 from the
    bundled range table. Tests: a DC trade (`9781799501176` →
    `978-1-79950-117-6`), a 979 ISBN, and one outside every range (nil).
*   `GCDClient` (new, `Lookup/`): `lookup(isbn13:) -> GCDIssue?`, with the
    series name, title, on-sale date, publisher, notes, and cover URL. Tests
    use recorded fixtures (one hit, one miss, a 429).
*   `LookupService`: runs GCD next to Open Library for an ISBN, and merges
    as above. Tests: a trade found by both, by GCD only, by Open Library
    only, GCD down (unchanged result), and a novel (GCD misses, result
    unchanged).
*   `BookCandidate`: gains `collects: String?` and `isComic: Bool`.
*   `BookSource`: gains `gcd`. Stored as text, so no schema change.
*   `SeriesSearch` (new, `Comics/`): the queries to send, and the ranking.
    Pure functions, unit tested with names like "Absolute Batman",
    "Batman", "Absolute Superman", "Batman/Superman", and queries like
    "absolute batmn", "abs batman", "the absolute batman".
*   `MetronClient`: `issues(upcPrefix:)` using `upc_starts_with` (up to 2
    pages, list data only), and the series search runs `SeriesSearch`'s
    queries. `series(name:)` no longer cuts to 10 before ranking. Tests with recorded
    fixtures, and a check that no search sends more than 3 requests.
*   `ComicConfirmModel`: with no add-on, looks up the 12 digits (sorted,
    at most 10).

### App

*   `AddBookView`: the "Collects …" line on a result, and the comic choice
    turned on for a GCD hit.
*   About window and README: the GCD credit.

## Testing

*   Unit tests as listed, with recorded GCD and Metron fixtures. A GCD
    fixture is recorded with no login, so there's nothing secret in it;
    `FixtureSecretsTests` still checks.
*   Live checks (opt-in, like `MetronChecks`): `add 9781799501176` finds the
    Gargoyle of Gotham deluxe edition with "Collects …"; `add absolute batmn`
    lists Absolute Batman first.
*   By hand: scan a comic while covering its add-on, and pick the issue from
    the list.

## Left to the builder

*   The exact scoring weights, within the rules above, tuned on the test
    names.
*   How the range table is turned into JSON (a small script, kept in the
    repo, and noted in the scripts dictionary).
