import Foundation
import SwiftData
import Testing
@testable import RememberKit

@MainActor
@Suite struct AddBookFlowTests {
    let container: ModelContainer
    let library: Library
    let previous = Destination.book(UUID())
    static let login = InMemoryCredentialStore([.metronUsername: "reader", .metronPassword: "secret"])
    static let phm = "project hail mary"
    static let upc = "76194138741301411"
    static let coverURL = "https://static.metron.cloud/media/issue/2024/152001.jpg"

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
    }

    private func flow(_ query: String, _ routes: [String: StubHTTPClient.Response],
                      credentials: InMemoryCredentialStore = AddBookFlowTests.login) -> (AddBookFlow, StubHTTPClient) {
        let stub = StubHTTPClient(routes)
        let lookup = LookupService(openLibrary: OpenLibraryClient(http: stub),
                                   googleBooks: GoogleBooksClient(http: stub),
                                   metron: MetronClient(http: stub, credentials: credentials),
                                   http: stub)
        let refresher = IssueListRefresher(library: library, lookup: lookup)
        return (AddBookFlow(query: query, previous: previous, lookup: lookup, library: library,
                            refresher: refresher), stub)
    }

    private var bookRoutes: [String: StubHTTPClient.Response] {
        [StubURL.olSearch(Self.phm): .fixture("ol-search-project-hail-mary.json"),
         StubURL.metronSeriesSearch(Self.phm): .fixture("metron-upc-empty.json")]
    }

    private var upcRoutes: [String: StubHTTPClient.Response] {
        [StubURL.metronUPC(Self.upc): .fixture("metron-upc-absolute-batman-1.json"),
         StubURL.metronIssue(152001): .fixture("metron-issue-152001.json"),
         StubURL.metronSeries(7700): .fixture("metron-series-7700.json"),
         StubURL.metronIssueList(7700): .fixture("metron-issue-list-7700.json"),
         Self.coverURL: .fixture("metron-series-7700.json")]
    }

    private func olDocsCount() throws -> Int {
        let url = Bundle.module.url(forResource: "ol-search-project-hail-mary.json", withExtension: nil,
                                    subdirectory: "Fixtures")!
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        return min(10, (json["docs"] as! [Any]).count)
    }

    private func bookCount() throws -> Int {
        try container.mainContext.fetchCount(FetchDescriptor<Book>())
    }

    // MARK: Normal path (v1-core)

    @Test func startShowsResults() async throws {
        let (flow, _) = flow(Self.phm, bookRoutes)
        await flow.start()
        guard case .results = flow.state else { Issue.record("expected .results"); return }
        #expect(flow.results.books.count == (try olDocsCount()))
    }

    @Test func pickThenChooseUnitThenWrite() async throws {
        let (flow, _) = flow(Self.phm, bookRoutes)
        await flow.start()
        flow.pick(flow.results.books[0])
        guard case .chooseUnit = flow.state else { Issue.record("expected .chooseUnit"); return }
        await flow.chooseUnit(.page, chapterCount: nil)
        guard case .askWrite(let book) = flow.state else { Issue.record("expected .askWrite"); return }
        #expect(try library.book(id: book.id) != nil)
        flow.answerWrite(true)
        guard case .done(.entry) = flow.state else { Issue.record("expected .done(.entry)"); return }
    }

    @Test func answerWriteNo() async throws {
        let (flow, _) = flow(Self.phm, bookRoutes)
        await flow.start()
        flow.pick(flow.results.books[0])
        await flow.chooseUnit(.page, chapterCount: nil)
        guard case .askWrite(let book) = flow.state else { Issue.record("expected .askWrite"); return }
        flow.answerWrite(false)
        #expect(flow.state.destination == .book(book.id))
    }

    // MARK: Duplicates (v1-core)

    private func addedCandidate() async throws -> (AddBookFlow, Book) {
        let (flow, _) = flow(Self.phm, bookRoutes)
        await flow.start()
        let book = try library.addBook(flow.results.books[0], unit: .page, chapterCount: nil, cover: nil)
        return (flow, book)
    }

    @Test func currentDuplicateOpensTheBook() async throws {
        let (flow, book) = try await addedCandidate()
        flow.pick(flow.results.books[0])
        guard case .duplicate(.current, _) = flow.state else { Issue.record("expected .current"); return }
        flow.openExisting()
        #expect(flow.state.destination == .book(book.id))
    }

    @Test func finishedDuplicateReadsAgain() async throws {
        let (flow, book) = try await addedCandidate()
        try library.finish(book)
        flow.pick(flow.results.books[0])
        guard case .duplicate(.finished, _) = flow.state else { Issue.record("expected .finished"); return }
        flow.readAgain()
        guard case .done(.entry) = flow.state else { Issue.record("expected .done(.entry)"); return }
        #expect(book.readings?.count == 2)
    }

    @Test func possibleDuplicateAddAnyway() async throws {
        let (flow, _) = flow(Self.phm, bookRoutes)
        await flow.start()
        let first = flow.results.books[0]
        try library.addBook(.manual(title: first.title, author: first.author, pageCount: nil),
                            unit: .page, chapterCount: nil, cover: nil)
        flow.pick(first)
        guard case .duplicate(.possible, _) = flow.state else { Issue.record("expected .possible"); return }
        await flow.addAnyway()
        guard case .chooseUnit = flow.state else { Issue.record("expected .chooseUnit"); return }
    }

    // MARK: Back and cancel (v1-core)

    @Test func backFromADuplicateAfterPick() async throws {
        let (flow, _) = try await addedCandidate()
        flow.pick(flow.results.books[0])
        flow.back()
        guard case .results = flow.state else { Issue.record("expected .results"); return }
    }

    @Test func backFromADuplicateAfterManual() async throws {
        let (flow, _) = try await addedCandidate()
        let first = flow.results.books[0]
        flow.openManualForm()
        flow.submitManual(title: first.title, author: first.author, pageCount: nil)
        guard case .duplicate = flow.state else { Issue.record("expected .duplicate"); return }
        flow.back()
        guard case .manualForm = flow.state else { Issue.record("expected .manualForm"); return }
    }

    @Test func manualFormBackGoesToResults() {
        let (flow, _) = flow(Self.phm, bookRoutes)
        flow.openManualForm()
        guard case .manualForm = flow.state else { Issue.record("expected .manualForm"); return }
        flow.back()
        guard case .results = flow.state else { Issue.record("expected .results"); return }
    }

    @Test func cancelGoesBack() {
        let (flow, _) = flow(Self.phm, bookRoutes)
        flow.cancel()
        #expect(flow.state.destination == previous)
    }

    // MARK: Failures (v1-core)

    @Test func nothingFoundShowsEmptyResults() async {
        let (flow, _) = flow("zzz", [:])
        await flow.start()
        guard case .results = flow.state else { Issue.record("expected .results"); return }
        #expect(flow.results.books.isEmpty)
    }

    @Test func aFailedCoverStillSaves() async throws {
        var routes = bookRoutes
        routes["https://covers.openlibrary.org"] = .error(.network)
        let (flow, _) = flow(Self.phm, routes)
        await flow.start()
        flow.pick(flow.results.books[0])
        await flow.chooseUnit(.page, chapterCount: nil)
        guard case .askWrite(let book) = flow.state else { Issue.record("expected .askWrite"); return }
        #expect(book.coverImage == nil)
    }

    @Test func blankManualTitle() {
        let (flow, _) = flow(Self.phm, bookRoutes)
        flow.openManualForm()
        flow.submitManual(title: "  ", author: "", pageCount: nil)
        #expect(flow.error == "Title can't be empty.")
        guard case .manualForm = flow.state else { Issue.record("expected .manualForm"); return }
    }

    // MARK: Comics (C17)

    @Test func aUPCWithOneIssueStillShowsResults() async throws {
        let (flow, _) = flow(Self.upc, upcRoutes)
        await flow.start()
        guard case .results = flow.state else { Issue.record("expected .results"); return }
        #expect(flow.results.issues.count == 1)
        #expect(try bookCount() == 0)
    }

    @Test func aUPCIssueThenMarkRead() async throws {
        let (flow, _) = flow(Self.upc, upcRoutes)
        await flow.start()
        await flow.pick(issue: flow.results.issues[0])
        guard case .askIssue(let bookID, let issue) = flow.state else { Issue.record("expected .askIssue"); return }
        #expect(issue.label == "1")
        let book = try #require(try library.book(id: bookID))
        #expect(book.isSeries)
        #expect(book.publisher != nil)
        #expect(book.coverImage != nil)

        flow.answerIssue(.markRead)
        #expect(flow.state.destination == .book(bookID))
        let entries = book.openReading?.entries ?? []
        #expect(entries.count == 1)
        #expect(entries.first?.isMark == true)
        #expect(entries.first?.progressLabel == "1")
        await flow.refreshTask?.value
    }

    @Test func answerIssueWrite() async throws {
        let (flow, _) = flow(Self.upc, upcRoutes)
        await flow.start()
        await flow.pick(issue: flow.results.issues[0])
        await flow.refreshTask?.value
        flow.answerIssue(.write)
        guard case .done(.entry(let id)) = flow.state else { Issue.record("expected .done(.entry)"); return }
        let entry = try #require(try library.entry(id: id))
        #expect(entry.progressSourceID == "152001")
        #expect(entry.progressValue == 1)
    }

    @Test func twelveDigitsShowsEveryIssueInTheRun() async throws {
        let (flow, _) = flow("761941387413", [
            StubURL.metronUPCPrefix("761941387413"): .fixture("metron-upc-prefix-page1.json"),
        ])
        await flow.start()
        guard case .results = flow.state else { Issue.record("expected .results"); return }
        #expect(flow.results.issues.count == 3)
    }

    @Test func aSeriesPickAsksToWriteAndStartsTheRefresh() async throws {
        let (flow, stub) = flow("absolute batman", upcRoutes)
        let series = SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                     publisher: nil, issueCount: 14)
        await flow.pick(series: series)
        guard case .askWrite(let book) = flow.state else { Issue.record("expected .askWrite"); return }
        #expect(book.isSeries)
        await flow.refreshTask?.value
        #expect(await stub.calls.contains { $0.absoluteString == StubURL.metronIssueList(7700) })
        #expect(book.issues?.items.count == 6)
    }

    @Test func aSeriesBeingReadLogsTheIssue() async throws {
        let existing = try library.addSeries(
            SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024, publisher: nil, issueCount: nil),
            writers: "", issues: nil, cover: nil)
        let (flow, _) = flow(Self.upc, upcRoutes)
        await flow.start()
        await flow.pick(issue: flow.results.issues[0])
        guard case .duplicate(.current, .issue) = flow.state else { Issue.record("expected .duplicate"); return }
        flow.logIssue()
        guard case .askIssue(let bookID, _) = flow.state else { Issue.record("expected .askIssue"); return }
        #expect(bookID == existing.id)
        #expect(try bookCount() == 1)
    }

    @Test func aStoppedSeriesResumesAndKeepsEntries() async throws {
        let existing = try library.addSeries(
            SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024, publisher: nil, issueCount: nil),
            writers: "", issues: nil, cover: nil)
        try library.addMark(on: existing, value: nil, label: "1")
        try library.stopReading(existing)
        let (flow, _) = flow(Self.upc, upcRoutes)
        await flow.start()
        await flow.pick(issue: flow.results.issues[0])
        guard case .duplicate(.finished, .issue) = flow.state else { Issue.record("expected .duplicate"); return }
        flow.resumeExisting()
        guard case .askIssue(let bookID, _) = flow.state else { Issue.record("expected .askIssue"); return }
        #expect(bookID == existing.id)
        #expect(existing.isCurrent)
        #expect(existing.openReading?.entries?.count == 1)
    }

    @Test func addAnywayOnAPossibleSeriesSavesASecond() async throws {
        try library.addManualSeries(name: "Absolute Batman", publisher: nil)
        let (flow, _) = flow("absolute batman", upcRoutes)
        let series = SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                     publisher: nil, issueCount: 14)
        await flow.pick(series: series)
        guard case .duplicate(.possible, .series) = flow.state else { Issue.record("expected .possible"); return }
        await flow.addAnyway()
        await flow.refreshTask?.value
        guard case .askWrite = flow.state else { Issue.record("expected .askWrite"); return }
        #expect(try bookCount() == 2)
    }

    @Test func noLoginOnAUPC() async {
        let (flow, _) = flow(Self.upc, upcRoutes, credentials: InMemoryCredentialStore())
        await flow.start()
        guard case .needsMetronLogin = flow.state else { Issue.record("expected .needsMetronLogin"); return }
    }

    @Test func anotherMetronProblemOnAUPCShowsTheError() async {
        let (flow, _) = flow(Self.upc, [StubURL.metronUPC(Self.upc): .error(.busy)])
        await flow.start()
        guard case .results = flow.state else { Issue.record("expected .results"); return }
        #expect(flow.error == "Metron is busy, try again in a minute")
    }

    @Test func aTitleSearchNotesAMetronProblem() async {
        let (flow, _) = flow(Self.phm, bookRoutes, credentials: InMemoryCredentialStore())
        await flow.start()
        #expect(flow.metronNote == "Series results need a Metron login")
        #expect(flow.error == nil)
    }

    @Test func aTitleSearchWithNoProblemHasNoNote() async {
        let (flow, _) = flow(Self.phm, bookRoutes)
        await flow.start()
        #expect(flow.metronNote == nil)
    }

    @Test func isComicSavesACollectedEdition() async throws {
        let (flow, _) = flow(Self.phm, bookRoutes)
        await flow.start()
        flow.pick(flow.results.books[0])
        await flow.chooseUnit(.page, chapterCount: nil, isComic: true)
        guard case .askWrite(let book) = flow.state else { Issue.record("expected .askWrite"); return }
        #expect(book.formatValue == .collected)
    }

    @Test func manualSeries() throws {
        let (flow, _) = flow("saga", [:])
        flow.openManualForm()
        flow.submitManualSeries(name: "  ", publisher: nil)
        #expect(flow.error == "Title can't be empty.")
        guard case .manualForm = flow.state else { Issue.record("expected .manualForm"); return }

        flow.submitManualSeries(name: "Saga", publisher: "Image")
        guard case .askWrite(let book) = flow.state else { Issue.record("expected .askWrite"); return }
        #expect(book.isSeries)
        #expect(book.source == "manual")
    }

    // MARK: Re-entry and cancel

    private var slowSeriesRoutes: [String: StubHTTPClient.Response] {
        var routes = upcRoutes
        routes[StubURL.metronSeries(7700)] = .delayed(.milliseconds(200), then: .fixture("metron-series-7700.json"))
        return routes
    }

    private let batman = SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                         publisher: nil, issueCount: 14)

    @Test func cancelDuringASaveSavesNothing() async throws {
        let (flow, _) = flow("absolute batman", slowSeriesRoutes)
        let batman = self.batman
        let task = Task { await flow.pick(series: batman) }
        try await Task.sleep(for: .milliseconds(50))
        flow.cancel()
        await task.value
        await flow.refreshTask?.value
        #expect(flow.state.destination == previous)
        #expect(try bookCount() == 0)
    }

    @Test func aDoublePickSavesOneSeries() async throws {
        let (flow, _) = flow("absolute batman", slowSeriesRoutes)
        let batman = self.batman
        let first = Task { await flow.pick(series: batman) }
        let second = Task { await flow.pick(series: batman) }
        await first.value
        await second.value
        await flow.refreshTask?.value
        #expect(try bookCount() == 1)
    }

    @Test func cancelDuringTheLookupKeepsTheCancel() async throws {
        var routes = bookRoutes
        routes[StubURL.olSearch(Self.phm)] = .delayed(.milliseconds(200), then: .fixture("ol-search-project-hail-mary.json"))
        let (flow, _) = flow(Self.phm, routes)
        let task = Task { await flow.start() }
        try await Task.sleep(for: .milliseconds(50))
        flow.cancel()
        await task.value
        #expect(flow.state.destination == previous)
    }

    @Test func aQueryWithATrailingNewlineIsStillAUPC() async {
        let (flow, _) = flow(Self.upc + "\n", upcRoutes, credentials: InMemoryCredentialStore())
        await flow.start()
        guard case .needsMetronLogin = flow.state else { Issue.record("expected .needsMetronLogin"); return }
    }

    // MARK: Step 5 review

    @Test func writingAnIssueIsRecorded() async throws {
        let (flow, _) = flow(Self.upc, upcRoutes)
        await flow.start()
        await flow.pick(issue: flow.results.issues[0])
        #expect(!flow.wroteIssue)
        flow.answerIssue(.write)
        #expect(flow.wroteIssue)
        await flow.refreshTask?.value
    }

    @Test func cancellingIsNotWritingAnIssue() {
        let (flow, _) = flow(Self.phm, bookRoutes)
        flow.cancel()
        #expect(!flow.wroteIssue)
    }

    @Test func cancelAfterDoneKeepsWhereItEnded() async throws {
        let (flow, _) = flow(Self.phm, bookRoutes)
        await flow.start()
        flow.pick(flow.results.books[0])
        await flow.chooseUnit(.page, chapterCount: nil)
        flow.answerWrite(false)
        let ended = flow.state.destination
        flow.cancel()
        #expect(flow.state.destination == ended)
    }

    // MARK: Empty, and from a picked issue

    static let issueOne = IssueCandidate(
        metronID: 152001, label: "1",
        series: SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024,
                                publisher: nil, issueCount: nil),
        coverURL: URL(string: coverURL), writers: "Scott Snyder", coverDay: nil, storeDay: nil)

    private var pickedIssueRoutes: [String: StubHTTPClient.Response] {
        upcRoutes.filter { $0.key != StubURL.metronUPC(Self.upc) }
    }

    @Test func anEmptyQueryLooksNothingUp() async {
        let (flow, stub) = flow("", [:])
        await flow.start()
        guard case .results = flow.state else { Issue.record("expected .results"); return }
        #expect(flow.results.isEmpty)
        #expect(await stub.calls.isEmpty)
    }

    @Test func startingFromAPickedIssueSavesTheSeries() async throws {
        let (flow, _) = flow(Self.upc, pickedIssueRoutes)
        await flow.start(picking: Self.issueOne)
        // The series' issue list refresh would outlive the test's store.
        await flow.refreshTask?.value
        guard case .askIssue(_, let issue) = flow.state else { Issue.record("expected .askIssue"); return }
        #expect(issue.label == "1")
    }

    @Test func startingFromAPickedIssueChecksForDuplicates() async throws {
        _ = try library.addSeries(
            SeriesCandidate(metronID: 7700, name: "Absolute Batman", startYear: 2024, publisher: nil, issueCount: nil),
            writers: "", issues: nil, cover: nil)
        let (flow, _) = flow(Self.upc, pickedIssueRoutes)
        await flow.start(picking: Self.issueOne)
        guard case .duplicate(.current, .issue) = flow.state else { Issue.record("expected .duplicate"); return }
    }

    // MARK: A photo of my cover

    private var noCoverISBNRoutes: [String: StubHTTPClient.Response] {
        [StubURL.olEdition: .fixture("ol-edition-no-cover.json"),
         StubURL.olWork: .fixture("ol-work-project-hail-mary.json"),
         StubURL.olAuthor: .fixture("ol-author-andy-weir.json"),
         StubURL.gbISBN: .fixture("gb-empty.json")]
    }

    private func addedWithNoCover(fromScan: Bool) async -> (AddBookFlow, Book?) {
        let (flow, _) = flow("9780593135204", noCoverISBNRoutes)
        flow.fromScan = fromScan
        await flow.start()
        flow.pick(flow.results.books[0])
        await flow.chooseUnit(.page, chapterCount: nil)
        guard case .askWrite(let book) = flow.state else { Issue.record("expected .askWrite"); return (flow, nil) }
        return (flow, book)
    }

    @Test func aScannedBookWithNoCoverOffersAPhoto() async throws {
        let (flow, book) = await addedWithNoCover(fromScan: true)
        let added = try #require(book)
        #expect(flow.offersCoverPhoto)
        flow.setCover(Data([0xFF, 0xD8, 0xFF]))
        #expect(added.coverImage == Data([0xFF, 0xD8, 0xFF]))
        #expect(!flow.offersCoverPhoto)
        guard case .askWrite = flow.state else { Issue.record("expected .askWrite"); return }
    }

    @Test func aTypedBookDoesNotOfferAPhoto() async {
        let (flow, _) = await addedWithNoCover(fromScan: false)
        #expect(!flow.offersCoverPhoto)
    }

    // MARK: Starting at the issue I added

    static func issue(_ number: Int) -> IssueCandidate {
        IssueCandidate(metronID: 152000 + number, label: "\(number)", series: issueOne.series,
                       coverURL: URL(string: coverURL), writers: "", coverDay: nil, storeDay: nil)
    }

    private func addedFromIssue(_ number: Int, answer: AddBookFlow.IssueAnswer) async throws -> Book {
        let (flow, _) = flow(Self.upc, pickedIssueRoutes)
        await flow.start(picking: Self.issue(number))
        await flow.refreshTask?.value
        guard case .askIssue(let bookID, _) = flow.state else { throw TestFailure("expected .askIssue") }
        flow.answerIssue(answer)
        await flow.startingPointTask?.value
        return try #require(try library.book(id: bookID))
    }

    @Test func notNowOnANewerIssueCountsTheEarlierOnesAsRead() async throws {
        let book = try await addedFromIssue(2, answer: .notNow)
        let reading = try #require(book.openReading)
        #expect(book.currentStop(in: reading)?.value == 1)
        #expect(book.issues?.next(after: book.currentStop(in: reading)?.value)?.label == "2")
    }

    @Test func notNowOnTheFirstIssueAddsNothing() async throws {
        let book = try await addedFromIssue(1, answer: .notNow)
        #expect(book.allEntriesByDate.isEmpty)
    }

    @Test func markingANewerIssueReadStillStopsThere() async throws {
        let book = try await addedFromIssue(3, answer: .markRead)
        let reading = try #require(book.openReading)
        #expect(book.currentStop(in: reading)?.value == 3)
    }

    // MARK: The heading names the book, not the number

    @Test func theHeadingShowsThePickedTitleNotTheISBN() async throws {
        let (flow, _) = flow("9780593135204", [
            StubURL.olEdition: .fixture("ol-edition-9780593135204.json"),
            StubURL.olAuthor: .fixture("ol-author-andy-weir.json"),
        ])
        await flow.start()
        #expect(flow.heading == "Add")
        flow.pick(flow.results.books[0])
        guard case .chooseUnit = flow.state else { Issue.record("expected .chooseUnit"); return }
        #expect(flow.heading == "Add “Project Hail Mary”")
    }

    @Test func theHeadingForAnIssueNamesTheSeriesAndNumber() async throws {
        let (flow, _) = flow(Self.upc, pickedIssueRoutes)
        await flow.start(picking: Self.issueOne)
        await flow.refreshTask?.value
        #expect(flow.heading == "Add “Absolute Batman #1”")
    }

    @Test func theHeadingByHandUsesTheTypedTitle() {
        let (flow, _) = flow("9780593135204", [:])
        flow.openManualForm()
        #expect(flow.heading == "Add")
        flow.submitManual(title: "Neuromancer", author: "William Gibson", pageCount: 271)
        #expect(flow.heading == "Add “Neuromancer”")
    }
}

struct TestFailure: Error {
    let message: String
    init(_ message: String) { self.message = message }
}
