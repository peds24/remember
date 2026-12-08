import XCTest

/// Checks 12 (hotkey), 16 (data location after a rebuild) and 17 (open at
/// login, the part that doesn't need a logout).
final class SystemChecks: RememberUITestCase {
    /// These change real settings (the hotkey, the login item), so they
    /// only run when asked for.
    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["REMEMBER_LIVE_CHECKS"] == "1",
                          "Set TEST_RUNNER_REMEMBER_LIVE_CHECKS=1 to run the live checks (see CONTRIBUTING)")
        try super.setUpWithError()
    }

    @MainActor var barDialog: XCUIElement { app.dialogs.firstMatch }

    @MainActor func openGeneralSettings() -> XCUIElement {
        // Typing with only the command bar on screen crashes the runner,
        // so the main window comes first.
        openWindow()
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows["com_apple_SwiftUI_Settings_window"]
        let general = settings.toolbars.buttons["General"]
        XCTAssert(general.waitForExistence(timeout: 5), "no General tab")
        general.click()
        return settings
    }

    /// Check 12, part 1: record ⌃⌥M as the hotkey. Part 2 puts ⌃⌥R back.
    @MainActor func testCheck12aRecordHotkey() {
        record("m")
    }

    @MainActor func record(_ key: String) {
        let settings = openGeneralSettings()
        let recorder = settings.searchFields.firstMatch
        XCTAssert(recorder.waitForExistence(timeout: 5), "no recorder")
        recorder.click()
        app.typeKey(key, modifierFlags: [.control, .option])
        sleep(1)
        print("12 recorder: \(recorder.value as? String ?? "")")
        XCTAssertEqual(recorder.value as? String, "⌃⌥" + key.uppercased())
    }

    /// Check 12, part 2 (after a relaunch): ⌃⌥M opens the bar, ⌃⌥R doesn't.
    @MainActor func testCheck12bNewHotkeyAfterRelaunch() {
        openWindow()
        if barDialog.exists { app.typeKey(.escape, modifierFlags: []) }
        XCTAssert(barDialog.waitForNonExistence(timeout: 3))
        app.typeKey("m", modifierFlags: [.control, .option])
        XCTAssert(barDialog.waitForExistence(timeout: 3), "⌃⌥M didn't open the bar")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssert(barDialog.waitForNonExistence(timeout: 3))
        openWindow()
        app.typeKey("r", modifierFlags: [.control, .option])
        XCTAssertFalse(barDialog.waitForExistence(timeout: 2), "⌃⌥R still opens the bar")
        record("r")
    }

    /// Check 17, without the logout: turning "Open at login" on shows
    /// Enabled or Needs approval, and turning it off again shows Off.
    @MainActor func testCheck17OpenAtLoginStatus() {
        let settings = openGeneralSettings()
        // Its label sits beside it, and it's the only switch in General.
        let toggle = settings.switches.firstMatch
        XCTAssert(toggle.waitForExistence(timeout: 5), "no Open at login toggle")
        let status = { () -> String in
            settings.staticTexts.allElementsBoundByIndex.compactMap { $0.value as? String }
                .first { ["Enabled", "Needs approval", "Off"].contains($0) } ?? "(none)"
        }
        print("17 before: \(status())")
        toggle.click()
        sleep(2)
        let on = status()
        print("17 on: \(on)")
        XCTAssert(on == "Enabled" || on == "Needs approval", "status: \(on)")
        if on == "Enabled" { toggle.click() }
        sleep(2)
        print("17 after: \(status())")
    }
}

/// Check 16: launches like a normal Debug run, with no test arguments, so it
/// uses `Remember-Debug.store` and the real keychain. Run part 1, change any
/// line, rebuild, then run part 2.
final class RebuildChecks: RememberUITestCase {
    static let title = "Check 16 Book"

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["REMEMBER_LIVE_CHECKS"] == "1",
                          "Set TEST_RUNNER_REMEMBER_LIVE_CHECKS=1 to run the live checks (see CONTRIBUTING)")
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = []
        app.launch()
    }

    /// Part 1: add a book and quit. The runner then rebuilds with a changed
    /// line before part 2.
    @MainActor func testCheck16aAddBook() {
        openWindow()
        addSampleBook()
        tabs.firstMatch.click()
        let sample = tabs.matching(NSPredicate(format: "label CONTAINS 'Test Book'")).firstMatch
        XCTAssert(sample.waitForExistence(timeout: 5))
        sample.click()
        renameSelected(to: Self.title)
        XCTAssert(hasText(Self.title))
        app.typeKey("q", modifierFlags: .command)
        XCTAssert(app.wait(for: .notRunning, timeout: 10), "didn't quit")
    }

    /// Part 2, after the rebuild: the book is still there. Then it's deleted.
    @MainActor func testCheck16bStillThereAfterRebuild() {
        openWindow()
        let tab = tabs.matching(NSPredicate(format: "label CONTAINS %@", Self.title)).firstMatch
        XCTAssert(tab.waitForExistence(timeout: 5), "the book is gone after the rebuild")
        tab.click()
        shot("16: after rebuild")
        tap("Delete book")
        let delete = app.buttons.matching(NSPredicate(format: "label == 'Delete'")).firstMatch
        XCTAssert(delete.waitForExistence(timeout: 3))
        delete.click()
        XCTAssert(tab.waitForNonExistence(timeout: 5), "couldn't clean up the book")
    }
}
