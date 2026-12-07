import Testing
@testable import RememberKit

@Suite struct NextIssueCheckTests {
    private func item(_ id: Int, _ label: String, _ day: String?) -> IssueList.Item {
        IssueList.Item(metronID: id, label: label, coverURL: nil, coverDay: nil, storeDay: day)
    }

    private var list: IssueList {
        IssueList(items: [item(1, "1", "2026-11-01"), item(2, "2", "2026-12-10"), item(3, "3", nil)])
    }

    @Test func outYesterdayAsksToStart() {
        #expect(NextIssueCheck.result(list: list, position: 1, today: "2026-12-11") == .askToStart(list.items[1]))
    }

    @Test func outTodayAsksToStart() {
        #expect(NextIssueCheck.result(list: list, position: 1, today: "2026-12-10") == .askToStart(list.items[1]))
    }

    @Test func outTomorrowComesOut() {
        #expect(NextIssueCheck.result(list: list, position: 1, today: "2026-12-09")
            == .comesOut(list.items[1], day: "2026-12-10"))
    }

    @Test func noDate() {
        #expect(NextIssueCheck.result(list: list, position: 2, today: "2026-12-11") == .noDate(list.items[2]))
    }

    @Test func atTheLastIssueIsNothing() {
        #expect(NextIssueCheck.result(list: list, position: 3, today: "2026-12-11") == .nothing)
    }

    @Test func nilPositionIsTheFirstIssue() {
        #expect(NextIssueCheck.result(list: list, position: nil, today: "2026-12-11") == .askToStart(list.items[0]))
    }

    @Test func nilListIsNothing() {
        #expect(NextIssueCheck.result(list: nil, position: 1, today: "2026-12-11") == .nothing)
    }
}
