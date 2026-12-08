import XCTest

/// Checks that need my real Metron login (M1, M2, M7 with Metron, M9). These
/// launch without `-uiTesting`, so the app reads the keychain. The library
/// is still a throwaway store in the runner's temp folder. They talk to
/// metron.cloud, so they're slow and need the network.
final class MetronChecks: RememberUITestCase {
    /// Absolute Batman #1, first printing, cover A.
    static let upc = "76194138584600111"

    let store = FileManager.default.temporaryDirectory
        .appendingPathComponent("RememberMetron-\(UUID().uuidString).store")

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["REMEMBER_LIVE_CHECKS"] == "1",
                          "Set TEST_RUNNER_REMEMBER_LIVE_CHECKS=1 to run the live checks (see CONTRIBUTING)")
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiStorePath", store.path]
        app.launch()
    }

    override func tearDownWithError() throws {
        if let app, app.state != .notRunning { app.terminate() }
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(atPath: store.path + suffix)
        }
    }

    @MainActor var barDialog: XCUIElement { app.dialogs.firstMatch }

    @MainActor func barTexts() -> [String] {
        barDialog.staticTexts.allElementsBoundByIndex.map { ($0.value as? String) ?? $0.label }
    }

    /// Debug → Add by code, then picks the issue Metron found (CUJ 1: "I
    /// confirm").
    @MainActor func addByCode(_ code: String) {
        debug("Add by code…")
        let field = app.windows["Add by Code"].textFields.firstMatch
        XCTAssert(field.waitForExistence(timeout: 5))
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeText(code + "\r")
        let issue = window.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Absolute Batman #1'")).firstMatch
        XCTAssert(issue.waitForExistence(timeout: 30), "Metron found nothing")
        print("Found: \(issue.label)")
        issue.click()
    }

    /// M1: the saved login is read back and works; Google's key works too.
    @MainActor func testM1Accounts() {
        // Typing with only the command bar on screen crashes the runner,
        // so the main window comes first.
        openWindow()
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows["com_apple_SwiftUI_Settings_window"]
        let accounts = settings.toolbars.buttons["Accounts"]
        XCTAssert(accounts.waitForExistence(timeout: 5), "no Accounts tab")
        accounts.click()
        // The labels sit beside the fields, so the one plain text field is
        // the Metron username.
        let user = settings.textFields.firstMatch
        XCTAssert(user.waitForExistence(timeout: 5))
        XCTAssertFalse((user.value as? String ?? "").isEmpty, "the Metron username didn't load")
        let checks = settings.buttons.matching(identifier: "Check").allElementsBoundByIndex
        XCTAssertEqual(checks.count, 2)
        for check in checks { check.click() }
        let works = settings.staticTexts.matching(NSPredicate(format: "value == 'Works'"))
        let deadline = Date().addingTimeInterval(30)
        while works.count < 2, Date() < deadline { sleep(1) }
        // Google's row sits above Metron's, so sorting by height names them.
        let results = settings.staticTexts.allElementsBoundByIndex
            .compactMap { text in (text.value as? String).map { (text.frame.minY, $0) } }
            .filter { _, value in ["Works", "Metron", "Google", "Couldn", "Fill", "No key"].contains(where: value.hasPrefix) }
            .sorted { $0.0 < $1.0 }
            .map(\.1)
        print("M1 results: \(results)")
        XCTAssertEqual(works.count, 2, "results: \(results)")
    }

    /// M2: a UPC makes the series tab, asks about #1, and marks it read.
    @MainActor func testM2AddByUPC() {
        openWindow()
        addAbsoluteBatmanReadingOne()
        shot("M2: overview")
        XCTAssert(hasText("Read #1"), "no Read #1 on the overview")
    }

    @MainActor func addAbsoluteBatmanReadingOne() {
        addByCode(Self.upc)
        let question = window.staticTexts["Write about #1 now?"]
        XCTAssert(question.waitForExistence(timeout: 15), "no 'Write about #1 now?'")
        shot("M2: write about #1")
        tap("Just mark it read")
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5), "no series tab")
        tabs.firstMatch.click()
    }

    /// M9: a mark at an annual lands at its place in the list.
    @MainActor func testM9Annual() {
        openWindow()
        addAbsoluteBatmanReadingOne()
        bar("mark absolute batman #annual 1")
        sleep(2)
        print("M9 bar: \(barTexts())")
        app.typeKey(.escape, modifierFlags: [])
        openWindow()
        tabs.firstMatch.click()
        print("M9 stats: \(stats)")
        shot("M9: after the annual mark")
    }

    /// M7 with Metron: stop the series, add it again by UPC, and resume.
    @MainActor func testM7StoppedMetronSeries() {
        openWindow()
        addAbsoluteBatmanReadingOne()
        tap("Stop reading")
        if window.sheets.buttons["Stop reading"].waitForExistence(timeout: 3) {
            window.sheets.buttons["Stop reading"].click()
        } else {
            app.buttons.matching(NSPredicate(format: "label == 'Stop reading'")).allElementsBoundByIndex.last?.click()
        }
        XCTAssert(tabs.firstMatch.waitForNonExistence(timeout: 5), "still a tab after stopping")
        addByCode(Self.upc)
        XCTAssert(hasText("You stopped this at #1", timeout: 30), "no 'You stopped this at #1'")
        shot("M7: stopped at")
        tap("Resume")
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5), "not back under Reading")
        tabs.firstMatch.click()
        print("M7 stats: \(stats)")
        XCTAssert(hasText("Read #1"), "the mark didn't survive")
    }

    /// M11: scanning a comic finds the issue, and "Add #1" adds the series.
    @MainActor func testM11ScanAComic() throws {
        let image = FileManager.default.temporaryDirectory.appendingPathComponent("m11-\(UUID().uuidString).png")
        try BarcodeImage.png(ean13: "0761941385846", addOn: "00111").write(to: image)
        defer { try? FileManager.default.removeItem(at: image) }
        app.terminate()
        app.launchArguments = ["-uiStorePath", store.path, "-uiScanImage", image.path]
        app.launch()
        openWindow()
        window.buttons["Scan a barcode"].click()
        let sheet = window.sheets.firstMatch
        let add = sheet.buttons["Add #1"]
        XCTAssert(add.waitForExistence(timeout: 30), "no 'Add #1' on the card")
        shot("M11: confirm card")
        add.click()
        XCTAssert(window.staticTexts["Write about #1 now?"].waitForExistence(timeout: 15), "no 'Write about #1 now?'")
    }

    /// GCD finds a DC trade by ISBN: its real title, what it collects, and
    /// the comic choice already on. Uses up to 2 of GCD's 30 requests an hour.
    @MainActor func testGCDTradeByISBN() {
        openWindow()
        bar("add 9781799501176")
        let result = window.buttons.matching(NSPredicate(format: "label CONTAINS 'Gargoyle of Gotham'")).firstMatch
        XCTAssert(result.waitForExistence(timeout: 30), "no result for the trade's ISBN")
        XCTAssert(result.label.contains("Collects"), "no Collects line: \(result.label)")
        shot("GCD trade result")
        result.click()
        let comic = window.checkBoxes["Comic (collected edition)"]
        XCTAssert(comic.waitForExistence(timeout: 5), "no unit step")
        XCTAssertEqual(comic.value as? Int, 1, "the comic choice isn't on")
    }

    /// A typo still finds the series, closest first.
    @MainActor func testTypoSearch() {
        openWindow()
        bar("add absolute batmn")
        let series = window.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Absolute Batman'")).firstMatch
        XCTAssert(series.waitForExistence(timeout: 30), "Absolute Batman isn't in the results")
        // The first row under "Series" is the closest match.
        let rows = window.groups["searchResults"].buttons.allElementsBoundByIndex
        XCTAssert(rows.first?.label.hasPrefix("Absolute Batman") == true, "first: \(rows.first?.label ?? "none")")
        shot("Typo search")
    }
}
