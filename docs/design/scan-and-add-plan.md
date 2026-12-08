# Scan and Add Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add "＋ Add" and a camera scanner to the main window's sidebar, so a book or comic can be added by typing in the window or by holding its barcode to the camera.

**Architecture:** Deciding what a camera frame contains (`ScanReading`) and when a reading is steady (`ScanSteadiness`) are pure RememberKit types with unit tests. The app owns the camera (AVFoundation plus Vision) and the sheet. Every path ends in the existing `AddBookFlow`, through `.add(query:)` or a new `start(picking:)`.

**Tech Stack:** Swift 6, SwiftUI, macOS 15, AVFoundation, Vision, SwiftData, Swift Testing (kit), XCTest UI tests, XcodeGen.

**Spec:** `docs/design/scan-and-add.md` (approved 2026-12-08). Mockups: `docs/design/mockups/`.

## Global Constraints

- Target macOS 15.0. No new package dependencies.
- Info.plist keys go in `project.yml` under `targets.Remember.info.properties`, never by hand in `Remember/Info.plist`. Run `xcodegen generate` after editing `project.yml`.
- Camera reason, exact copy: "Remember uses the camera to read barcodes on books and comics."
- Copy, exact: "Hold the barcode inside the box", "That's not a book or comic barcode", "No camera found", "Looking up…", "Scan again", "Add #<label>", "Read:".
- The camera runs only while the scanner sheet is open.
- A comic never gets added without the confirm card.
- Logic stays out of view code (iOS later): no Vision or AVFoundation types in RememberKit.
- User-facing text and docs are in Pedro's voice: plain, first person, no em dashes.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Don't push unless Pedro asks.
- Kit tests: `swift test --package-path Packages/RememberKit`. App: `xcodebuild -project Remember.xcodeproj -scheme Remember build` with no new warnings. UI tests: `xcodebuild … -destination 'platform=macOS' test-without-building -only-testing:RememberUITests/<Class>` after `build-for-testing`. Warn Pedro before UI test runs (they take the mouse).

## Review Focus

1. A 5-digit group inside the UPC's own printed digits ("38291" in "7 61941 38291 3") must never be taken as the add-on. → Task 2, `ignoresTheUPCsOwnDigits`.
2. Closing the sheet mid-scan (Cancel, Esc, the window closing) must stop the capture session. → Task 6, `stopsTheCameraWhenTheSheetCloses` (by hand: camera light goes off).
3. Pressing 📷 while leaving an entry that needs "Where did you stop?" must show that sheet first, then the scanner. → Task 4, `openScannerWaitsForTheExitGuard`.
4. A barcode that's half in view must not trigger anything until it's steady. → Task 3, `aFlickeringISBNDoesNotCount`.
5. Editing a digit on the confirm card must drop the old match before the new lookup comes back, so "Add" can't add the stale issue. → Task 7, `editingTheAddOnClearsTheMatch` (in `ComicConfirmModel`).

---

### Task 1: Spike: where Vision puts the comic barcode box

Throwaway. Answers the spec's open assumption before `ScanReading` is written.

**Files:**
- Create (untracked, not committed): `Spikes/ScanSpike/main.swift`

- [ ] **Step 1:** Ask Pedro for 3 photos of real comic barcodes (UPC with add-on), saved under `Spikes/ScanSpike/photos/` (untracked, never committed).
- [ ] **Step 2:** Write a CLI that runs `VNDetectBarcodesRequest` and `VNRecognizeTextRequest` (`.accurate`, `usesLanguageCorrection = false`) on each photo and prints each barcode's payload, symbology and `boundingBox`, and each text's string and `boundingBox`.
- [ ] **Step 3:** Run it: `swift Spikes/ScanSpike/main.swift Spikes/ScanSpike/photos/*`.
  Expected: one EAN-13 per photo starting with `0`, and a 5-digit text whose box starts at or right of the barcode box's `maxX`.
- [ ] **Step 4:** Ledger a ruling: either "barcode box stops at the main bars, rule as written" or "box takes in the add-on bars; the add-on rule uses the right end of the text that holds the UPC's own digits instead of `barcode.box.maxX`". Task 2 uses whichever holds. Delete the photos.

### Task 2: `ScanReading`: what a frame contains

**Files:**
- Create: `Packages/RememberKit/Sources/RememberKit/Comics/ScanReading.swift`
- Test: `Packages/RememberKit/Tests/RememberKitTests/ScanReadingTests.swift`

**Interfaces:**
- Produces:
  ```swift
  public struct ScanFrame: Sendable, Equatable {
      public struct Barcode: Sendable, Equatable { public var payload: String; public var box: CGRect }
      public struct Text: Sendable, Equatable { public var string: String; public var box: CGRect }
      public var barcodes: [Barcode]; public var texts: [Text]
  }
  public enum ScanReading: Sendable, Equatable {
      case isbn(String)                       // ISBN-13
      case comic(upc: String, addOn: String?) // upc is 12 digits
      case other(String)
      case nothing
      public static func read(_ frame: ScanFrame) -> ScanReading
  }
  ```
  Boxes are Vision's normalized coordinates (origin bottom-left). Only EAN-13 / UPC-A barcodes are put in `barcodes` by the app.

- [ ] **Step 1: Write the failing tests** (`@Suite struct ScanReadingTests`). Use the real Absolute Batman #1 code `761941385846` + `00111` and ISBN `9780593135204`. Barcode box `CGRect(x: 0.3, y: 0.4, width: 0.3, height: 0.2)` unless stated.
  - `readsAnISBN`: payload `9780593135204` → `.isbn("9780593135204")`
  - `readsAUPCWithItsAddOn`: payload `0761941385846`, text `"00111"` at `x: 0.62, y: 0.55, w: 0.08, h: 0.04` → `.comic(upc: "761941385846", addOn: "00111")`
  - `readsAUPCWithNoAddOn`: same, no text → `.comic(upc: "761941385846", addOn: nil)`
  - `ignoresTheUPCsOwnDigits`: texts `"7 61941 38584 6"` under the bars (`y: 0.38`) and `"38584"` at `x: 0.48, y: 0.41` → `addOn: nil`
  - `ignoresFiveDigitsFarAway`: `"12345"` at `x: 0.9, y: 0.05` → `addOn: nil`
  - `picksTheAddOnNearestTheBarcode`: `"00111"` at `x: 0.62` and `"99999"` at `x: 0.8`, same row → `"00111"`
  - `rejectsABadCheckDigit`: payload `0761941385847` → `.nothing`
  - `readsA977AsOther`: payload `9771234567003` → `.other("9771234567003")`
  - `readsNothingFromAnEmptyFrame` → `.nothing`
- [ ] **Step 2:** Run `swift test --package-path Packages/RememberKit --filter ScanReadingTests`. Expected: FAIL, `ScanFrame` not found.
- [ ] **Step 3:** Implement `ScanReading.read(_:)`. Take the first barcode. `ISBN.normalize` on a payload starting `978`/`979` → `.isbn`. `UPC.normalize` → 12 digits → `.comic`. A 13-digit payload that passes the EAN-13 check digit but is neither → `.other`. Else `.nothing`. The add-on: texts with spaces stripped that are exactly 5 ASCII digits, not a substring of the UPC's 12 digits, `box.minX >= barcode.box.maxX - 0.01` (or the Task 1 ruling's edge), and vertically overlapping `barcode.box.minY ... barcode.box.maxY + barcode.box.height * 0.5`. Nearest `box.minX - edge` wins.
- [ ] **Step 4:** Run the filter again. Expected: PASS, 9 tests. Run the full kit suite: all pass.
- [ ] **Step 5:** Commit: `git add Packages/RememberKit && git commit -m "Add ScanReading for barcode frames"`.

### Task 3: `ScanSteadiness`: when a reading counts

**Files:**
- Create: `Packages/RememberKit/Sources/RememberKit/Comics/ScanSteadiness.swift`
- Test: `Packages/RememberKit/Tests/RememberKitTests/ScanSteadinessTests.swift`

**Interfaces:**
- Consumes: `ScanReading` (Task 2).
- Produces:
  ```swift
  public enum ScanOutcome: Sendable, Equatable {
      case isbn(String)
      case comic(upc: String, addOn: String?)
      case other(String)   // a hint; the scanner keeps looking
  }
  public struct ScanSteadiness: Sendable {
      public static let framesToSettle = 3
      public static let addOnReadsToSettle = 2
      public static let addOnWait: TimeInterval = 3
      public init()
      /// One reading per frame. Returns a result once it's steady, else nil.
      public mutating func feed(_ reading: ScanReading, at time: TimeInterval) -> ScanOutcome?
      public mutating func reset()
  }
  ```

- [ ] **Step 1: Write the failing tests:**
  - `anISBNCountsAfterThreeFrames`: feed `.isbn(x)` at t=0, 0.1 → nil; t=0.2 → `.isbn(x)`
  - `aFlickeringISBNDoesNotCount`: `.isbn`, `.nothing`, `.isbn`, `.isbn` → nil throughout
  - `aComicWithASteadyAddOnCounts`: `.comic(u, nil)` ×3 (t=0…0.2), then `.comic(u, "00111")` at 0.3 → nil, at 0.4 → `.comic(upc: u, addOn: "00111")`
  - `twoDifferentAddOnsWaitForOneToRepeat`: after the UPC settles, `"00111"`, `"00117"`, `"00111"` → fires `"00111"` on the third
  - `theAddOnWaitRunsOut`: UPC settles at t=0.2, then `.comic(u, nil)` until t=3.2 → `.comic(upc: u, addOn: nil)`; at t=3.1 still nil
  - `aDifferentUPCStartsOver`: UPC `u` settles, then `.comic(v, nil)` ×2 → nil
  - `otherIsAHintAfterThreeFrames`: `.other(x)` ×3 → `.other(x)`
- [ ] **Step 2:** Run `--filter ScanSteadinessTests`. Expected: FAIL, type not found.
- [ ] **Step 3:** Implement. Before settling, any change of kind or value restarts the count. Once a UPC settles, the clock starts at that frame's time. `.nothing` and add-on-less frames don't reset it. Add-on reads are tallied per string, and the first to reach 2 wins.
- [ ] **Step 4:** Run the filter, then the full kit suite. Expected: all pass.
- [ ] **Step 5:** Commit: "Add ScanSteadiness".

### Task 4: Kit: an empty add screen, starting from a picked issue, and opening the scanner

**Files:**
- Modify: `Packages/RememberKit/Sources/RememberKit/Adding/AddBookFlow.swift` (`start()`, plus new `start(picking:)`)
- Modify: `Packages/RememberKit/Sources/RememberKit/Navigation/Navigator.swift`
- Test: `AddBookFlowTests.swift`, `NavigatorTests.swift`

**Interfaces:**
- Produces:
  ```swift
  // AddBookFlow
  public func start(picking issue: IssueCandidate) async   // results = [issue], then pick(issue:)
  // Navigator
  public private(set) var scannerOpen: Bool
  public func openAdd()              // requestExit(.command { select(.add(query: "")) })
  public func openScanner()          // requestExit(.command { select(.add(query: "")); scannerOpen = true })
  public func closeScanner()
  public func add(issue: IssueCandidate, query: String)  // stores it, select(.add(query: query))
  public func takePendingIssue() -> IssueCandidate?      // returns it once, then nil
  ```

- [ ] **Step 1: Write the failing tests:**
  - `AddBookFlowTests.anEmptyQueryLooksNothingUp`: flow `""` with no routes → after `start()`, `state` is `.results`, `results.isEmpty`, `stub.requests.isEmpty`
  - `AddBookFlowTests.startingFromAPickedIssueSavesTheSeries`: `upcRoutes` minus the UPC search route; `start(picking: <issue from metron-issue-152001>)` → `state` is `.askIssue` with label `"1"`
  - `AddBookFlowTests.startingFromAPickedIssueChecksForDuplicates`: series 7700 already being read → `.duplicate(.current, .issue)`
  - `NavigatorTests.openScannerWaitsForTheExitGuard`: on an entry that needs "Where did you stop?", `openScanner()` → `pendingExit != nil`, `scannerOpen == false`; resolve `.saved(10, raisingTotal: false)` → `selection == .add(query: "")`, `scannerOpen == true`
  - `NavigatorTests.openScannerFromNothingOpensRightAway` → `scannerOpen == true`
  - `NavigatorTests.aPendingIssueIsTakenOnce`: `add(issue:query:)` → `selection == .add(query: q)`; `takePendingIssue()` returns it, then nil
- [ ] **Step 2:** Run the kit suite. Expected: the 6 new tests fail to compile.
- [ ] **Step 3:** Implement. `start()` returns with `state = .results` when `query` is empty.
- [ ] **Step 4:** Run the kit suite. Expected: all pass.
- [ ] **Step 5:** Commit: "Let the add flow start empty or from a picked issue".

### Task 5: App: ＋ Add in the sidebar, ⌘N, and the search box

**Files:**
- Modify: `Remember/MainWindow/SidebarView.swift` (bottom row via `.safeAreaInset(edge: .bottom)`: "＋ Add" button, and a `camera` image button with accessibility label "Scan a barcode")
- Modify: `Remember/MainWindow/AddBookView.swift` (search field, ID `addSearchField`, shown in `.searching` and `.results`; Return → `navigator.select(.add(query: text))`; focused when the query is empty; on appear, `if let issue = navigator.takePendingIssue() { await flow.start(picking: issue) } else { await flow.start() }`)
- Modify: `Remember/App/RememberApp.swift` (`.commands { CommandGroup(after: .newItem) { Button("Add Book…") { services.navigator.openAdd(); services.showMainWindow() }.keyboardShortcut("n") } }`)
- Create: `RememberUITests/AddChecks.swift`

**Interfaces:**
- Consumes: `Navigator.openAdd()`, `openScanner()`, `takePendingIssue()`, `AddBookFlow.start(picking:)` (Task 4).

- [ ] **Step 1: Write the failing UI tests** (`final class AddChecks: RememberUITestCase`):
  - `testAddButtonOpensAnEmptySearch`: `openWindow()`, click "Add" in the sidebar → `addSearchField` exists, is focused, and is empty
  - `testSearchFromTheBox`: type `9780593135204\r` in it → a result containing "Project Hail Mary" within 25 s
  - `testCommandNOpensAdd`: ⌘N → `addSearchField` exists
  - `testBarSearchFillsTheBox`: `bar("add dune")` → field value `"dune"`
- [ ] **Step 2:** `build-for-testing`, then run `-only-testing:RememberUITests/AddChecks` (warn Pedro first). Expected: FAIL, no "Add" button.
- [ ] **Step 3:** Implement the three file changes above.
- [ ] **Step 4:** Rebuild and rerun. Expected: 4 pass. Rerun `MainWindowChecks` and `ComicsChecks`: still pass.
- [ ] **Step 5:** Commit: "Add ＋ Add, ⌘N, and a search box to the add screen".

### Task 6: App: the scanner sheet, the camera, books, and other barcodes

**Files:**
- Modify: `project.yml` (`NSCameraUsageDescription`: the exact copy above; `NSCameraUseContinuityCameraDeviceType: true`)
- Create: `Remember/Scan/CameraScanner.swift`: `@MainActor @Observable final class CameraScanner`
- Create: `Remember/Scan/ScanSheet.swift`
- Modify: `Remember/MainWindow/MainView.swift` (`.sheet(isPresented:)` bound to `navigator.scannerOpen`; dismiss calls `closeScanner()`)
- Modify: `Remember/MainWindow/SidebarView.swift` (camera button → `navigator.openScanner()`)
- Create: `RememberUITests/BarcodeImage.swift` (draws an EAN-13 with its digits, and optionally a 5-digit add-on, to a PNG)
- Create: `RememberUITests/ScanChecks.swift`

**Interfaces:**
- Consumes: `ScanReading`, `ScanSteadiness`, `ScanOutcome` (Tasks 2-3), `Navigator.openScanner/closeScanner` (Task 4).
- Produces:
  ```swift
  @MainActor @Observable final class CameraScanner {
      enum Status: Equatable { case starting, running, denied, noCamera, done(ScanOutcome) }
      private(set) var status: Status
      private(set) var cameras: [AVCaptureDevice]
      var selectedCameraID: String?            // saved in UserDefaults "scanCameraID"
      private(set) var hint: String?           // "That's not a book or comic barcode"
      func start()
      func stop()
      func rescan()                             // back to .running with a fresh ScanSteadiness
      init(imagePath: String? = nil)            // -uiScanImage: read that image instead of a camera
  }
  ```
  Camera order: Continuity Camera, then built-in, then external. Frames go to Vision on a background queue. The app keeps EAN-13 and UPC-E observations only, and passes `ScanFrame` → `ScanReading.read` → `ScanSteadiness.feed`. With `imagePath`, it reads the one image as frames until it settles. `-uiScanImage` is honoured in DEBUG only.

- [ ] **Step 1: Write the failing UI tests** (`ScanChecks`, launched with `-uiTesting -uiScanImage <temp png>`):
  - `testScanningAnISBNSearchesIt`: image of `9780593135204` → sheet closes, `addSearchField` value `9780593135204`, a "Project Hail Mary" result within 25 s
  - `testOtherBarcodeShowsAHint`: image of `9771234567003` → "That's not a book or comic barcode" shown, sheet still open
  - `testCancelClosesTheSheet`: open the scanner, click Cancel → sheet gone
- [ ] **Step 2:** `xcodegen generate`, `build-for-testing`, run `-only-testing:RememberUITests/ScanChecks`. Expected: FAIL, no scanner.
- [ ] **Step 3:** Implement `CameraScanner` and `ScanSheet`: the preview (`AVCaptureVideoPreviewLayer` in an `NSViewRepresentable`), the guide box, the hint, the camera `Picker`, Cancel (Esc). Show "No camera found" when there are no cameras. When access is denied, show the denied text and a button that opens `x-apple.systempreferences:com.apple.preference.security?Privacy_Camera`. `.onDisappear { scanner.stop() }`. On `.done(.isbn(code))`: `closeScanner()`, then `navigator.select(.add(query: code))`.
- [ ] **Step 4:** Rebuild and rerun. Expected: 3 pass.
- [ ] **Step 5: By hand, with Pedro:** scan a book with the built-in camera and with his iPhone; deny camera access once (`tccutil reset Camera com.peds24.remember` afterwards); close the sheet mid-scan → the camera light goes off (`stopsTheCameraWhenTheSheetCloses`). Write down what happened.
- [ ] **Step 6:** Commit: "Add the barcode scanner for books".

### Task 7: App: the comic confirm card

**Files:**
- Create: `Packages/RememberKit/Sources/RememberKit/Comics/ComicConfirmModel.swift` (the card's state, so it's unit tested)
- Test: `Packages/RememberKit/Tests/RememberKitTests/ComicConfirmModelTests.swift`
- Create: `Remember/Scan/ComicConfirmCard.swift`
- Modify: `Remember/Scan/ScanSheet.swift` (on `.done(.comic)`, show the card in place of the preview)
- Modify: `RememberUITests/ScanChecks.swift`, `RememberUITests/MetronChecks.swift`

**Interfaces:**
- Consumes: `LookupService.lookup(_:)`, `IssueCandidate`, `LookupError.userMessage(forUPC:)`, `Navigator.add(issue:query:)` (Task 4).
- Produces:
  ```swift
  @MainActor @Observable public final class ComicConfirmModel {
      public enum State: Equatable { case needsAddOn, lookingUp, one(IssueCandidate), several([IssueCandidate]), problem(String) }
      public var upc: String
      public var addOn: String
      public private(set) var state: State
      public init(upc: String, addOn: String?, lookup: LookupService)
      public func lookUp() async      // needs 12 + 5 digits; else .needsAddOn
      public var query: String { upc + addOn }
  }
  ```

- [ ] **Step 1: Write the failing kit tests** (stubbed like `AddBookFlowTests`):
  - `aFullCodeFindsOneIssue`: `"761941387413"` + `"01411"` with the `metron-upc-absolute-batman-1.json` route → `.one`, label `"1"`
  - `noAddOnWaits`: addOn `nil` → `.needsAddOn`, no requests
  - `severalResultsAreListed`: route to `metron-upc-12-digit.json` → `.several` with 2
  - `noLoginIsAProblem`: empty credentials → `.problem(LookupError.missingLogin.userMessage(forUPC: true))`
  - `editingTheAddOnClearsTheMatch`: after `.one`, set `addOn = "0141"` → state is `.needsAddOn` right away
- [ ] **Step 2:** Run `--filter ComicConfirmModelTests`. Expected: FAIL.
- [ ] **Step 3:** Implement the model. Setting `upc` or `addOn` resets the state to `.needsAddOn`. A lookup result that arrives after an edit is dropped.
- [ ] **Step 4:** Run the kit suite. Expected: all pass.
- [ ] **Step 5:** Write `ComicConfirmCard`:
  - It shows the cover, the issue, and "<series> (<year>) · <writers>".
  - "Read:" with two fields (IDs `upcField`, `addOnField`). Return in either runs `lookUp()`. The add-on field is focused when empty.
  - Buttons: "Scan again" (`scanner.rescan()`), "Cancel", and "Add #<label>" (default action) → `closeScanner()`, then `navigator.add(issue:query:)`.
  - `.several`: rows you click to pick.
  - `.problem`: the text, and no Add button.
- [ ] **Step 6: UI tests:**
  - `ScanChecks.testComicWithNoLoginShowsTheProblem`: image of `0761941385846` + add-on `00111`, under `-uiTesting` → the card shows `addOnField` with value `00111` and Metron's no-login text.
  - `MetronChecks.testM11ScanAComic` (live): same image → "Absolute Batman #1" on the card, then "Add #1", then "Write about #1 now?".
- [ ] **Step 7:** Rebuild. Run `ScanChecks`, then `MetronChecks/testM11ScanAComic` with `TEST_RUNNER_REMEMBER_LIVE_CHECKS=1`. Expected: pass.
- [ ] **Step 8: By hand, with Pedro:** scan a real comic with both cameras. Check the add-on reads, and typing a wrong digit changes the match.
- [ ] **Step 9:** Commit: "Add the comic confirm card".

### Task 8: Docs

**Files:**
- Modify: `README.md` ("What it does": one bullet on ＋ Add and scanning; Comics: barcodes can be scanned with the camera)
- Modify: `docs/design/comics.md` (non-goal "No camera scanning on the Mac" → `~~…~~` with "Changed 2026-12-08: see scan-and-add.md")
- Modify: `DEVLOG.md` (session entry)
- Modify: `docs/design/scan-and-add.md` (Status: built)

- [ ] **Step 1:** Make the edits in Pedro's voice.
- [ ] **Step 2:** Run the kit suite and the app build. Expected: pass, no new warnings.
- [ ] **Step 3:** Commit: "Document scanning and adding from the window".
