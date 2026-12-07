import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
@Suite struct DisplayTextTests {
    let container: ModelContainer
    let library: Library
    let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
    /// 2026-12-04 12:00 UTC.
    let dec4 = Date(timeIntervalSince1970: 1_796_385_600)

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
    }

    @Test func ordinals() {
        #expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 101, 111].map(DisplayText.ordinal)
            == ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd", "101st", "111th"])
        #expect(DisplayText.readLabel(2) == "2nd read")
    }

    @Test func firstLine() throws {
        let book = try library.addBook(.manual(title: "Dune", author: "", pageCount: 600),
                                       unit: .page, chapterCount: nil, cover: nil)
        let entry = try library.startEntry(for: book)
        entry.body = "\n\n  ## Paul meets the Fremen  \nMore."
        #expect(DisplayText.firstLine(of: entry) == "Paul meets the Fremen")
        entry.body = "   "
        #expect(DisplayText.firstLine(of: entry) == "")
    }

    @Test func markLines() throws {
        let book = try library.addBook(.manual(title: "Dune", author: "", pageCount: 600),
                                       unit: .page, chapterCount: nil, cover: nil)
        let mark = try library.addMark(on: book, value: 142, label: nil)
        mark.createdAt = dec4
        #expect(DisplayText.markLine(mark, today: "2026-12-07", calendar: utc) == "Read to page 142 · Dec 4")

        let series = try library.addManualSeries(name: "Saga", publisher: nil)
        let issue = try library.addMark(on: series, value: nil, label: "#15")
        issue.createdAt = dec4
        #expect(DisplayText.markLine(issue, today: "2026-12-07", calendar: utc) == "Read #15 · Dec 4")
        #expect(DisplayText.markLine(issue, today: "2027-01-02", calendar: utc) == "Read #15 · Dec 4, 2026")
    }

    @Test func stoppedAt() throws {
        let book = try library.addBook(.manual(title: "Dune", author: "", pageCount: 600),
                                       unit: .page, chapterCount: nil, cover: nil)
        let entry = try library.startEntry(for: book)
        #expect(DisplayText.stoppedAt(entry) == nil)
        try library.setProgress(142, on: entry)
        #expect(DisplayText.stoppedAt(entry) == "page 142")

        let series = try library.addManualSeries(name: "Saga", publisher: nil)
        let issueEntry = try library.startEntry(for: series)
        try library.setIssue("15", on: issueEntry)
        #expect(DisplayText.stoppedAt(issueEntry) == "#15")
    }

    @Test func issueSuggestionsAroundTheStop() {
        let list = IssueList(items: (1...20).map {
            IssueList.Item(metronID: $0, label: "\($0)", coverURL: nil, coverDay: nil, storeDay: nil)
        })
        #expect(DisplayText.issueSuggestions(list, around: 10) == (5...15).map(String.init))
        #expect(DisplayText.issueSuggestions(list, around: 2) == (1...7).map(String.init))
        #expect(DisplayText.issueSuggestions(list, around: nil) == (1...5).map(String.init))
        #expect(DisplayText.issueSuggestions(nil, around: 3).isEmpty)
    }
}
