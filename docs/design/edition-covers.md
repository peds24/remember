# My edition's cover

Status: approved, 2026-12-08. A small change to
[v1-core's adding](./v1-core.md#adding-a-book) and
[scan-and-add](./scan-and-add.md).

## Why

I want the cover of the copy I own. Open Library often has no cover on the
record for my exact ISBN (Neuromancer, Ace paperback 2000, 9780441007462),
and the general cover it does have is some other edition's.

## Decided (Pedro, 2026-12-08)

*   The cover comes from Open Library's record for my ISBN, then Google
    Books for that same ISBN.
*   If neither has one and I scanned the book (so I'm holding it), Remember
    offers to take a photo of the cover.
*   Never another edition's cover.

## Approaches

*   **Google, then a photo.** Picked.
*   **A photo only, after every scan.** Rejected: an extra step on every
    book, even when the right cover exists.
*   **Google, else no cover.** Rejected: some books would never get one.
*   **The book's general cover.** Rejected: it's often the wrong edition.
    (This was briefly built on the scan-and-add branch. It gets taken out.)

## How it works

### Finding the cover (RememberKit)

*   `OpenLibraryClient.lookup(isbn13:)` uses only the edition's own covers.
    The work is still read for missing authors, but not for covers.
*   `LookupService`: when an ISBN lookup returns a book from Open Library
    with no cover, it asks Google Books for the same ISBN and takes that
    result's cover, under the same deadline as other lookups. Everything
    else about the book stays from Open Library. If there's no Google key,
    or Google errors, the book has no cover.
*   A title search is unchanged (my call): its covers are already for the
    edition each result shows, and a search isn't "my copy" yet.

### Taking a photo (app)

*   It's offered only when the add came from a scan and the saved book has
    no cover (my call: typing an ISBN in the bar doesn't mean the book is in
    my hand).
*   The "Added Neuromancer. Write an entry now?" step gets a third button,
    "Take a photo of the cover".
*   It opens a camera sheet like the scanner, with a book-shaped guide box
    (2:3) and "Take photo" (Return) and "Cancel". It uses the same camera
    choice as the scanner.
*   "Take photo" grabs the current frame, crops it to the guide box, saves
    it as the book's cover (JPEG), closes the sheet, and goes back to the
    "Write an entry now?" step without the photo button.
*   Collected editions (comic trades with an ISBN) work the same way.
    Single comic issues get their cover from Metron and aren't changed.

## Parts

*   `OpenLibraryClient`: drop the work-cover fallback. The test
    `isbnLookupFallsBackToTheWorkForTheCover` becomes
    `isbnLookupDoesNotUseAnotherEditionsCover` (an edition with only `-1`
    gives no cover).
*   `LookupService.books(isbn:title:)`: the Google cover fill-in. Tests: Open
    Library with no cover plus Google with a thumbnail gives Open Library's
    book with Google's cover; neither gives no cover; no Google key gives no
    cover and no Google request.
*   `Navigator`: remembers that the current add came from a scan (set with
    the scanned ISBN, read once, like the pending issue).
*   `AddBookFlow`: `askWrite` knows whether to offer the photo.
    `setCover(_ data: Data)` saves it through `Library` and returns to
    `askWrite` with the photo button off.
*   `Library.setCover(_:on:)` (new): sets `coverImage`.
*   App: `CoverPhotoSheet` (reuses `CameraScanner`'s session and camera
    choice, plus a way to grab the latest frame), and the new button.
*   Testing: kit tests for all of the above. A UI test with `-uiScanImage`
    (the "camera" is the drawn image, so "Take photo" saves that image) for
    a scanned ISBN whose lookup has no cover. By hand: photograph my
    Neuromancer.

## Not in this change

*   Changing the cover of a book I already have (for example from Edit
    book). Easy to add later with the same sheet.
