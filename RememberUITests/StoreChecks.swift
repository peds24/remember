import XCTest

/// Checks that need a store file on disk: a relaunch (9) and a broken store
/// (18). Each test uses its own file in the runner's temp folder.
final class StoreChecks: RememberUITestCase {
    static let folder = FileManager.default.temporaryDirectory
        .appendingPathComponent("RememberUITests-\(UUID().uuidString)", isDirectory: true)

    override var extraArguments: [String] { [] }

    override func setUpWithError() throws {
        continueAfterFailure = false
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        if let app, app.state != .notRunning { app.terminate() }
        try? FileManager.default.removeItem(at: Self.folder)
    }

    @MainActor func launch(store: URL) {
        app.launchArguments = ["-uiStorePath", store.path, "-uiTesting"]
        app.launch()
    }

    /// Check 9: a book, an entry, and its stopping point survive a quit and
    /// relaunch.
    @MainActor func testCheck09Relaunch() {
        let store = Self.folder.appendingPathComponent("Relaunch.store")
        launch(store: store)
        addSampleBook()
        openWindow()
        tabs.firstMatch.click()
        bar("write test")
        write("Still here after a relaunch.")
        stopAt(142)
        app.typeKey("q", modifierFlags: .command)
        XCTAssert(app.wait(for: .notRunning, timeout: 10), "didn't quit")

        launch(store: store)
        openWindow()
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5), "the book is gone")
        tabs.firstMatch.click()
        XCTAssert(stats.hasPrefix("page 142"), "stats: \(stats)")
        XCTAssert(row(containing: "Still here after a relaunch.").exists, "the entry is gone")
        shot("check 9: after relaunch")
    }

    /// Check 18: a store that isn't a store shows the alert and is left alone.
    @MainActor func testCheck18BrokenStore() throws {
        let store = Self.folder.appendingPathComponent("Broken.store")
        let junk = "this is not a database\n"
        try junk.write(to: store, atomically: true, encoding: .utf8)
        launch(store: store)

        let alert = app.dialogs.firstMatch
        XCTAssert(alert.waitForExistence(timeout: 10), "no alert")
        let texts = alert.staticTexts.allElementsBoundByIndex.map { ($0.value as? String) ?? $0.label }
        print("CHECK 18 alert: \(texts)")
        XCTAssert(texts.contains("Remember couldn't open your notes"), "texts: \(texts)")
        XCTAssert(texts.contains { $0.contains(store.path) }, "no path in: \(texts)")
        XCTAssert(alert.buttons["Show in Finder"].exists)
        alert.buttons["Quit"].click()
        XCTAssert(app.wait(for: .notRunning, timeout: 10), "didn't quit")
        XCTAssertEqual(try String(contentsOf: store, encoding: .utf8), junk, "the file was changed")
    }
}
