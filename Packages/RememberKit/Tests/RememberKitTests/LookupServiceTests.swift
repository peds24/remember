import Foundation
import Testing
@testable import RememberKit

@Suite struct LookupServiceTests {
    private let query = "project hail mary"

    private func service(_ stub: StubHTTPClient,
                         credentials: InMemoryCredentialStore = InMemoryCredentialStore(),
                         providerDeadline: Duration = .seconds(8),
                         coverDeadline: Duration = .seconds(5),
                         withGCD: Bool = false) -> LookupService {
        LookupService(openLibrary: OpenLibraryClient(http: stub),
                      googleBooks: GoogleBooksClient(http: stub),
                      metron: MetronClient(http: stub, credentials: credentials),
                      gcd: withGCD ? GCDClient(http: stub) : nil,
                      http: stub,
                      providerDeadline: providerDeadline,
                      coverDeadline: coverDeadline)
    }

    private func sources(_ result: LookupResults) -> Set<BookSource> {
        Set(result.books.map(\.source))
    }

    private let login = InMemoryCredentialStore([.metronUsername: "reader", .metronPassword: "secret"])

    // MARK: Fallback

    @Test func openLibraryHitSkipsGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .fixture("ol-search-project-hail-mary.json"),
            StubURL.gbSearch(query): .fixture("gb-search-project-hail-mary.json"),
        ])
        let result = await service(stub).lookup(query)
        #expect(sources(result) == [.openLibrary])
        #expect(await stub.calls.allSatisfy { $0.host != "www.googleapis.com" })
    }

    @Test func openLibraryErrorFallsBackToGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .error(.network),
            StubURL.gbSearch(query): .fixture("gb-search-project-hail-mary.json"),
        ])
        #expect(sources(await service(stub).lookup(query)) == [.googleBooks])
    }

    @Test func openLibraryEmptyFallsBackToGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .fixture("ol-search-empty.json"),
            StubURL.gbSearch(query): .fixture("gb-search-project-hail-mary.json"),
        ])
        #expect(sources(await service(stub).lookup(query)) == [.googleBooks])
    }

    @Test func bothEmptyIsNothing() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .fixture("ol-search-empty.json"),
            StubURL.gbSearch(query): .fixture("gb-empty.json"),
        ])
        let result = await service(stub).lookup(query)
        #expect(result.isEmpty)
        #expect(result.metronProblem == .missingLogin)
    }

    @Test func slowOpenLibraryFallsBackToGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .delayed(.seconds(1), then: .fixture("ol-search-project-hail-mary.json")),
            StubURL.gbSearch(query): .fixture("gb-search-project-hail-mary.json"),
        ])
        let clock = ContinuousClock()
        let start = clock.now
        let result = await service(stub, providerDeadline: .milliseconds(100)).lookup(query)
        #expect(sources(result) == [.googleBooks])
        #expect(clock.now - start < .milliseconds(900))
    }

    @Test func blankQueryIsNothingWithoutRequests() async {
        let stub = StubHTTPClient()
        #expect(await service(stub).lookup("   ") == LookupResults())
        #expect(await stub.calls.isEmpty)
    }

    // MARK: ISBN path

    @Test func isbnQueryUsesTheIsbnLookup() async throws {
        let stub = StubHTTPClient([
            StubURL.olEdition: .fixture("ol-edition-9780593135204.json"),
            StubURL.olAuthor: .fixture("ol-author-andy-weir.json"),
        ])
        let result = await service(stub).lookup("978-0-593-13520-4")
        #expect(result.books.count == 1)
        #expect(result.metronProblem == nil)
        #expect(await stub.calls.contains { $0.path == "/isbn/9780593135204.json" })
    }

    // MARK: Covers

    @Test func coverFailureIsNil() async {
        let url = URL(string: "https://covers.openlibrary.org/b/id/1-M.jpg")!
        let stub = StubHTTPClient([url.absoluteString: .error(.network)])
        #expect(await service(stub).downloadCover(url) == nil)
    }

    @Test func coverReturnsTheBytes() async {
        let url = URL(string: "https://covers.openlibrary.org/b/id/1-M.jpg")!
        let stub = StubHTTPClient([url.absoluteString: .fixture("ol-author-andy-weir.json")])
        #expect(await service(stub).downloadCover(url)?.isEmpty == false)
    }

    @Test func slowCoverIsNil() async {
        let url = URL(string: "https://covers.openlibrary.org/b/id/1-M.jpg")!
        let stub = StubHTTPClient([url.absoluteString: .delayed(.seconds(1), then: .fixture("ol-author-andy-weir.json"))])
        #expect(await service(stub, coverDeadline: .milliseconds(100)).downloadCover(url) == nil)
    }

    @Test func cancelledLookupDoesNotTryGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .delayed(.seconds(1), then: .fixture("ol-search-empty.json")),
            StubURL.gbSearch(query): .fixture("gb-search-project-hail-mary.json"),
        ])
        let lookup = service(stub)
        let task = Task { await lookup.lookup(query) }
        try? await Task.sleep(for: .milliseconds(50))
        task.cancel()
        #expect(await task.value.isEmpty)
        #expect(await stub.calls.allSatisfy { $0.host != "www.googleapis.com" })
    }

    // MARK: Comics

    @Test func seventeenDigitUPCGoesToMetronOnly() async {
        let stub = StubHTTPClient([
            StubURL.metronUPC("76194138741301411"): .fixture("metron-upc-absolute-batman-1.json"),
            StubURL.metronIssue(152001): .fixture("metron-issue-152001.json"),
        ])
        let result = await service(stub, credentials: login).lookup("761941387413 01411")
        #expect(result.issues.map(\.label) == ["1"])
        #expect(result.books.isEmpty)
        #expect(await stub.calls.allSatisfy { $0.host == "metron.cloud" })
    }

    /// 12 digits (no add-on) lists the run's issues by prefix, newest first.
    @Test func twelveDigitUPCGivesEveryIssue() async {
        let stub = StubHTTPClient([
            StubURL.metronUPCPrefix("761941387413"): .fixture("metron-upc-prefix-page1.json"),
        ])
        let result = await service(stub, credentials: login).lookup("761941387413")
        #expect(result.issues.map(\.metronID) == [152003, 152002, 152001])
    }

    @Test func unknownUPCIsEmptyWithNoProblem() async {
        let stub = StubHTTPClient([StubURL.metronUPCPrefix("036000291452"): .fixture("metron-upc-empty.json")])
        let result = await service(stub, credentials: login).lookup("036000291452")
        #expect(result.isEmpty)
        #expect(result.metronProblem == nil)
    }

    @Test func upcWithNoLoginIsMissingLogin() async {
        let stub = StubHTTPClient()
        let result = await service(stub).lookup("76194138741301411")
        #expect(result.isEmpty)
        #expect(result.metronProblem == .missingLogin)
        #expect(await stub.calls.isEmpty)
    }

    @Test func titleSearchReturnsBooksAndSeries() async {
        let stub = StubHTTPClient([
            StubURL.olSearch("absolute batman"): .fixture("ol-search-project-hail-mary.json"),
            StubURL.metronSeriesSearch("absolute batman"): .fixture("metron-series-search-absolute-batman.json"),
        ])
        let result = await service(stub, credentials: login).lookup("absolute batman")
        #expect(!result.books.isEmpty)
        #expect(result.series.first?.name == "Absolute Batman")
        #expect(result.metronProblem == nil)
    }

    @Test func slowMetronStillReturnsBooks() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .fixture("ol-search-project-hail-mary.json"),
            StubURL.metronSeriesSearch(query): .delayed(.seconds(2), then: .fixture("metron-series-search-absolute-batman.json")),
        ])
        let result = await service(stub, credentials: login, providerDeadline: .milliseconds(150)).lookup(query)
        #expect(!result.books.isEmpty)
        #expect(result.series.isEmpty)
        #expect(result.metronProblem == .timedOut)
    }

    @Test func issueListAndSeriesDetail() async {
        let stub = StubHTTPClient([
            StubURL.metronIssueList(7700): .fixture("metron-issue-list-7700.json"),
            StubURL.metronSeries(7700): .fixture("metron-series-7700.json"),
        ])
        let lookup = service(stub, credentials: login)
        #expect(await lookup.issueList(seriesID: "7700")?.items.count == 6)
        #expect(await lookup.seriesDetail(id: 7700)?.publisher == "DC Comics")
        #expect(await lookup.issueList(seriesID: "not-a-number") == nil)
    }

    // MARK: My edition's cover

    private var noCoverEdition: [String: StubHTTPClient.Response] {
        [StubURL.olEdition: .fixture("ol-edition-no-cover.json"),
         StubURL.olWork: .fixture("ol-work-project-hail-mary.json"),
         StubURL.olAuthor: .fixture("ol-author-andy-weir.json")]
    }

    @Test func anEditionWithNoCoverTakesGooglesCoverForTheSameISBN() async throws {
        var routes = noCoverEdition
        routes[StubURL.gbISBN] = .fixture("gb-isbn-9780593135204.json")
        let result = await service(StubHTTPClient(routes)).lookup("9780593135204")
        let book = try #require(result.books.first)
        #expect(result.books.count == 1)
        #expect(book.source == .openLibrary)
        #expect(book.pageCount == 496)
        #expect(book.coverURL?.absoluteString.hasPrefix("https://books.google.com/books/content?id=xhbbEAAAQBAJ") == true)
    }

    @Test func noCoverAnywhereLeavesItBlank() async throws {
        var routes = noCoverEdition
        routes[StubURL.gbISBN] = .fixture("gb-empty.json")
        let book = try #require(await service(StubHTTPClient(routes)).lookup("9780593135204").books.first)
        #expect(book.coverURL == nil)
    }

    @Test func aGoogleErrorKeepsTheBookWithNoCover() async throws {
        var routes = noCoverEdition
        routes[StubURL.gbISBN] = .error(.network)
        let book = try #require(await service(StubHTTPClient(routes)).lookup("9780593135204").books.first)
        #expect(book.source == .openLibrary)
        #expect(book.coverURL == nil)
    }

    @Test func anEditionCoverSkipsGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olEdition: .fixture("ol-edition-9780593135204.json"),
            StubURL.olAuthor: .fixture("ol-author-andy-weir.json"),
        ])
        _ = await service(stub).lookup("9780593135204")
        #expect(await stub.calls.allSatisfy { $0.host != "www.googleapis.com" })
    }

    // MARK: GCD for comic trades

    static let gargoyle = GCDIssue(
        id: 2867693, seriesName: "Batman: Gargoyle of Gotham: The Deluxe Edition", number: "[nn]", title: "",
        onSaleDate: "2026-09-15", publisher: "DC Comics",
        notes: "Collects Batman: Gargoyle of Gotham (DC, 2023 series) #1-4.\r\n\r\nMore.", coverURL: nil)
    static let olTrade = BookCandidate(
        title: "Gargoyle of Gotham Deluxe", author: "Rafael Grampá", isbn: "9781799501176", pageCount: 200,
        coverURL: URL(string: "https://covers.openlibrary.org/b/id/1-M.jpg"), year: 2025,
        source: .openLibrary, sourceID: "/works/OL1W")

    @Test func aTradeFoundByBoth() {
        let merged = LookupService.merge(gcd: Self.gargoyle, books: [Self.olTrade], isbn: "9781799501176")
        #expect(merged.count == 1)
        let book = merged[0]
        #expect(book.title == "Batman: Gargoyle of Gotham: The Deluxe Edition")
        #expect(book.author == "Rafael Grampá")
        #expect(book.pageCount == 200)
        #expect(book.coverURL == Self.olTrade.coverURL)
        #expect(book.year == 2026)
        #expect(book.source == .openLibrary)
        #expect(book.sourceID == "/works/OL1W")
        #expect(book.isComic)
        #expect(book.collects == "Collects Batman: Gargoyle of Gotham (DC, 2023 series) #1-4.")
    }

    @Test func aTradeFoundByGCDOnly() {
        let book = LookupService.merge(gcd: Self.gargoyle, books: [], isbn: "9781799501176")[0]
        #expect(book.source == .gcd)
        #expect(book.sourceID == "2867693")
        #expect(book.author == "")
        #expect(book.isbn == "9781799501176")
    }

    @Test func noGCDLeavesBooksAlone() {
        #expect(LookupService.merge(gcd: nil, books: [Self.olTrade], isbn: "9781799501176") == [Self.olTrade])
    }

    @Test func aTradeLookupAsksGCD() async throws {
        let stub = StubHTTPClient([
            StubURL.gargoyleOfficial: .fixture("gcd-isbn-empty.json"),
            StubURL.gargoyleLonger: .fixture("gcd-isbn-gargoyle.json"),
            "https://openlibrary.org/isbn/9781799501176.json": .error(.badStatus(404)),
            StubURL.gbSearch("isbn:9781799501176"): .fixture("gb-empty.json"),
        ])
        let result = await service(stub, withGCD: true).lookup("9781799501176")
        let book = try #require(result.books.first)
        #expect(result.books.count == 1)
        #expect(book.source == .gcd)
        #expect(book.collects != nil)
    }

    private var novelRoutes: [String: StubHTTPClient.Response] {
        [StubURL.olEdition: .fixture("ol-edition-9780593135204.json"),
         StubURL.olAuthor: .fixture("ol-author-andy-weir.json")]
    }

    private func novelResult(gcd: StubHTTPClient.Response) async -> LookupResults {
        var routes = novelRoutes
        routes[StubURL.gcdISBN("978-0-593-13520-4")] = gcd
        routes[StubURL.gcdISBN("978-0-5931-3520-4")] = gcd
        return await service(StubHTTPClient(routes), withGCD: true).lookup("9780593135204")
    }

    @Test func aNovelIsUnchangedByAGCDMiss() async {
        let without = await service(StubHTTPClient(novelRoutes)).lookup("9780593135204")
        let with = await novelResult(gcd: .fixture("gcd-isbn-empty.json"))
        #expect(with == without)
        #expect(with.books.first?.source == .openLibrary)
        #expect(with.books.first?.isComic == false)
    }

    @Test(arguments: [LookupError.badStatus(429), .network])
    func aGCDFailureKeepsTheBookResult(_ failure: LookupError) async {
        let without = await service(StubHTTPClient(novelRoutes)).lookup("9780593135204")
        #expect(await novelResult(gcd: .error(failure)) == without)
    }

    @Test func aTwelveDigitUPCMakesNoDetailRequests() async {
        let stub = StubHTTPClient([StubURL.metronUPCPrefix("761941385846"): .fixture("metron-upc-prefix-page1.json")])
        let result = await service(stub, credentials: login).lookup("761941385846")
        #expect(result.issues.count == 3)
        #expect(await stub.calls.count == 1)
    }

    /// GCD only adds to a trade, so a novel's result doesn't wait long for it.
    @Test func aSlowGCDDoesNotSlowANovel() async {
        let without = await service(StubHTTPClient(novelRoutes)).lookup("9780593135204")
        let clock = ContinuousClock()
        var result = LookupResults()
        let took = await clock.measure {
            result = await novelResult(gcd: .delayed(.seconds(5), then: .fixture("gcd-isbn-gargoyle.json")))
        }
        #expect(took < .seconds(2.5))
        #expect(result == without)
    }
}
