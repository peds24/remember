import XCTest

/// "Where you left off": the main window with nothing open, and the empty
/// command bar.
final class PickUpChecks: RememberUITestCase {
    @MainActor var pickUpTitle: XCUIElement { window.staticTexts["pickUpTitle"] }
    @MainActor var cards: XCUIElementQuery { window.descendants(matching: .any).matching(identifier: "pickUpCard") }

    /// A sample book, then back to nothing open.
    @MainActor func sampleBookThenPickUp() {
        openWindow()
        addSampleBook()
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5))
        window.buttons["sidebarPickUp"].click()
        XCTAssert(pickUpTitle.waitForExistence(timeout: 5), "the sidebar row didn't go back")
    }

    @MainActor func testNothingOnTheGo() {
        openWindow()
        XCTAssert(pickUpTitle.waitForExistence(timeout: 5))
        XCTAssertEqual(pickUpTitle.value as? String, "Nothing on the go")
        tap("＋ Add a book")
        XCTAssert(window.textFields["addSearchField"].waitForExistence(timeout: 5), "＋ Add a book didn't open add")
    }

    @MainActor func testACardForASampleBook() {
        sampleBookThenPickUp()
        XCTAssertEqual(pickUpTitle.value as? String, "Where you left off")
        // The card's text is inside its button, so it's the button's label.
        let card = window.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Test Book, '")).firstMatch
        XCTAssert(card.waitForExistence(timeout: 5), "no card for the sample book")
        XCTAssert(card.label.contains("No entries yet"), "card: \(card.label)")
        let action = window.buttons["pickUpAction"]
        XCTAssertEqual(action.label, "Start")
        shot("Where you left off")
        action.click()
        XCTAssert(window.textViews["entryEditor"].waitForExistence(timeout: 5), "Start didn't open a new entry")
    }

    @MainActor func testTheCardOpensTheBook() {
        sampleBookThenPickUp()
        let title = window.buttons.matching(NSPredicate(format: "label CONTAINS 'Test Book'")).firstMatch
        XCTAssert(title.waitForExistence(timeout: 5))
        title.click()
        XCTAssert(button("New entry").waitForExistence(timeout: 5), "the card didn't open the book")
    }

    @MainActor func testTheEmptyBarListsTheBook() {
        sampleBookThenPickUp()
        debug("Show Command Bar")
        let row = app.dialogs.firstMatch.staticTexts["Test Book"]
        XCTAssert(row.waitForExistence(timeout: 5), "the empty bar doesn't list the book")
        app.typeKey(.return, modifierFlags: [])
        // remember on a book with no entries opens the book.
        XCTAssert(button("New entry").waitForExistence(timeout: 5) || window.textViews["entryEditor"].exists,
                  "Return didn't open the book")
    }

    @MainActor func testCommandZeroGoesBack() {
        openWindow()
        addSampleBook()
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(pickUpTitle.exists)
        app.typeKey("0", modifierFlags: .command)
        XCTAssert(pickUpTitle.waitForExistence(timeout: 5), "⌘0 didn't go back")
    }
}
