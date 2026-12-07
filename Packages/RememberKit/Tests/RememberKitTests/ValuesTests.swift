import Testing
@testable import RememberKit

@Suite struct ValuesTests {
    @Test func progressUnitRoundTrips() {
        #expect(ProgressUnit(rawString: "page") == .page)
        #expect(ProgressUnit(rawString: "chapter") == .chapter)
        #expect(ProgressUnit.page.rawString == "page")
        #expect(ProgressUnit.chapter.rawString == "chapter")
    }

    @Test func unknownUnitIsKeptAsIs() {
        let unit = ProgressUnit(rawString: "volume")
        #expect(unit == .unknown("volume"))
        #expect(unit.rawString == "volume")
    }

    @Test func entryKindRoundTrips() {
        #expect(EntryKind(rawString: "session") == .session)
        #expect(EntryKind(rawString: "review") == .review)
        #expect(EntryKind.session.rawString == "session")
        #expect(EntryKind.review.rawString == "review")
        #expect(EntryKind(rawString: "x").rawString == "x")
    }

    @Test func bookSourceRoundTrips() {
        #expect(BookSource(rawString: "openlibrary") == .openLibrary)
        #expect(BookSource(rawString: "googlebooks") == .googleBooks)
        #expect(BookSource(rawString: "manual") == .manual)
        #expect(BookSource.openLibrary.rawString == "openlibrary")
        #expect(BookSource.googleBooks.rawString == "googlebooks")
        #expect(BookSource.manual.rawString == "manual")
        #expect(BookSource(rawString: "x") == .unknown("x"))
    }

    @Test func endedReasonRoundTrips() {
        #expect(EndedReason(rawString: "finished") == .finished)
        #expect(EndedReason(rawString: "stopped") == .stopped)
        #expect(EndedReason.finished.rawString == "finished")
        #expect(EndedReason.stopped.rawString == "stopped")
        #expect(EndedReason(rawString: "x") == .unknown("x"))
    }

    @Test func comicCasesRoundTrip() {
        #expect(ProgressUnit(rawString: "issue") == .issue)
        #expect(ProgressUnit.issue.rawString == "issue")
        #expect(EntryKind(rawString: "mark") == .mark)
        #expect(EntryKind.mark.rawString == "mark")
        #expect(BookSource(rawString: "metron") == .metron)
        #expect(BookSource.metron.rawString == "metron")
    }

    @Test func bookFormatRoundTrips() {
        #expect(BookFormat(rawString: "book") == .book)
        #expect(BookFormat(rawString: "collected") == .collected)
        #expect(BookFormat(rawString: "series") == .series)
        #expect(BookFormat.book.rawString == "book")
        #expect(BookFormat.collected.rawString == "collected")
        #expect(BookFormat.series.rawString == "series")
        #expect(BookFormat(rawString: "comic") == .unknown("comic"))
        #expect(BookFormat(rawString: "comic").rawString == "comic")
    }
}
