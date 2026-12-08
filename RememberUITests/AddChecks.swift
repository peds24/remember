import XCTest

/// ＋ Add in the sidebar, ⌘N, and the add screen's search box.
final class AddChecks: RememberUITestCase {
    @MainActor var searchField: XCUIElement { window.textFields["addSearchField"] }

    @MainActor func testAddButtonOpensAnEmptySearch() {
        openWindow()
        window.buttons["sidebarAdd"].click()
        XCTAssert(searchField.waitForExistence(timeout: 5), "no search box")
        XCTAssertEqual(searchField.value as? String ?? "", "")
        XCTAssertTrue(searchField.hasKeyboardFocus, "the search box isn't focused")
        XCTAssertFalse(hasText("Nothing found"), "an empty add screen says Nothing found")
    }

    @MainActor func testSearchFromTheBox() {
        openWindow()
        window.buttons["sidebarAdd"].click()
        XCTAssert(searchField.waitForExistence(timeout: 5))
        searchField.typeText("9780593135204\r")
        let result = window.buttons.matching(NSPredicate(format: "label CONTAINS 'Project Hail Mary'")).firstMatch
        XCTAssert(result.waitForExistence(timeout: 25), "no result for the ISBN")
    }

    @MainActor func testCommandNOpensAdd() {
        openWindow()
        app.typeKey("n", modifierFlags: .command)
        XCTAssert(searchField.waitForExistence(timeout: 5), "⌘N didn't open the add screen")
    }

    @MainActor func testBarSearchFillsTheBox() {
        openWindow()
        bar("add dune")
        XCTAssert(searchField.waitForExistence(timeout: 25))
        XCTAssertEqual(searchField.value as? String, "dune")
    }
}

extension XCUIElement {
    var hasKeyboardFocus: Bool { (value(forKey: "hasKeyboardFocus") as? Bool) ?? false }
}
