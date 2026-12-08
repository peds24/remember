import XCTest

/// Launches the debug app with an empty, in-memory library, and drives it
/// through the Debug menu and the command bar.
@MainActor
class RememberUITestCase: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"] + extraArguments
        app.launch()
    }

    override func tearDownWithError() throws {
        if let app, app.state != .notRunning { app.terminate() }
    }

    var extraArguments: [String] { [] }

    @MainActor var window: XCUIElement { app.windows.matching(identifier: "main").firstMatch }
    @MainActor var tabs: XCUIElementQuery { window.buttons.matching(identifier: "binderTab") }
    @MainActor var sheet: XCUIElement { window.sheets.firstMatch }

    @MainActor func debug(_ item: String) {
        let menu = app.menuBars.menuBarItems["Debug"]
        menu.click()
        // Scoped to the Debug menu: File has its own "Add Book…".
        menu.menuItems[item].click()
    }

    /// Types a command in the bar and presses Return.
    @MainActor func bar(_ command: String) {
        debug("Show Command Bar")
        app.typeText(command + "\r")
    }

    @MainActor func openWindow() {
        debug("Open Main Window")
        XCTAssert(window.waitForExistence(timeout: 5))
    }

    @MainActor var stats: String {
        let bar = window.staticTexts["statsBar"]
        _ = bar.waitForExistence(timeout: 3)
        return bar.value as? String ?? bar.label
    }

    /// Types into the entry's editor.
    @MainActor func write(_ text: String) {
        let editor = window.textViews.firstMatch
        XCTAssert(editor.waitForExistence(timeout: 5))
        editor.click()
        editor.typeText(text)
    }

    @MainActor var editorText: String {
        window.textViews.firstMatch.value as? String ?? ""
    }

    /// Types a page in the footer's "Stopped at" field and presses Return.
    @MainActor func stopAt(_ page: Int) {
        let field = window.textFields["stoppedAtField"]
        XCTAssert(field.waitForExistence(timeout: 5))
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeText("\(page)\r")
    }

    /// The tab that isn't selected, when there are two.
    @MainActor var otherTab: XCUIElement {
        tabs.allElementsBoundByIndex.first { !$0.isSelected } ?? tabs.firstMatch
    }

    /// Clicks by position, for elements the runner wrongly calls not
    /// hittable. If something really covers it, the click lands there and
    /// the check fails on what happens next.
    @MainActor func press(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
    }

    /// Opens the collapsed Finished section in the sidebar and clicks a book
    /// in it.
    @MainActor func openFinished(_ title: String) {
        let sidebar = window.outlines.firstMatch
        let row = sidebar.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        if !row.waitForExistence(timeout: 1) {
            // The section's Show triangle only appears on hover.
            sidebar.staticTexts["Finished"].hover()
            let show = sidebar.disclosureTriangles["NSOutlineViewShowHideButtonKey"]
            if show.waitForExistence(timeout: 3) { press(show) }
        }
        XCTAssert(row.waitForExistence(timeout: 3), "\(title) isn't under Finished")
        row.click()
    }

    /// An overview row, whose label holds the date, kind, stop, and first line.
    @MainActor func row(containing part: String) -> XCUIElement {
        window.buttons.matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    /// A button by its label, leaving out the sidebar's "Add", which every
    /// screen shows.
    @MainActor func button(_ label: String) -> XCUIElement {
        window.buttons.matching(NSPredicate(format: "label == %@ AND identifier != 'sidebarAdd'", label)).firstMatch
    }

    @MainActor func tap(_ label: String, timeout: TimeInterval = 5) {
        let element = button(label)
        XCTAssert(element.waitForExistence(timeout: timeout), "no button \(label)")
        element.click()
    }

    @MainActor func text(containing part: String) -> XCUIElement {
        window.staticTexts.containing(NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@", part, part))
            .firstMatch
    }

    @MainActor func hasText(_ part: String, timeout: TimeInterval = 3) -> Bool {
        window.staticTexts.matching(NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@", part, part))
            .firstMatch.waitForExistence(timeout: timeout)
    }

    /// Renames the selected book from its overview.
    @MainActor func renameSelected(to title: String) {
        tap("Edit book")
        let field = sheet.textFields["titleField"]
        XCTAssert(field.waitForExistence(timeout: 5))
        field.doubleClick()
        field.typeKey("a", modifierFlags: .command)
        field.typeText(title)
        sheet.buttons["Save"].click()
    }

    @MainActor func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: window.exists ? window.screenshot() : app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// "Add by hand" (no results) or "Not in the list? Add it by hand".
    @MainActor func addByHand(timeout: TimeInterval) {
        let button = window.buttons["addByHand"]
        XCTAssert(button.waitForExistence(timeout: timeout), "no Add by hand")
        button.click()
    }

    @MainActor func addSampleBook() {
        debug("Add Sample Book")
    }
}
