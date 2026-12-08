import Foundation
import Testing
@testable import RememberKit

@Suite struct MetronClientTests {
    private let login = InMemoryCredentialStore([.metronUsername: "reader", .metronPassword: "secret"])

    private func client(_ stub: StubHTTPClient, credentials: InMemoryCredentialStore? = nil) -> MetronClient {
        MetronClient(http: stub, credentials: credentials ?? login)
    }

    private var upcRoutes: [String: StubHTTPClient.Response] {
        [
            StubURL.metronUPC("76194138741301411"): .fixture("metron-upc-absolute-batman-1.json"),
            StubURL.metronIssue(152001): .fixture("metron-issue-152001.json"),
        ]
    }

    @Test func upcGivesTheIssueWithItsSeries() async throws {
        let issues = try await client(StubHTTPClient(upcRoutes)).issues(upc: "76194138741301411")
        let issue = try #require(issues.first)
        #expect(issues.count == 1)
        #expect(issue.label == "1")
        #expect(issue.series.name == "Absolute Batman")
        #expect(issue.series.metronID == 7700)
        #expect(issue.series.startYear == 2024)
        #expect(issue.series.publisher == "DC Comics")
        #expect(issue.writers == "Scott Snyder")
        #expect(issue.storeDay == "2024-10-09")
        #expect(issue.coverURL?.host == "static.metron.cloud")
    }

    @Test func sendsBasicAuth() async throws {
        let stub = StubHTTPClient(upcRoutes)
        _ = try await client(stub).issues(upc: "76194138741301411")
        let expected = "Basic " + Data("reader:secret".utf8).base64EncodedString()
        #expect(await stub.headers.allSatisfy { $0["Authorization"] == expected })
    }

    @Test func noLoginSendsNothing() async {
        let stub = StubHTTPClient(upcRoutes)
        await #expect(throws: LookupError.missingLogin) {
            try await client(stub, credentials: InMemoryCredentialStore([.metronUsername: "reader"]))
                .issues(upc: "76194138741301411")
        }
        #expect(await stub.calls.isEmpty)
    }

    @Test func statusMapping() async {
        let rejected = StubHTTPClient([StubURL.metronSeriesSearch("batman"): .error(.badStatus(401))])
        await #expect(throws: LookupError.unauthorized) { try await client(rejected).series(name: "batman") }
        let busy = StubHTTPClient([StubURL.metronSeriesSearch("batman"): .error(.badStatus(429))])
        await #expect(throws: LookupError.busy) { try await client(busy).series(name: "batman") }
    }

    @Test func aFailedDetailDropsOnlyThatIssue() async throws {
        let stub = StubHTTPClient([
            StubURL.metronUPC("761941387413"): .fixture("metron-upc-12-digit.json"),
            StubURL.metronIssue(152001): .fixture("metron-issue-152001.json"),
            StubURL.metronIssue(152099): .error(.network),
        ])
        let issues = try await client(stub).issues(upc: "761941387413")
        #expect(issues.map(\.metronID) == [152001])
    }

    @Test func everyDetailFailingThrows() async {
        let stub = StubHTTPClient([
            StubURL.metronUPC("76194138741301411"): .fixture("metron-upc-absolute-batman-1.json"),
            StubURL.metronIssue(152001): .error(.badStatus(500)),
        ])
        await #expect(throws: LookupError.badStatus(500)) {
            try await client(stub).issues(upc: "76194138741301411")
        }
    }

    @Test func seriesSearchStripsTheYear() async throws {
        let stub = StubHTTPClient([
            StubURL.metronSeriesSearch("absolute batman"): .fixture("metron-series-search-absolute-batman.json"),
        ])
        let series = try await client(stub).series(name: "absolute batman")
        #expect(series.map(\.name) == ["Absolute Batman", "Absolute Batman Annual"])
        #expect(series.first?.startYear == 2024)
        #expect(series.first?.issueCount == 14)
    }

    @Test func seriesDetail() async throws {
        let stub = StubHTTPClient([StubURL.metronSeries(7700): .fixture("metron-series-7700.json")])
        let series = try await client(stub).seriesDetail(id: 7700)
        #expect(series == SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                          publisher: "DC Comics", issueCount: 14))
    }

    @Test func issueListFollowsPages() async throws {
        let stub = StubHTTPClient([
            StubURL.metronIssueList(7700): .fixture("metron-issue-list-two-pages-p1.json"),
            StubURL.metronIssueList(7700) + "?page=2": .fixture("metron-issue-list-two-pages-p2.json"),
        ])
        let list = try await client(stub).issueList(seriesID: 7700)
        #expect(list.items.map(\.label) == ["1", "2", "3", "4", "5", "6"])
        #expect(list.items.first?.coverURL != nil)
    }

    @Test func httpNextIsFollowedOverHTTPS() async throws {
        let stub = StubHTTPClient([
            StubURL.metronIssueList(7700): .fixture("metron-issue-list-http-next.json"),
            StubURL.metronIssueList(7700) + "?page=2": .fixture("metron-issue-list-two-pages-p2.json"),
        ])
        let list = try await client(stub).issueList(seriesID: 7700)
        #expect(list.items.count == 6)
        #expect(await stub.calls.allSatisfy { $0.scheme == "https" })
    }

    @Test func nextOnAnotherHostIsNotFollowed() async {
        let stub = StubHTTPClient([
            StubURL.metronIssueList(7700): .fixture("metron-issue-list-foreign-next.json"),
        ])
        await #expect(throws: LookupError.decoding) { try await client(stub).issueList(seriesID: 7700) }
        #expect(await stub.calls.allSatisfy { $0.host == "metron.cloud" })
    }

    @Test func aRepeatingNextStops() async {
        let stub = StubHTTPClient([
            StubURL.metronIssueList(7702): .fixture("metron-issue-list-loop.json"),
        ])
        await #expect(throws: LookupError.decoding) { try await client(stub).issueList(seriesID: 7702) }
        #expect(await stub.calls.count == 1)
    }

    // MARK: Forgiving search

    @Test func aTypoFallsBackToFewerWords() async throws {
        let stub = StubHTTPClient([
            StubURL.metronSeriesSearch("absolute batmn"): .fixture("metron-upc-empty.json"),
            StubURL.metronSeriesSearch("absolute"): .fixture("metron-series-search-absolute-batman.json"),
            StubURL.metronSeriesSearch("batmn"): .fixture("metron-upc-empty.json"),
        ])
        let found = try await MetronClient(http: stub, credentials: login).searchSeries("absolute batmn")
        #expect(found.first?.name == "Absolute Batman")
        #expect(await stub.calls.count == 3)
    }

    @Test func aOneWordTypoUsesItsPrefix() async throws {
        let stub = StubHTTPClient([
            StubURL.metronSeriesSearch("batmn"): .fixture("metron-upc-empty.json"),
            StubURL.metronSeriesSearch("batm"): .fixture("metron-series-search-absolute-batman.json"),
        ])
        let found = try await MetronClient(http: stub, credentials: login).searchSeries("batmn")
        #expect(!found.isEmpty)
        #expect(await stub.calls.count == 2)
    }

    @Test func enoughResultsStopEarly() async throws {
        let stub = StubHTTPClient([
            StubURL.metronSeriesSearch("batman beyond"): .fixture("metron-series-search-batman-many.json"),
        ])
        let found = try await MetronClient(http: stub, credentials: login).searchSeries("batman beyond")
        #expect(found.first?.name == "Batman Beyond")
        #expect(await stub.calls.count == 1)
    }

    @Test func onlyTheFirstQueryCanFail() async {
        let stub = StubHTTPClient([StubURL.metronSeriesSearch("batmn"): .error(.badStatus(429))])
        await #expect(throws: LookupError.self) {
            try await MetronClient(http: stub, credentials: login).searchSeries("batmn")
        }
    }

    // MARK: By the 12 digits

    @Test func aPrefixReadsTheListOnly() async throws {
        let stub = StubHTTPClient([StubURL.metronUPCPrefix("761941385846"): .fixture("metron-upc-prefix-page1.json")])
        let issues = try await MetronClient(http: stub, credentials: login).issues(upcPrefix: "761941385846")
        #expect(issues.map(\.label) == ["3", "2", "1"])
        #expect(issues.allSatisfy { $0.series.metronID == 7700 && $0.writers.isEmpty })
        #expect(await stub.calls.count == 1)
    }

    @Test func aPrefixReadsAtMostTwoPagesAndKeepsTheNewestTen() async throws {
        let stub = StubHTTPClient([
            StubURL.metronUPCPrefix("761941385846"): .fixture("metron-upc-prefix-many-p1.json"),
            StubURL.metronUPCPrefixPage2: .fixture("metron-upc-prefix-many-p2.json"),
        ])
        let issues = try await MetronClient(http: stub, credentials: login).issues(upcPrefix: "761941385846")
        #expect(issues.count == 10)
        #expect(issues.first?.storeDay == "2025-12-01")
        #expect(await stub.calls.count == 2)
    }

    @Test func missingSeriesIDsComeFromOneDetail() async throws {
        let stub = StubHTTPClient([
            StubURL.metronUPCPrefix("761941385846"): .fixture("metron-upc-prefix-no-series-id.json"),
            StubURL.metronIssue(152002): .fixture("metron-issue-152001.json"),
        ])
        let issues = try await MetronClient(http: stub, credentials: login).issues(upcPrefix: "761941385846")
        #expect(issues.count == 2)
        #expect(issues.allSatisfy { $0.series.metronID == 7700 })
        #expect(await stub.calls.count == 2)
    }
}
