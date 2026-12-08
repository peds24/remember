import XCTest

/// Comics manual checks that don't need a Metron login: a series added by
/// hand, plus the Debug menu's stub issue lists.
final class ComicsChecks: RememberUITestCase {
    @MainActor var barDialog: XCUIElement { app.dialogs.firstMatch }

    @MainActor func barSays(_ part: String, timeout: TimeInterval = 3) -> Bool {
        barDialog.staticTexts.matching(NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@", part, part))
            .firstMatch.waitForExistence(timeout: timeout)
    }

    @MainActor func barTexts() -> [String] {
        barDialog.staticTexts.allElementsBoundByIndex.map { ($0.value as? String) ?? $0.label }
    }

    /// Adds a series by hand from the add screen and lands on its tab.
    @MainActor func addManualSeries(_ name: String) {
        openWindow()
        bar("add \(name)")
        tap("Add by hand", timeout: 25)
        let series = window.radioButtons["Series"]
        XCTAssert(series.waitForExistence(timeout: 5))
        series.click()
        let field = window.textFields["titleField"]
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeText(name)
        tap("Save")
        for answer in ["Not now", "Add anyway"] where button(answer).waitForExistence(timeout: 2) {
            tap(answer)
        }
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5), "no series tab")
        tabs.firstMatch.click()
    }

    @MainActor func acceptSuggestedIssue() {
        let field = window.textFields["issueField"]
        XCTAssert(field.waitForExistence(timeout: 5))
        field.click()
        field.typeKey(.tab, modifierFlags: [])
    }

    @MainActor func bannerText() -> String {
        let texts = window.staticTexts.matching(NSPredicate(
            format: "value CONTAINS ' is out' OR value CONTAINS 'comes out' OR value CONTAINS 'no date yet'"))
        guard texts.firstMatch.waitForExistence(timeout: 5) else { return "(no banner)" }
        return texts.firstMatch.value as? String ?? ""
    }

    /// M3 and M4: the next-issue banner after accepting the suggested issue.
    @MainActor func testM3NextOut() {
        addManualSeries("Saga")
        debug("Load stub issue list (next out)")
        tap("New entry")
        acceptSuggestedIssue()
        let banner = bannerText()
        print("M3 banner: \(banner)")
        shot("M3: banner")
        XCTAssert(banner.contains("is out. Start it?"), "banner: \(banner)")
        tap("Start")
        let field = window.textFields["issueField"]
        XCTAssert(field.waitForExistence(timeout: 5))
        print("M3 next placeholder: \(field.placeholderValue ?? "")")
        shot("M3: started next")
    }

    @MainActor func testM4NextLater() {
        addManualSeries("Saga")
        debug("Load stub issue list (next later)")
        tap("New entry")
        acceptSuggestedIssue()
        let banner = bannerText()
        print("M4 banner: \(banner)")
        shot("M4: banner")
        XCTAssert(banner.contains("comes out"), "banner: \(banner)")
    }

    /// M5: an older issue doesn't move the stop back; deleting the mark does.
    @MainActor func testM5FurthestIssue() {
        addManualSeries("Saga")
        bar("mark saga #14")
        XCTAssert(barSays("Marked #14"), "bar: \(barTexts())")
        app.typeKey(.escape, modifierFlags: [])
        bar("mark saga #15")
        XCTAssert(barSays("Marked #15"), "bar: \(barTexts())")
        app.typeKey(.escape, modifierFlags: [])
        openWindow()
        tabs.firstMatch.click()
        tap("New entry")
        let field = window.textFields["issueField"]
        XCTAssert(field.waitForExistence(timeout: 5))
        field.click()
        field.typeText("14\r")
        write("Went back to 14.")
        XCTAssert(stats.contains("#15"), "stats: \(stats)")

        let sidebar = window.outlines.firstMatch
        sidebar.disclosureTriangles["NSOutlineViewDisclosureButtonKey"].firstMatch.click()
        let mark = sidebar.staticTexts
            .matching(NSPredicate(format: "label BEGINSWITH 'Read #15' OR value BEGINSWITH 'Read #15'")).firstMatch
        XCTAssert(mark.waitForExistence(timeout: 3), "no #15 mark in the sidebar")
        mark.rightClick()
        app.menuItems["Delete mark"].click()
        sleep(1)
        XCTAssert(stats.contains("#14"), "stats: \(stats)")
        shot("M5: back to 14")
    }

    /// M7 (by hand): a stopped series added again is a possible duplicate;
    /// opening it and resuming keeps the place. The Metron version, with
    /// "You stopped this at #N", needs a login.
    @MainActor func testM7StoppedSeriesByHand() {
        addManualSeries("Saga")
        bar("mark saga #3")
        app.typeKey(.escape, modifierFlags: [])
        openWindow()
        tabs.firstMatch.click()
        tap("Stop reading")
        if window.sheets.buttons["Stop reading"].waitForExistence(timeout: 3) {
            window.sheets.buttons["Stop reading"].click()
        } else {
            app.buttons.matching(NSPredicate(format: "label == 'Stop reading'")).allElementsBoundByIndex.last?.click()
        }
        XCTAssert(tabs.firstMatch.waitForNonExistence(timeout: 5))
        bar("add saga")
        tap("Add by hand", timeout: 25)
        window.radioButtons["Series"].click()
        let field = window.textFields["titleField"]
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeText("Saga")
        tap("Save")
        XCTAssert(hasText("Possible duplicate: Saga", timeout: 5))
        shot("M7: possible duplicate")
        tap("Open existing")
        tap("Resume")
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5), "not back under Reading")
        XCTAssert(stats.contains("#3"), "stats: \(stats)")
    }

    /// M8: mark from the bar says what's next.
    @MainActor func testM8MarkSeries() {
        addManualSeries("Saga")
        debug("Load stub issue list (next out)")
        bar("mark saga")
        sleep(1)
        print("M8 bar: \(barTexts())")
        XCTAssert(barSays("Marked #1"), "bar: \(barTexts())")
    }

    /// M10: marks on a book.
    @MainActor func testM10MarkBook() {
        addSampleBook()
        openWindow()
        tabs.firstMatch.click()
        renameSelected(to: "Dune")

        bar("mark dune")
        XCTAssert(barSays("type the page: mark dune 142"), "bar: \(barTexts())")
        app.typeKey(.escape, modifierFlags: [])

        bar("mark dune 142")
        XCTAssert(barSays("Marked page 142"), "bar: \(barTexts())")
        app.typeKey(.escape, modifierFlags: [])
        openWindow()
        tabs.firstMatch.click()
        XCTAssert(stats.hasPrefix("page 142"), "stats: \(stats)")

        bar("write dune")
        write("Unfinished.")
        bar("mark dune 150")
        XCTAssert(sheet.waitForExistence(timeout: 5), "no sheet before the mark")
        let field = sheet.textFields["sheetField"]
        field.click()
        field.typeText("145")
        sheet.buttons["Save"].click()
        XCTAssert(sheet.waitForNonExistence(timeout: 5))
        tabs.firstMatch.click()
        XCTAssert(stats.hasPrefix("page 150"), "stats: \(stats)")
        shot("M10: marked after the sheet")
    }
}

/// M6: a collected edition by ISBN, through Open Library (no login).
final class CollectedEditionCheck: RememberUITestCase {
    @MainActor func testM6CollectedEdition() {
        openWindow()
        debug("Add by code…")
        let code = app.windows["Add by Code"].textFields.firstMatch
        XCTAssert(code.waitForExistence(timeout: 5))
        code.click()
        code.typeText("9781607066019\r")
        // Pick the first result, if the lookup shows a list.
        let results = window.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'saga'"))
        XCTAssert(results.firstMatch.waitForExistence(timeout: 25), "no result for the ISBN")
        if !window.checkBoxes["Comic (collected edition)"].exists { results.firstMatch.click() }
        let comic = window.checkBoxes["Comic (collected edition)"]
        XCTAssert(comic.waitForExistence(timeout: 5), "no comic toggle")
        if (comic.value as? Int) != 1 { comic.click() }
        XCTAssertEqual(comic.value as? Int, 1, "the comic toggle didn't turn on")
        tap("Add")
        for answer in ["Not now"] where button(answer).waitForExistence(timeout: 2) { tap(answer) }
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5), "no tab")
        tabs.firstMatch.click()
        // The tab's book.pages icon sits inside its button, which hides it
        // from the runner, so this one is checked on the screenshot.
        shot("M6: collected edition")
        print("M6 stats: \(stats)")
    }
}
