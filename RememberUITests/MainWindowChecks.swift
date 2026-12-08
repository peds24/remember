import XCTest

/// v1-core manual checks 3-8, 14, and 15, run against an empty library.
final class MainWindowChecks: RememberUITestCase {
    /// Check 3: add by hand.
    @MainActor func testCheck03AddByHand() {
        openWindow()
        debug("Add Book…")
        tap("Add by hand", timeout: 20)
        let title = window.textFields["titleField"]
        XCTAssert(title.waitForExistence(timeout: 5))
        title.click()
        title.typeKey("a", modifierFlags: .command)
        title.typeText("Test Book")
        let pages = window.textFields["pagesField"]
        pages.click()
        pages.typeText("200")
        tap("Save")
        if button("Add").waitForExistence(timeout: 3) { tap("Add") }
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(tabs.count, 1)
        XCTAssertEqual(tabs.firstMatch.label, "Test Book")
        shot("check 3: added by hand")
    }

    /// Check 4: leaving a typed entry asks where I stopped.
    @MainActor func testCheck04RequiredProgress() {
        addSampleBook()
        addSampleBook()
        openWindow()
        tabs.element(boundBy: 0).click()
        debug("Write in Selected Book")
        write("Paul meets the Fremen.")
        let first = tabs.allElementsBoundByIndex.firstIndex { $0.isSelected }
        press(otherTab)
        XCTAssert(sheet.waitForExistence(timeout: 5), "no sheet")
        XCTAssert(sheet.staticTexts["Where did you stop?"].exists)
        XCTAssertEqual(tabs.allElementsBoundByIndex.firstIndex { $0.isSelected }, first, "the tab changed")
        shot("check 4: sheet")
        let field = sheet.textFields["sheetField"]
        field.click()
        field.typeText("142")
        sheet.buttons["Save"].click()
        XCTAssert(sheet.waitForNonExistence(timeout: 5))
        press(tabs.element(boundBy: first ?? 0))
        XCTAssert(stats.hasPrefix("page 142 · 44%"), "stats: \(stats)")
        shot("check 4: stats")
    }

    /// Check 5: a blank entry is dropped on leave, with no sheet.
    @MainActor func testCheck05BlankEntry() {
        addSampleBook()
        addSampleBook()
        openWindow()
        tabs.element(boundBy: 0).click()
        debug("Write in Selected Book")
        XCTAssert(window.textViews.firstMatch.waitForExistence(timeout: 5))
        let first = tabs.allElementsBoundByIndex.firstIndex { $0.isSelected } ?? 0
        press(otherTab)
        XCTAssertFalse(sheet.waitForExistence(timeout: 2), "a sheet appeared")
        press(tabs.element(boundBy: first))
        XCTAssertFalse(hasText("Entry", timeout: 1), "the blank entry is still listed")
        shot("check 5: no entry left")
    }

    /// Check 6: quitting and commands go through the sheet.
    @MainActor func testCheck06QuitAndCommands() {
        addSampleBook()
        openWindow()
        tabs.firstMatch.click()
        debug("Write in Selected Book")
        write("Typed, no page.")

        app.typeKey("q", modifierFlags: .command)
        XCTAssert(sheet.waitForExistence(timeout: 5), "⌘Q showed no sheet")
        sheet.buttons["Cancel"].click()
        XCTAssert(sheet.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertEqual(editorText, "Typed, no page.")

        bar("finish test")
        XCTAssert(sheet.waitForExistence(timeout: 5), "finish showed no sheet")
        XCTAssertEqual(tabs.count, 1, "the book left Reading before Save")
        shot("check 6: finish waits")
        sheet.buttons["Cancel"].click()

        app.typeKey("q", modifierFlags: .command)
        XCTAssert(sheet.waitForExistence(timeout: 5))
        let field = sheet.textFields["sheetField"]
        field.click()
        field.typeText("50")
        sheet.buttons["Save"].click()
        XCTAssert(app.wait(for: .notRunning, timeout: 10), "the app didn't quit after Save")
    }

    /// Check 7: remember, back and forward, and the overview.
    @MainActor func testCheck07Remember() {
        addSampleBook()
        openWindow()
        tabs.firstMatch.click()
        bar("write test")
        write("one")
        stopAt(10)
        tap("New entry")
        write("two")
        stopAt(20)

        tap("New entry")
        // Leave the blank third entry by remembering: it's dropped.
        bar("remember test")
        XCTAssert(window.textViews.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(editorText, "two")
        tap("Older entry")
        XCTAssertEqual(editorText, "one")
        tap("Newer entry")
        XCTAssertEqual(editorText, "two")

        tabs.firstMatch.click()
        XCTAssert(row(containing: "Stopped at page 20").waitForExistence(timeout: 3))
        XCTAssert(row(containing: "Stopped at page 10").exists)
        row(containing: "Stopped at page 10").click()
        XCTAssert(window.textViews.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(editorText, "one")
        shot("check 7: from the overview")

        addSampleBook()
        tabs.firstMatch.click()
        renameSelected(to: "Dune")
        bar("remember dune")
        XCTAssert(button("Edit book").waitForExistence(timeout: 5), "no overview for a book with no entries")
        shot("check 7: overview with no entries")
    }

    /// Check 8: finish, rate, and read again.
    @MainActor func testCheck08FinishAndReadAgain() {
        addSampleBook()
        openWindow()
        tabs.firstMatch.click()
        bar("write test")
        write("Done with it.")
        stopAt(320)
        bar("finish test")
        let four = window.buttons["4 stars"]
        XCTAssert(four.waitForExistence(timeout: 5))
        four.click()
        XCTAssertEqual(tabs.count, 0)
        openFinished("Test Book")
        XCTAssert(window.buttons["4 stars"].exists || hasText("★★★★"), "no rating on the overview")
        shot("check 8: finished with 4 stars")

        tap("Read again")
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5))
        XCTAssert(stats.contains("day 1"), "stats: \(stats)")
        tabs.firstMatch.click()
        XCTAssert(hasText("1st read"), "no 1st read header")
        shot("check 8: read again")
    }

    /// Check 14: totals and editing.
    @MainActor func testCheck14TotalsAndEditing() {
        addSampleBook()
        openWindow()
        tabs.firstMatch.click()
        bar("write test")
        write("Long one.")
        stopAt(400)
        tap("Change to 400 pages")
        XCTAssert(stats.contains("100%"), "stats: \(stats)")

        tabs.firstMatch.click()
        tap("Edit book")
        let pages = sheet.textFields["pagesField"]
        XCTAssert(pages.waitForExistence(timeout: 5))
        pages.doubleClick()
        pages.typeKey("a", modifierFlags: .command)
        pages.typeText("500")
        XCTAssertFalse(sheet.radioButtons["Pages"].isEnabled, "the unit picker is enabled")
        shot("check 14: edit sheet")
        sheet.buttons["Save"].click()
        XCTAssert(sheet.waitForNonExistence(timeout: 5))
        XCTAssert(stats.contains("80%"), "stats: \(stats)")
    }

    /// Expands Finished (once) and opens the book's overview from it.
    @MainActor private func openFromFinished() {
        openFinished("Test Book")
        XCTAssert(button("Edit book").waitForExistence(timeout: 5), "no overview")
    }

    /// The confirmation dialog's button.
    @MainActor private func confirm(_ label: String) {
        let inSheet = window.sheets.buttons[label]
        if inSheet.waitForExistence(timeout: 3) {
            inSheet.click()
        } else {
            let all = app.buttons.matching(NSPredicate(format: "label == %@", label))
            XCTAssert(all.count > 1, "no confirmation for \(label)")
            all.allElementsBoundByIndex.last?.click()
        }
    }

    /// Check 15a: Finish on the overview, then Undo finish.
    @MainActor func testCheck15aUndoFinish() {
        addSampleBook()
        openWindow()
        tabs.firstMatch.click()
        tap("Finish")
        XCTAssert(tabs.firstMatch.waitForNonExistence(timeout: 5), "still under Reading")
        openFromFinished()
        tap("Undo finish")
        XCTAssert(tabs.firstMatch.waitForExistence(timeout: 5), "not back under Reading")
    }

    /// Check 15b: Stop reading puts it under Finished, labeled Stopped.
    @MainActor func testCheck15bStop() {
        addSampleBook()
        openWindow()
        tabs.firstMatch.click()
        tap("Stop reading")
        confirm("Stop reading")
        XCTAssert(tabs.firstMatch.waitForNonExistence(timeout: 5), "still under Reading")
        openFromFinished()
        let row = window.outlines.firstMatch.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Test Book'")).firstMatch
        XCTAssert(row.label.contains("Stopped"), "not labeled Stopped: \(row.label)")
        XCTAssert(button("Undo stop").exists)
        shot("check 15: stopped")
    }

    /// Check 15c: Delete entry and Delete book both ask first.
    @MainActor func testCheck15cDelete() {
        addSampleBook()
        openWindow()
        tabs.firstMatch.click()
        bar("write test")
        write("To delete.")
        stopAt(5)
        tap("Delete entry")
        confirm("Delete")
        XCTAssert(button("Edit book").waitForExistence(timeout: 5), "no overview after deleting the entry")
        XCTAssertFalse(row(containing: "To delete.").exists)

        tap("Delete book")
        confirm("Delete")
        XCTAssert(hasText("type add", timeout: 5), "no empty state")
        XCTAssertEqual(tabs.count, 0)
        shot("check 15: empty state")
    }
}
