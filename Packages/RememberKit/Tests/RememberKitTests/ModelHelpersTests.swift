import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
@Suite struct ModelHelpersTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
    }

    private func book(series: Bool) -> (Book, Reading) {
        let book = Book(title: series ? "Absolute Batman" : "Dune")
        if series {
            book.format = "series"
            book.progressUnit = "issue"
            book.issueList = IssueList(items: (1...20).map {
                IssueList.Item(metronID: 100 + $0, label: "\($0)", coverURL: nil, coverDay: nil,
                               storeDay: String(format: "2025-%02d-01", min($0, 12)))
            }).encoded()
        }
        context.insert(book)
        let reading = Reading()
        context.insert(reading)
        reading.book = book
        return (book, reading)
    }

    @discardableResult
    private func entry(_ reading: Reading, kind: EntryKind = .session, unit: String, value: Int?,
                       label: String? = nil, sourceID: String? = nil, minutesAgo: Double) -> Entry {
        let entry = Entry(kind: kind)
        context.insert(entry)
        entry.reading = reading
        entry.createdAt = Date(timeIntervalSinceNow: -minutesAgo * 60)
        entry.progressUnit = unit
        entry.progressValue = value
        entry.progressLabel = label
        entry.progressSourceID = sourceID
        return entry
    }

    @Test func formatHelpers() {
        let (series, _) = book(series: true)
        let (plain, _) = book(series: false)
        #expect(series.isSeries && series.formatValue == .series)
        #expect(!plain.isSeries && plain.formatValue == .book)
        #expect(series.issues?.items.count == 20)
        #expect(plain.issues == nil)
    }

    @Test func bookStopIsTheNewest() {
        let (book, reading) = book(series: false)
        entry(reading, unit: "page", value: 200, minutesAgo: 30)
        entry(reading, kind: .mark, unit: "page", value: 120, minutesAgo: 10)
        let stop = book.currentStop(in: reading)
        #expect(stop?.value == 120)
    }

    @Test func seriesStopIsTheFurthest() {
        let (book, reading) = book(series: true)
        entry(reading, kind: .mark, unit: "issue", value: 15, label: "15", sourceID: "115", minutesAgo: 30)
        let note = entry(reading, unit: "issue", value: 14, label: "14", sourceID: "114", minutesAgo: 5)
        #expect(book.currentStop(in: reading)?.label == "15")
        _ = note
    }

    @Test func seriesStopUsesTheListOverTheStoredValue() {
        let (book, reading) = book(series: true)
        // Stored as a placeholder 99, but the label is in the list at position 7.
        entry(reading, kind: .mark, unit: "issue", value: 99, label: "7", minutesAgo: 30)
        entry(reading, kind: .mark, unit: "issue", value: 10, label: "10", sourceID: "110", minutesAgo: 20)
        let stop = book.currentStop(in: reading)
        #expect(stop?.value == 10)
        #expect(stop?.label == "10")
    }

    @Test func navigableEntriesSkipMarks() {
        let (book, reading) = book(series: false)
        entry(reading, unit: "page", value: 10, minutesAgo: 30)
        entry(reading, kind: .mark, unit: "page", value: 20, minutesAgo: 20)
        entry(reading, unit: "page", value: 30, minutesAgo: 10)
        #expect(book.navigableEntries.map(\.progressValue) == [10, 30])
        #expect(book.navigableEntries.allSatisfy { !$0.isMark })
    }
}
