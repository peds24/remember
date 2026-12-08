# Comic Lookups Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Find comic trades by ISBN through the Grand Comics Database, make series search forgiving of typos, and let a comic with no readable add-on be found by its 12 digits.

**Architecture:**
- GCD is a new lookup client that runs next to Open Library for an ISBN.
- A pure `merge` combines what GCD and the book sources found.
- Search becomes a few looser Metron queries, ranked by a pure `SeriesSearch`.
- A 12-digit UPC goes to Metron's `upc_starts_with`.
- Everything except two small UI touches lives in RememberKit.

**Tech Stack:** Swift 6, RememberKit (Swift Testing, `StubHTTPClient` fixtures), SwiftUI, XCTest UI tests, Python 3 for one generator script.

**Spec:** `docs/design/comics-db.md` (approved 2026-12-08).

## Global Constraints

- No new package dependencies. No new stored model fields: `BookSource.gcd` is stored as its raw string.
- GCD: `https://www.comics.org/api/v2/issues/?isbn=<hyphenated>&format=json`, no login, User-Agent `Remember (macOS)`, one request per ISBN, under the provider deadline. On any GCD failure, the lookup result is exactly what it would have been without GCD.
- Metron search: at most 3 requests per title search, first page only, stop once 10 or more distinct series are found. `upc_starts_with`: at most 2 pages, list data only (no per-issue detail requests).
- Credit copy, exact: "Comic details from the Grand Comics Database (comics.org)".
- The title rule, exact: series name, then " Vol. N" if `number` isn't "[nn]" or empty, then ": <title>" if `title` isn't empty.
- Fixtures: no logins, keys or `Authorization` headers. `FixtureSecretsTests` must pass. GCD allows 30 anonymous requests an hour, so record each fixture once.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Don't push unless Pedro asks.
- Kit tests: `swift test --package-path Packages/RememberKit`. App: `xcodebuild -project Remember.xcodeproj -scheme Remember build` with no new warnings. Warn Pedro before UI test runs.

## Review Focus

1. A novel's ISBN (GCD misses) must return exactly today's result, same source and ID, so existing duplicate checks don't change. → Task 4, `aNovelIsUnchangedByAGCDMiss`.
2. GCD over its limit (429), timing out, or sending bad JSON must not slow down or break the lookup beyond the deadline. → Task 4, `aGCDFailureKeepsTheBookResult`.
3. A one-word typo with no match ("batmn") must still send at most 3 requests and not crash on an empty first page. → Task 5, `aOneWordTypoUsesItsPrefix`.
4. Two trade volumes from the same GCD series must get different titles. → Task 3, `volumesGetTheirNumber`.
5. A 12-digit UPC from the bar must not fan out into detail requests. → Task 6, `aTwelveDigitUPCMakesNoDetailRequests`.

---

### Task 1: ISBN hyphens from the range table

**Files:**
- Create: `scripts/make-isbn-ranges.py`. It reads `RangeMessage.xml` and writes the Swift file below.
- Create (generated, committed): `Packages/RememberKit/Sources/RememberKit/Lookup/ISBNRanges.swift`
- Create: `Packages/RememberKit/Sources/RememberKit/Lookup/ISBNHyphenator.swift`
- Test: `Packages/RememberKit/Tests/RememberKitTests/ISBNHyphenatorTests.swift`
- Modify: `/Users/pedrosh/scripts/scripts-dictionary.md` (an entry for the script)

**Interfaces:**
- Produces: `public enum ISBNHyphenator { public static func hyphenate(_ isbn13: String) -> String? }`, which takes 13 digits and returns them with hyphens, or nil.
- `ISBNRanges.swift`: `static let groups: [(prefix: String, ranges: [(low: Int, high: Int, length: Int)])]` for the EAN.UCC prefixes, and `static let registrants`, keyed by "978-1" style group, in the same shape. The script decides the exact layout. It's a generated file with a header comment naming the script and the source date.

- [ ] **Step 1:** Download `https://www.isbn-international.org/export_rangemessage.xml` into the scratchpad. It's public with no login. Don't commit it.
- [ ] **Step 2:** Write the script with `python3 scripts/make-isbn-ranges.py <xml> <swift-out>`, then run it.
  Expected: the Swift file is written, and its header shows the message date.
- [ ] **Step 3: Write the failing tests:**
  - `hyphenatesADCTrade`: `"9781799501176"` → `"978-1-79950-117-6"`
  - `hyphenatesANovel`: `"9780441007462"` → `"978-0-441-00746-2"`
  - `hyphenatesA979`: `"9791032305690"` → `"979-10-323-0569-0"`. Check this against the generated table, and use a different 979 ISBN if the table disagrees.
  - `unknownRangeIsNil`: `"9786999999999"` → nil. Pick a prefix the table leaves unassigned, and say which in the test.
  - `notThirteenDigitsIsNil`: `"978044100746"` → nil
- [ ] **Step 4:** Run `swift test --package-path Packages/RememberKit --filter ISBNHyphenatorTests`. Expected: FAIL, type missing.
- [ ] **Step 5:** Implement the lookup: find the group, then the registrant length, and the publication part takes what's left before the check digit.
- [ ] **Step 6:** Run the filter, then the full kit suite. Expected: all pass.
- [ ] **Step 7:** Add the scripts dictionary entry, then commit: "Hyphenate ISBNs from the ISBN range table".

### Task 2: `GCDClient`

**Files:**
- Create: `Packages/RememberKit/Sources/RememberKit/Lookup/GCDClient.swift`
- Create fixtures: `gcd-isbn-gargoyle.json`, recorded once from `?isbn=978-1-79950-117-6&format=json`, and `gcd-isbn-empty.json`, written by hand as `{"count":0,"next":null,"previous":null,"results":[]}`
- Modify: `Tests/.../Support/StubHTTPClient.swift`. Add `StubURL.gcdISBN(_ hyphenated: String)`.
- Test: `GCDClientTests.swift`

**Interfaces:**
- Consumes: `ISBNHyphenator.hyphenate` (Task 1).
- Produces:
  ```swift
  public struct GCDIssue: Equatable, Sendable {
      public var id: Int
      public var seriesName: String
      public var number: String
      public var title: String
      public var onSaleDate: String?
      public var publisher: String?
      public var notes: String
      public var coverURL: URL?
      public var displayTitle: String   // the title rule in Global Constraints
      public var collects: String?      // first sentence of notes if it starts with "Collects"
      public var year: Int?             // from onSaleDate
  }
  public struct GCDClient: Sendable {
      public init(http: any HTTPClient)
      /// nil when GCD has no issue for it, or the ISBN can't be hyphenated (no request then).
      public func lookup(isbn13: String) async throws -> GCDIssue?
  }
  ```

- [ ] **Step 1: Write the failing tests:**
  - `findsATradeByISBN`, with the gargoyle fixture: `displayTitle == "Batman: Gargoyle of Gotham: The Deluxe Edition"`, `collects == "Collects Batman: Gargoyle of Gotham (DC, 2023 series) #1-4."`, `year == 2026`, `publisher == "DC Comics"`, `coverURL == nil`
  - `aMissIsNil`, with the empty fixture → nil
  - `anUnplaceableISBNSendsNothing`: an ISBN `hyphenate` returns nil for → nil, and `stub.calls.isEmpty`
  - `aRateLimitThrows`: `.error(.badStatus(429))` → throws
- [ ] **Step 2:** Run the filter. Expected: FAIL.
- [ ] **Step 3:** Implement. Decode only the fields used. An empty `cover_url` becomes nil.
- [ ] **Step 4:** Run the kit suite. Expected: all pass, including `FixtureSecretsTests`.
- [ ] **Step 5:** Commit: "Add a GCD client for ISBN lookups".

### Task 3: The title rule

**Files:** `GCDClient.swift`, `GCDClientTests.swift`

- [ ] **Step 1: Write the failing tests** on `GCDIssue` values built in code:
  - `volumesGetTheirNumber`: the same series "Absolute Batman" with numbers "1" and "2" and an empty title → `"Absolute Batman Vol. 1"` and `"Absolute Batman Vol. 2"`
  - `aTitleIsAdded`: number "3", title "Abomination" → `"Absolute Batman Vol. 3: Abomination"`
  - `noNumberNoVolume`: number "[nn]" → just the series name
  - `collectsNeedsTheWord`: notes "Reprints #1-4." → `collects == nil`
- [ ] **Step 2:** Run. Expected: the new cases fail, if Task 2 only covered "[nn]".
- [ ] **Step 3:** Make them pass. Run the kit suite. Commit: "Give GCD trade volumes their number".

### Task 4: GCD next to Open Library, and the merge

**Files:**
- Modify: `Lookup/BookCandidate.swift`. Add `collects: String? = nil` and `isComic: Bool = false` as init parameters with defaults, so existing calls don't change.
- Modify: `Models/Values.swift`. Add `BookSource.gcd` (raw `"gcd"`) to the raw-string init and the description.
- Modify: `Lookup/LookupService.swift`. Add `gcd: GCDClient` as a stored property, an init parameter, and in the convenience init. In `books(isbn:title:)`, an ISBN starts GCD with `async let` before Open Library, then merges.
- Modify: every `LookupService(...)` call in the tests: add `gcd: GCDClient(http: stub)`.
- Test: `LookupServiceTests.swift`

**Interfaces:**
- Consumes: `GCDClient`, `GCDIssue` (Tasks 2-3).
- Produces: `static func merge(gcd: GCDIssue?, books: [BookCandidate], isbn: String) -> [BookCandidate]` in `LookupService`. With nil it returns `books` unchanged. Otherwise it returns one candidate, built field by field as the spec says: source and ID from `books.first` if there is one, else `.gcd` and `String(gcd.id)`.

- [ ] **Step 1: Write the failing tests:**
  - `merge` alone: `aTradeFoundByBoth` (GCD title, year and publisher fields; Open Library author, pages, cover, source and ID; `isComic`; `collects`), `aTradeFoundByGCDOnly` (source `.gcd`, sourceID `"2867693"`), `noGCDLeavesBooksAlone`.
  - Through `lookup("9781799501176")` with stubs: GCD's gargoyle fixture plus an Open Library 404 and an empty Google search → one `.gcd` result with `collects`.
  - `aNovelIsUnchangedByAGCDMiss`: `lookup("9780593135204")`, GCD empty plus today's Open Library routes → the same result `isbnQueryUsesTheIsbnLookup` expects, source `.openLibrary`.
  - `aGCDFailureKeepsTheBookResult`: GCD `.error(.badStatus(429))` and `.error(.network)` (two cases) → same as the novel case.
- [ ] **Step 2:** Run. Expected: FAIL, compile errors.
- [ ] **Step 3:** Implement. GCD runs under `providerDeadline` with `try?`, so a failure is nil.
- [ ] **Step 4:** Run the kit suite. Expected: all pass.
- [ ] **Step 5:** Commit: "Look up comic trades in GCD alongside Open Library".

### Task 5: `SeriesSearch`: looser queries, ranked

**Files:**
- Create: `Packages/RememberKit/Sources/RememberKit/Comics/SeriesSearch.swift`
- Modify: `Lookup/MetronClient.swift` (`series(name:)` drops `.prefix(10)`, plus a new `searchSeries(_:)`)
- Modify: `Lookup/LookupService.swift` (a title search calls `searchSeries`)
- Test: `SeriesSearchTests.swift`, `MetronClientTests.swift`

**Interfaces:**
- Produces:
  ```swift
  public enum SeriesSearch {
      public static let maxRequests = 3
      public static let enough = 10
      /// 1-3 queries in order (the spec's rules).
      public static func queries(for text: String) -> [String]
      /// Distinct by metronID, no-match dropped, closest first, at most 10.
      public static func rank(_ series: [SeriesCandidate], for text: String) -> [SeriesCandidate]
  }
  // MetronClient
  public func searchSeries(_ text: String) async throws -> [SeriesCandidate]
  ```
  `searchSeries` runs `queries(for:)` one at a time and stops when it has `enough` distinct series. It throws only if the first request throws.

- [ ] **Step 1: Write the failing tests:**
  - `queries`:
    - `"absolute batmn"` → `["absolute batmn", "absolute", "batmn"]`
    - `"batmn"` → `["batmn", "batm"]`
    - `"the absolute batman"` → the first query keeps it as typed; the drop-a-word queries ignore "the"
  - `rank`, over names Absolute Batman, Batman, Absolute Superman, Batman/Superman, Absolute Wonder Woman, Saga:
    - `"absolute batmn"` → Absolute Batman first
    - `"abs batman"` → Absolute Batman first
    - `"batman"` → Batman first
    - `"zzz"` → empty
    - a duplicate metronID appears once
  - `MetronClientTests`:
    - `aTypoFallsBackToFewerWords`: first query an empty page (`metron-upc-empty.json`), second `metron-series-search-absolute-batman.json` → Absolute Batman first, and 2 requests
    - `aOneWordTypoUsesItsPrefix`: `"batmn"` with empty, then a fixture → 2 requests, never more than 3
    - `enoughResultsStopEarly`: first page with 10 or more series → 1 request. Hand-write a fixture `metron-series-search-batman-many.json` in the shape of the existing one, with 12 entries.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement normalization (lowercase, fold accents, strip punctuation, a leading "the", and "(2024)"-style years), word matching (equal, prefix of 3+ letters, or Damerau-Levenshtein distance ≤1, ≤2 for words of 7+ letters), and the whole-name edit distance. Score = matched-word share × 2 + (1 − normalized distance). Weights may be tuned to pass the tests; ledger the final ones.
- [ ] **Step 4:** Run the kit suite. Update existing `LookupServiceTests` routes if the series search now sends a second request on an empty first page. Expected: all pass.
- [ ] **Step 5:** Commit: "Make series search forgive typos".

### Task 6: A 12-digit UPC by prefix

**Files:**
- Modify: `Lookup/MetronClient.swift` (`issues(upcPrefix:)`)
- Modify: `Lookup/LookupService.swift`. A 12-digit `UPC.normalize` result calls `issues(upcPrefix:)`, and 17 digits calls `issues(upc:)` as today.
- Modify: `Comics/ComicConfirmModel.swift`. An empty add-on with a valid 12-digit UPC looks up the 12 digits, while 1-4 digits stays `.needsAddOn`.
- Create fixture: `metron-upc-prefix-page1.json`, hand-written in the shape of Metron's issue list. Each result has `id`, `series {id?, name, volume, year_began}`, `number`, `cover_date`, `store_date` and `image`. Mark it as hand-written in `_note`.
- Test: `MetronClientTests.swift`, `LookupServiceTests.swift`, `ComicConfirmModelTests.swift`

**Interfaces:**
- Produces: `public func issues(upcPrefix: String) async throws -> [IssueCandidate]`, which reads at most 2 pages, sorts by `store_date` (newest first, a missing date last), and returns at most 10. Each candidate has `writers: ""`, and its series id comes from the list item.
- If Metron's list items have no series id, decode `series.id` as optional. For items without one, make one detail request for the first issue and use its series for every item with the same series name, then ledger a ruling. Pedro's live check confirms which it is.

- [ ] **Step 1: Write the failing tests:**
  - `aPrefixReadsTheListOnly`: one page with 3 issues → 3 candidates, newest first, and exactly 1 request
  - `aPrefixReadsAtMostTwoPages`: page 1 with `next` set, page 2 with `next` set → 2 requests
  - `LookupServiceTests.aTwelveDigitUPCMakesNoDetailRequests`: `lookup("761941385846")` → issues, no `/issue/<id>/` calls
  - `ComicConfirmModelTests.noAddOnLooksUpTheTwelveDigits` replaces `noAddOnWaits`: `.several` or `.one` from the prefix fixture
  - `aPartialAddOnWaits`: addOn `"001"` → `.needsAddOn`, no requests
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the kit suite. Expected: all pass.
- [ ] **Step 5:** Commit: "Find a comic by its 12 digits when the add-on is missing".

### Task 7: App: Collects, comic on by default, and the credit

**Files:**
- Modify: `Remember/MainWindow/AddBookView.swift`
  - In the books rows of `ResultsList`, a caption line with `book.collects` when set.
  - `UnitStep`: `isComic` starts as the candidate's `isComic`. Read it from `flow.state`'s `.chooseUnit(candidate)` in `.onAppear`.
- Create: `Remember/Resources/Credits.rtf`, with the credit copy as one paragraph.
- Modify: `README.md`, adding the credit under Comics.
- Modify: `RememberUITests/MetronChecks.swift` (live, opt-in): `testGCDTradeByISBN` and `testTypoSearch`

- [ ] **Step 1: Write the live UI tests:**
  - `testGCDTradeByISBN`: `bar("add 9781799501176")` → a result containing "Gargoyle of Gotham", and a text containing "Collects". Click it, and `window.checkBoxes["Comic (collected edition)"].value as? Int == 1`.
  - `testTypoSearch`: `bar("add absolute batmn")` → the first series row contains "Absolute Batman".
- [ ] **Step 2:** `build-for-testing`, then run both with `TEST_RUNNER_REMEMBER_LIVE_CHECKS=1`, warning Pedro first because of the keychain. Expected: FAIL (no Collects text, and the toggle is off).
- [ ] **Step 3:** Implement the view changes and the credit.
- [ ] **Step 4:** Rebuild and rerun. Expected: pass. Also run `AddChecks` and `ScanChecks`: still pass.
- [ ] **Step 5:** Check the About window shows the credit (Remember → About Remember), using a screenshot of the About window only.
- [ ] **Step 6:** Commit: "Show what a trade collects, and credit GCD".

### Task 8: Docs and the by-hand check

**Files:** `DEVLOG.md`, `docs/design/comics-db.md` (Status: built), `docs/design/decisions.md` ("Still open": linking a trade to its series)

- [ ] **Step 1:** Write the DEVLOG entry, and add the open item, in Pedro's voice.
- [ ] **Step 2:** By hand with Pedro: scan a comic with the add-on covered, then pick the issue from the list. Confirm whether Metron's list items carry the series id (Task 6's open point).
- [ ] **Step 3:** Run the kit suite and the app build. Commit: "Document the GCD and search changes".
