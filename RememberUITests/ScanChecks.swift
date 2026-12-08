import XCTest

/// The scanner, fed a drawn barcode through `-uiScanImage` instead of a
/// camera. Each test draws its own image into the temp folder.
final class ScanChecks: RememberUITestCase {
    var image: URL?

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        try super.tearDownWithError()
        if let image { try? FileManager.default.removeItem(at: image) }
    }

    /// Launches with a drawn barcode, opens the window, and opens the scanner.
    @MainActor func scan(_ ean13: String, addOn: String? = nil) throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("scan-\(ean13)-\(addOn ?? "none")-\(UUID().uuidString).png")
        try BarcodeImage.png(ean13: ean13, addOn: addOn).write(to: url)
        image = url
        app.launchArguments = ["-uiTesting", "-uiScanImage", url.path]
        app.launch()
        openWindow()
        window.buttons["Scan a barcode"].click()
    }

    @MainActor var scanSheet: XCUIElement { window.sheets.firstMatch }

    @MainActor func testScanningAnISBNSearchesIt() throws {
        try scan("9780593135204")
        let field = window.textFields["addSearchField"]
        XCTAssert(scanSheet.waitForNonExistence(timeout: 10), "the scanner stayed open")
        XCTAssert(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "9780593135204")
        let result = window.buttons.matching(NSPredicate(format: "label CONTAINS 'Project Hail Mary'")).firstMatch
        XCTAssert(result.waitForExistence(timeout: 25), "no result for the scanned ISBN")
    }

    @MainActor func testOtherBarcodeShowsAHint() throws {
        try scan("9771234567003")
        let hint = scanSheet.staticTexts["That's not a book or comic barcode"]
        XCTAssert(hint.waitForExistence(timeout: 10), "no hint")
        XCTAssert(scanSheet.exists, "the scanner closed")
    }

    @MainActor func testCancelClosesTheSheet() throws {
        try scan("9771234567003")
        XCTAssert(scanSheet.waitForExistence(timeout: 5))
        scanSheet.buttons["Cancel"].click()
        XCTAssert(scanSheet.waitForNonExistence(timeout: 5), "Cancel didn't close the scanner")
    }

    /// Under -uiTesting there's no Metron login, so the card shows what it
    /// read and the no-login message. The found-issue card is MetronChecks'.
    @MainActor func testComicWithNoLoginShowsTheProblem() throws {
        try scan("0761941385846", addOn: "00111")
        let addOn = scanSheet.textFields["addOnField"]
        XCTAssert(addOn.waitForExistence(timeout: 15), "no confirm card")
        XCTAssertEqual(addOn.value as? String, "00111")
        XCTAssertEqual(scanSheet.textFields["upcField"].value as? String, "761941385846")
        XCTAssert(scanSheet.staticTexts["Single issues need a Metron login"].waitForExistence(timeout: 10),
                  "no login message")
    }

    /// Neuromancer (Ace, 2000) has no cover on Open Library's record for its
    /// ISBN. After the scan adds it, a photo of the cover is offered, and the
    /// "photo" (the drawn image, standing in for the camera) is saved.
    /// Needs the network. If Google ever has this edition's cover, there's
    /// nothing to offer and this check doesn't apply.
    @MainActor func testScannedBookWithNoCoverOffersAPhoto() throws {
        try scan("9780441007462")
        let result = window.buttons.matching(NSPredicate(format: "label CONTAINS 'Neuromancer'")).firstMatch
        XCTAssert(result.waitForExistence(timeout: 25), "no result for the scanned ISBN")
        result.click()
        if button("Add").waitForExistence(timeout: 5) { tap("Add") }
        let photo = button("Take a photo of the cover")
        XCTAssert(photo.waitForExistence(timeout: 15), "no photo offer")
        photo.click()
        let take = window.sheets.buttons["Take photo"]
        XCTAssert(take.waitForExistence(timeout: 5), "no cover photo sheet")
        sleep(1)
        take.click()
        XCTAssert(photo.waitForNonExistence(timeout: 5), "the photo offer stayed after taking one")
        shot("Cover photo saved")
    }
}
