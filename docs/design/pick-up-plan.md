# Where You Left Off Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** With nothing open, the main window shows "Where you left off", one card per current read. An empty command bar lists the same books, and Return opens the latest entry.

**Architecture:** A pure `PickUp` in RememberKit builds the cards from books, entries, marks and issue lists. The app adds a `PickUpView` in place of `EmptyStateView`, and the command bar gets a `.current(Book)` row for its empty state.

**Tech Stack:** Swift 6, SwiftUI, SwiftData, Swift Testing (kit), XCTest UI tests.

**Spec:** `docs/design/pick-up.md` (approved 2026-12-08). Mockup: `docs/design/mockups/ux-directions.html`, direction C.

## Global Constraints

- No new saved fields. No change to the sidebar, tabs, book pages, or editor.
- Copy, exact:
  - "Where you left off"
  - "Nothing on the go"
  - "＋ Add a book"
  - "No entries yet"
  - "Read #N"
  - "Continue"
  - "Start"
  - "#N is out"
  - "#N comes out <day>"
- Relative days: "today", "yesterday", the weekday name within 6 days, then "MMM d" ("Dec 2").
- Pill only when the next issue is out, or comes out within 7 days.
- The bar's empty list: current reads only, up to 5. Return runs `remember`.
- The card's button makes a new entry through `navigator.newEntry(in:)`, exactly like "New entry" today.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Don't push unless Pedro asks. Warn Pedro before UI test runs.
- Kit: `swift test --package-path Packages/RememberKit`. App: `xcodebuild -project Remember.xcodeproj -scheme Remember build` with no new warnings.

## Review Focus

1. A mark newer than the last entry must set "where", but the quoted line still comes from the last real entry (never a mark). → Task 1, `aNewerMarkSetsWhereButNotTheLine`.
2. A book whose only entry is empty (body "") shows "No entries yet"-style text, not empty quotes. → Task 1, `anEmptyEntryHasNoLine`.
3. A series with no issue list yet gets no pill and doesn't crash. → Task 1, `aSeriesWithNoListHasNoPill`.
4. Typing then clearing the bar's field must bring the empty list back. → Task 2, `clearingTheFieldBringsTheListBack`.
5. A finished or stopped book must never appear on the page or in the bar's empty list. → Task 1, `finishedBooksAreLeftOut`, and Task 2, `theEmptyBarListsOnlyCurrentReads`.

---

### Task 1: `PickUp`: the cards

**Files:**
- Create: `Packages/RememberKit/Sources/RememberKit/Entries/PickUp.swift`
- Test: `Packages/RememberKit/Tests/RememberKitTests/PickUpTests.swift`

**Interfaces:**
- Produces:
  ```swift
  public enum PickUp {
      public enum Action: Equatable, Sendable { case readNext(String), continueReading, start }
      public struct Card: Equatable, Identifiable {
          public var id: UUID          // the book's
          public var title: String
          public var isComic: Bool
          public var lastLine: String?     // first line of the newest non-mark entry, nil if none or blank
          public var whereAndWhen: String? // "p. 212 · Tuesday", "#15 · 2 days ago" style
          public var pill: String?         // "#16 is out", "#16 comes out Friday"
          public var action: Action
      }
      public static func cards(for books: [Book], today: Date, calendar: Calendar) -> [Card]
      public static func relativeDay(_ date: Date, today: Date, calendar: Calendar) -> String
  }
  ```
  `whereAndWhen` uses the newest of the latest entry with progress and the latest mark: its place (`DisplayText.stoppedAt` style: "p. 212", "ch. 4", "#15"), " · ", then `relativeDay` of its date. A mark shows as "Read #16 · today". The cover is read in the view from the book, so it isn't on the card.

- [ ] **Step 1: Write the failing tests:** an in-memory `Library`, a fixed `today` of 2026-12-10 12:00 UTC (a Thursday), and a UTC calendar.
  - `aBookWithEntries`: an entry "Paul and Jessica make it…" at p. 212 two days ago → `lastLine == "Paul and Jessica make it…"`, `whereAndWhen == "p. 212 · Tuesday"`, `.continueReading`
  - `aNewerMarkSetsWhereButNotTheLine`: an entry at p. 200 three days ago, then a mark at p. 230 today → line from the entry, `whereAndWhen == "Read p. 230 · today"`
  - `aNewBook`: no entries → `lastLine == nil`, `whereAndWhen == nil`, `.start`
  - `anEmptyEntryHasNoLine`: one entry with body "" → `lastLine == nil`, `.continueReading`
  - `aSeriesWithTheNextIssueOut`: a series at #15, list with #16 out yesterday → `pill == "#16 is out"`, `.readNext("16")`
  - `aSeriesWithTheNextIssueSoon`: #16 in 3 days → `pill == "#16 comes out Sunday"`, `.continueReading`
  - `aSeriesWithTheNextIssueLater`: #16 in 30 days → `pill == nil`
  - `aSeriesWithNoListHasNoPill`: issues nil → `pill == nil`
  - `cardsComeMostRecentFirst`: two books → order matches `LibraryOrdering.currentReads`
  - `finishedBooksAreLeftOut`
  - `relativeDays`: today, yesterday, 3 days ago gives the weekday, 8 days ago gives "Dec 2"
- [ ] **Step 2:** Run `swift test --package-path Packages/RememberKit --filter PickUpTests`. Expected: FAIL, type missing.
- [ ] **Step 3:** Implement. Reuse `DisplayText.firstLine`, `Book.currentStop`, `NextIssueCheck.result(list:position:today:)` and `IssueList.day(_:calendar:)`. Write no new progress maths.
- [ ] **Step 4:** Run the kit suite. Expected: all pass.
- [ ] **Step 5:** Commit: "Build the Where you left off cards".

### Task 2: The command bar's empty list

**Files:**
- Modify: `Commands/Command.swift`. Add `isBlank: Bool` to `ParsedCommand` (default false).
- Modify: `Commands/CommandParser.swift`, which sets `isBlank` when the trimmed text is empty.
- Modify: `Commands/CommandSuggestions.swift`
  - A new row case, `CommandRow.current(Book)`, with `text` nil.
  - `rows`: a blank command with current reads gives up to 5 `.current` rows, in `LibraryOrdering.currentReads` order. With none, today's verb rows.
  - `choice`: `.current(book)` gives `.run(.remember, book, location: nil)`.
- Test: `CommandSuggestionsTests.swift`, `CommandParserTests.swift`

**Interfaces:**
- Consumes: `LibraryOrdering.currentReads`.
- Produces: `CommandRow.current(Book)`, `ParsedCommand.isBlank`.

- [ ] **Step 1: Write the failing tests:**
  - `theEmptyBarListsCurrentReads`: 2 current books → 2 `.current` rows in order
  - `theEmptyBarListsOnlyCurrentReads`: a finished book is left out
  - `theEmptyBarWithNothingReadListsCommands`: no books → verb rows as today
  - `oneLetterGivesCommandsAsToday`: "w" → `.verb(.write)`
  - `returnOnACurrentRowRemembers`: `.run(.remember, book, location: nil)`
  - `clearingTheFieldBringsTheListBack`: parse("w") then parse("") → `isBlank` true and `.current` rows
  - `CommandParserTests.blankIsBlank`: `""` and `"   "` → `isBlank`, `"w"` → not
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement. Add `.current` everywhere `CommandRow` is switched over in the kit.
- [ ] **Step 4:** Run the kit suite. Expected: all pass.
- [ ] **Step 5:** Commit: "List current reads in the empty command bar".

### Task 3: App: the page and the bar rows

**Files:**
- Create: `Remember/MainWindow/PickUpView.swift`. It replaces `EmptyStateView` in `MainView.swift`, and `EmptyStateView` is deleted.
- Modify: `Remember/CommandBar/CommandBarView.swift`. `RowView` handles `.current(book)` with the cover (small `CoverView`), the title, and the card's `whereAndWhen` and `pill` from `PickUp.cards(for: [book], …)`.
- Create: `RememberUITests/PickUpChecks.swift`

**Interfaces:**
- Consumes: `PickUp.cards` (Task 1), `CommandRow.current` (Task 2), `navigator.newEntry(in:)`, `navigator.navigate(to: .book(id))`, `navigator.openAdd()`, and `CoverView(data:comic:)`.

- [ ] **Step 1: Write the failing UI tests** (`PickUpChecks: RememberUITestCase`), with accessibility IDs `pickUpTitle`, `pickUpCard` (one per card) and `pickUpAction`:
  - `testNothingOnTheGo`: open the window → "Nothing on the go" and the "＋ Add a book" button. Clicking it shows `addSearchField`.
  - `testACardForASampleBook`: Debug → Add Sample Book, then Cancel or Esc to get back to nothing selected (or select `.none` through a Debug "Close Book" item if it's needed; ledger it), then "Where you left off" with one `pickUpCard` containing "Test Book", and `pickUpAction` labelled "Start". Click it → `entryEditor` exists.
  - `testTheCardOpensTheBook`: click the card's title → the overview's "New entry" button exists.
  - `testTheEmptyBarListsTheBook`: after a sample book, `debug("Show Command Bar")` → a row containing "Test Book", then Return → `entryEditor` or the overview shows. With no entries, `remember` opens the book; ledger which.
- [ ] **Step 2:** `build-for-testing`, then run `-only-testing:RememberUITests/PickUpChecks` (warn Pedro first). Expected: FAIL.
- [ ] **Step 3:** Implement the view in Literata with the app's colors, matching the mockup. Each card is a button that opens the book, with its action button separate.
- [ ] **Step 4:** Rebuild and run `PickUpChecks`, then `MainWindowChecks`, `AddChecks`, and `ComicsChecks`, since the empty state changed. Expected: all pass. Fix tests that expected the old "Press ⌃⌥R" text, and ledger each.
- [ ] **Step 5:** Screenshot the main window with two sample books (light and dark) and check it against the mockup.
- [ ] **Step 6:** Commit: "Open the window on Where you left off".

### Task 4: Docs

**Files:** `DEVLOG.md`, `README.md` (the "What it does" bullet), `docs/design/pick-up.md` (Status: built)

- [ ] **Step 1:** Write in Pedro's voice. Run the kit suite and the app build. Commit: "Document Where you left off".
