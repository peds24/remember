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

    // MARK: Add by hand is the fallback

    @MainActor var addByHand: XCUIElement { window.buttons["addByHand"] }

    @MainActor func testResultsOfferAddByHandOnlyAsANote() {
        openWindow()
        bar("add project hail mary")
        let result = window.buttons.matching(NSPredicate(format: "label CONTAINS 'Project Hail Mary'")).firstMatch
        XCTAssert(result.waitForExistence(timeout: 25), "no results")
        XCTAssert(window.groups["searchResults"].exists || window.otherElements["searchResults"].exists,
                  "the results aren't in their own box")
        XCTAssert(addByHand.exists)
        XCTAssertEqual(addByHand.label, "Not in the list? Add it by hand")
        shot("Results box")
    }

    @MainActor func testNothingFoundOffersAddByHand() {
        openWindow()
        bar("add zzqx vvkj pplm")
        XCTAssert(hasText("Nothing found", timeout: 25))
        XCTAssertEqual(addByHand.label, "Add by hand")
    }

    @MainActor func testAnEmptySearchHasNoAddByHand() {
        openWindow()
        window.buttons["sidebarAdd"].click()
        XCTAssert(searchField.waitForExistence(timeout: 5))
        XCTAssertFalse(addByHand.exists, "Add by hand shows before any search")
    }
}

extension XCUIElement {
    var hasKeyboardFocus: Bool { (value(forKey: "hasKeyboardFocus") as? Bool) ?? false }
}
