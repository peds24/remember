# Comics: notes before the design draft

Input for `/egm:egm-draft`. It covers what Longbox does, what Remember already
has, and the calls that are still open. It isn't a design.

## What Pedro decided (2026-12-04)

*   Comics build on [Longbox](https://github.com/peds24/longbox), the tracker
    that has worked best.
*   **Single issues** are found by their barcode: the 12-digit UPC plus the
    5-digit add-on that sits next to it.
*   **Collected editions** have an ISBN and go through Google Books and Open
    Library.
*   There's a **Google Books API key** to use.
*   **Comics are in v1**, folded in before the first release. No schema V2.
*   **A tab is the series.** Each issue Pedro writes about gets its own
    entry. Reading an issue without writing still moves the stopping point
    forward to the newest issue read, with no entry.

## How Longbox does it

Longbox is an Expo / React Native app. The comic lookup code is in
`src/services/comics/`.

*   **Routing a code** (`barcode.ts`):
    *   A code matching `97[89]` plus 10 digits is an ISBN. It's a collected
        edition: Open Library first, then Google Books.
    *   Anything else is a UPC. It goes to Metron
        (`GET https://metron.cloud/api/issue/?upc=<code>`). If Metron has
        nothing, the code is tried as an ISBN anyway.
    *   The UPC and the add-on are joined into one 17-digit string before
        the lookup. Manual entry has a separate field for the add-on.
*   **Metron** (`metron.ts`):
    *   Uses HTTP Basic auth with a free account's username and password.
    *   An issue gives: series (id, name, volume, year began), number (free
        text: "1", "1.1", "Annual 1"), cover image, store date, cover date,
        credits, UPC, ISBN, and a description.
    *   The author is the credited writers, or everyone credited if no
        writer is listed.
    *   The title is shown as `<series> #<number>`.
    *   Series search is `/series/?name=`, and a series' issues come from
        `/series/<id>/issue_list/`.
*   **Next issue** (`next-issue.ts`, `issue-number.ts`): sorts the series'
    issues by the number's leading digits, finds the current issue, and
    offers the one after it. Numbers with no digits sort last.
*   **Data** (`types/comic.ts`): one record per comic, with a type
    (`issue` / `tpb`), a status (backlog / reading / read), series title,
    issue number, Metron series and issue IDs, ISBN, and the scanned code.
*   **Keys:** Metron login and the optional Google key come from `.env` at
    build time. Longbox's README notes that they end up readable inside the
    built app.

## What Remember has now

*   **Data:** `Book` → `Reading` → `Entry`. An entry's stopping point is two
    plain fields, `progressUnit` (a string) and `progressValue` (an `Int`).
    Unknown units are kept as they are.
    *   Issue numbers aren't always whole numbers ("1.1", "Annual 1"), so
        `progressValue: Int` doesn't fit them all.
*   **Planned already:** v1-core's Future Improvements has "an `issue` unit
    and an optional volume field on `Entry`, added in `RememberSchemaV2`".
    decisions.md says a collected edition needs one more optional field for
    the volume.
*   **Lookup (build step 2):**
    *   `BookLookupService` uses Open Library first, then Google Books, and
        sends every request through one `HTTPClient`.
    *   A Metron client would fit the same pattern, with the same stub and
        fixture tests.
    *   Google requests today send no key. On 2026-12-04 the shared quota
        answered 429 to every request.
*   **Duplicates:** a hard match is the same ISBN, or the same source and
    source ID. ~~Single issues would need a Metron issue ID (or the UPC) as
    the source ID.~~ Settled 2026-12-04: a series tab matches on the Metron
    series ID, and each issue's ID goes on its entry or mark.
*   **App shape:** the command bar is the main way in. Each book is a tab,
    and the brainstorm mentions "binder style tabs for books/comic series".
*   **Scope note:** decisions.md says Remember only tracks what's being read
    right now, with no backlog. Longbox's backlog doesn't carry over as is.

## Constraints

*   **The repo is public, and the app ships as a Homebrew cask.** A key or
    password built into the app can be read by anyone who installs it.
    Keys have to come from the person using the app, for example Settings
    with the Keychain.
*   **The Mac has no barcode camera flow.** A UPC is typed in, which is 17
    digits with the add-on. Continuity Camera or the iOS app could scan
    later.
*   **No paid Apple account.** That rules out nothing here, since Metron
    and Google are plain HTTPS.
*   **Models stay CloudKit-compatible.** New fields need defaults or must be
    optional.

## Open calls (these change what gets built)

1.  **Moving forward without an entry.** Today every stopping point lives
    on an entry, and a blank session entry is deleted. Moving a series
    forward with no entry needs either a stopping point stored on the
    reading itself or a kind of entry with no body. Also: is a collected
    edition a series tab too (with its issue range as where it starts and
    ends), or a book with pages?
2.  **Changes to v1-core.** Comics were a non-goal there. Folding them in
    changes its data model, lookup, command bar, stats and plan, and those
    changes go back through EGM review.
3.  **Metron.** Use it for UPC lookup again? It needs a Metron login, stored
    the same way as the Google key.
4.  **Where keys live.** Settings with the Keychain, an environment
    variable, or a config file outside the repo.
5.  **Next issue.** When an issue is done, offer to move on to the next one
    in the same series, in place of Longbox's backlog prompt?
6.  **Issue numbers.** Store them as text next to an ordering number, or
    change how the stopping point is stored?
