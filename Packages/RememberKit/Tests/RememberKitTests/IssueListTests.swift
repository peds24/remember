import Foundation
import Testing
@testable import RememberKit

@Suite struct IssueListTests {
    private func item(_ id: Int, _ label: String, store: String? = nil, cover: String? = nil) -> IssueList.Item {
        IssueList.Item(metronID: id, label: label, coverURL: nil, coverDay: cover, storeDay: store)
    }

    private var sample: IssueList {
        IssueList(items: [
            item(3, "2", store: "2025-02-12"),
            item(1, "1", store: "2025-01-08"),
            item(9, "Annual 1", store: "2025-01-20"),
            item(2, "1.1", store: "2025-01-08"),
            item(4, "3", cover: "2025-03-01"),
            item(5, "4"),
        ])
    }

    @Test func sortsByReleaseDayThenNumber() {
        #expect(sample.items.map(\.label) == ["1", "1.1", "Annual 1", "2", "3", "4"])
    }

    @Test func releaseDayPrefersStoreDay() {
        #expect(item(1, "1", store: "2025-01-08", cover: "2025-02-01").releaseDay == "2025-01-08")
        #expect(item(1, "1", cover: "2025-02-01").releaseDay == "2025-02-01")
    }

    @Test func positionsByIDAndLabel() {
        #expect(sample.position(ofMetronID: 9) == 3)
        #expect(sample.position(ofMetronID: 99) == nil)
        #expect(sample.position(ofLabel: "#2") == 4)
        #expect(sample.position(ofLabel: " 2") == 4)
        #expect(sample.position(ofLabel: "annual 1") == 3)
        #expect(sample.position(ofLabel: "7") == nil)
    }

    @Test func placeholderPositions() {
        #expect(IssueList.placeholderPosition(label: "14", highest: 3) == 14)
        #expect(IssueList.placeholderPosition(label: "Annual 1", highest: 3) == 4)
        #expect(IssueList.placeholderPosition(label: "Annual 1", highest: nil) == 1)
    }

    @Test func nextIssue() {
        #expect(sample.next(after: nil)?.label == "1")
        #expect(sample.next(after: 3)?.label == "2")
        #expect(sample.next(after: 6) == nil)
    }

    @Test func outSince() {
        let today = "2025-02-15"
        #expect(sample.outSince(after: 6, today: today) == 0)
        #expect(sample.outSince(after: 2, today: today) == 2)   // Annual 1 and 2; 3 is later, 4 has no date
        #expect(sample.outSince(after: nil, today: today) == 0)
    }

    @Test func dayUsesTheCalendarsTimeZone() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        // 2026-12-10 07:30 UTC is 2026-12-09 23:30 in Los Angeles.
        let date = Date(timeIntervalSince1970: 1_796_887_800)
        #expect(IssueList.day(date, calendar: calendar) == "2026-12-09")
    }

    @Test func displayDay() {
        #expect(IssueList.displayDay("2026-12-10", today: "2026-12-04") == "Dec 10")
        #expect(IssueList.displayDay("2026-12-10", today: "2027-01-02") == "Dec 10, 2026")
    }

    @Test func encodeDecodeRoundTripsAndResorts() throws {
        let data = sample.encoded()
        #expect(try IssueList(data: data) == sample)
        let unsorted = #"{"items":[{"metronID":2,"label":"2","storeDay":"2025-02-01"},{"metronID":1,"label":"1","storeDay":"2025-01-01"}]}"#
        #expect(try IssueList(data: Data(unsorted.utf8)).items.map(\.label) == ["1", "2"])
    }
}
