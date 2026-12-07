import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
@Suite struct IssueListRefresherTests {
    let container: ModelContainer
    let library: Library
    var now = Date(timeIntervalSince1970: 1_796_904_000)

    static let listURL = StubURL.metronIssueList(7700)
    static let coverURL = "https://static.metron.cloud/media/issue/2024/152001.jpg"
    private let login = InMemoryCredentialStore([.metronUsername: "reader", .metronPassword: "secret"])

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
    }

    private func refresher(_ stub: StubHTTPClient) -> IssueListRefresher {
        let lookup = LookupService(openLibrary: OpenLibraryClient(http: stub),
                                   googleBooks: GoogleBooksClient(http: stub),
                                   metron: MetronClient(http: stub, credentials: login),
                                   http: stub)
        let now = self.now
        return IssueListRefresher(library: library, lookup: lookup, now: { now })
    }

    private func series(fetchedAt: Date?, cover: Data? = Data([9])) throws -> Book {
        let candidate = SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                        publisher: nil, issueCount: nil)
        let book = try library.addSeries(candidate, writers: "", issues: nil, cover: cover)
        book.issueListFetchedAt = fetchedAt
        return book
    }

    private func listCalls(_ stub: StubHTTPClient) async -> Int {
        await stub.calls.filter { $0.absoluteString.contains("issue_list") }.count
    }

    @Test func aStaleListRefreshes() async throws {
        let stub = StubHTTPClient([Self.listURL: .fixture("metron-issue-list-7700.json")])
        let book = try series(fetchedAt: now.addingTimeInterval(-25 * 3600))
        await refresher(stub).refreshIfStale(book)
        #expect(book.issues?.items.count == 6)
        #expect(book.issueListFetchedAt != nil)
    }

    @Test func aNeverFetchedListRefreshes() async throws {
        let stub = StubHTTPClient([Self.listURL: .fixture("metron-issue-list-7700.json")])
        let book = try series(fetchedAt: nil)
        await refresher(stub).refreshIfStale(book)
        #expect(book.issues?.items.count == 6)
    }

    @Test func aFreshListDoesNotRefresh() async throws {
        let stub = StubHTTPClient([Self.listURL: .fixture("metron-issue-list-7700.json")])
        let book = try series(fetchedAt: now.addingTimeInterval(-3600))
        await refresher(stub).refreshIfStale(book)
        #expect(await stub.calls.isEmpty)
    }

    @Test func aManualSeriesNeverRefreshes() async throws {
        let stub = StubHTTPClient()
        let book = try library.addManualSeries(name: "Saga", publisher: nil)
        await refresher(stub).refreshIfStale(book)
        await refresher(stub).refresh(book)
        #expect(await stub.calls.isEmpty)
    }

    @Test func aFailureKeepsTheOldList() async throws {
        let stub = StubHTTPClient([Self.listURL: .error(.network)])
        let book = try series(fetchedAt: nil)
        let old = IssueList(items: [IssueList.Item(metronID: 1, label: "1", coverURL: nil, coverDay: nil, storeDay: nil)])
        book.issueList = old.encoded()
        await refresher(stub).refresh(book)
        #expect(book.issues == old)
        #expect(book.issueListFetchedAt == nil)
    }

    @Test func twoCallsAtOnceMakeOneRequest() async throws {
        let stub = StubHTTPClient([Self.listURL: .delayed(.milliseconds(200), then: .fixture("metron-issue-list-7700.json"))])
        let book = try series(fetchedAt: nil)
        let refresher = refresher(stub)
        let first = Task { await refresher.refresh(book) }
        let second = Task { await refresher.refresh(book) }
        await first.value
        await second.value
        #expect(await listCalls(stub) == 1)
        #expect(book.issues?.items.count == 6)
    }

    @Test func aSeriesWithNoCoverGetsTheFirstIssuesCover() async throws {
        let stub = StubHTTPClient([
            Self.listURL: .fixture("metron-issue-list-7700.json"),
            Self.coverURL: .fixture("metron-series-7700.json"),
        ])
        let book = try series(fetchedAt: nil, cover: nil)
        await refresher(stub).refresh(book)
        #expect(book.coverImage != nil)
    }

    @Test func aSeriesWithACoverKeepsIt() async throws {
        let stub = StubHTTPClient([
            Self.listURL: .fixture("metron-issue-list-7700.json"),
            Self.coverURL: .fixture("metron-series-7700.json"),
        ])
        let book = try series(fetchedAt: nil, cover: Data([9]))
        await refresher(stub).refresh(book)
        #expect(book.coverImage == Data([9]))
        #expect(await stub.calls.allSatisfy { $0.absoluteString != Self.coverURL })
    }

    @Test func aSeriesDeletedMidRefreshIsLeftAlone() async throws {
        let stub = StubHTTPClient([Self.listURL: .delayed(.milliseconds(200), then: .fixture("metron-issue-list-7700.json"))])
        let book = try series(fetchedAt: nil, cover: nil)
        let refresher = refresher(stub)
        let task = Task { await refresher.refresh(book) }
        try await Task.sleep(for: .milliseconds(50))
        try library.deleteBook(book)
        await task.value
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Book>()) == 0)
    }
}
