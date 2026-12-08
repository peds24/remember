import Foundation
import os

/// What a lookup found: books (Open Library, Google Books), comic series and
/// single issues (Metron), and what went wrong with Metron, if anything.
public struct LookupResults: Equatable, Sendable {
    public var books: [BookCandidate] = []
    public var series: [SeriesCandidate] = []
    public var issues: [IssueCandidate] = []
    public var metronProblem: LookupError?

    public init(books: [BookCandidate] = [], series: [SeriesCandidate] = [],
                issues: [IssueCandidate] = [], metronProblem: LookupError? = nil) {
        self.books = books
        self.series = series
        self.issues = issues
        self.metronProblem = metronProblem
    }

    /// Nothing was found, whatever `metronProblem` says.
    public var isEmpty: Bool { books.isEmpty && series.isEmpty && issues.isEmpty }
}

/// Routes a query to the right source, each under its own deadline. Never
/// throws. A cancelled lookup returns empty, so callers check
/// `Task.isCancelled` before showing the result.
///
/// *   An ISBN goes to Open Library, then Google Books.
/// *   A UPC (12 or 17 digits, or the EAN forms with a leading 0) goes to
///     Metron.
/// *   Anything else is a title search: books and Metron series at once.
public final class LookupService: Sendable {
    private let openLibrary: OpenLibraryClient
    private let googleBooks: GoogleBooksClient
    private let metron: MetronClient
    /// Nil leaves GCD out (most tests).
    private let gcd: GCDClient?
    private let http: any HTTPClient
    private let providerDeadline: Duration
    private let coverDeadline: Duration
    private let refreshDeadline: Duration
    /// How much longer an ISBN lookup waits for GCD once the book sources
    /// are back. GCD only adds to a trade, so a novel shouldn't wait on it.
    private let gcdGrace: Duration

    public init(openLibrary: OpenLibraryClient, googleBooks: GoogleBooksClient, metron: MetronClient,
                gcd: GCDClient? = nil,
                http: any HTTPClient,
                providerDeadline: Duration = .seconds(8),
                coverDeadline: Duration = .seconds(5),
                refreshDeadline: Duration = .seconds(30),
                gcdGrace: Duration = .seconds(1)) {
        self.openLibrary = openLibrary
        self.googleBooks = googleBooks
        self.metron = metron
        self.gcd = gcd
        self.http = http
        self.providerDeadline = providerDeadline
        self.coverDeadline = coverDeadline
        self.refreshDeadline = refreshDeadline
        self.gcdGrace = gcdGrace
    }

    public convenience init(http: any HTTPClient = URLSessionHTTPClient(), credentials: any CredentialStore) {
        self.init(openLibrary: OpenLibraryClient(http: http),
                  googleBooks: GoogleBooksClient(http: http, credentials: credentials),
                  metron: MetronClient(http: http, credentials: credentials),
                  gcd: GCDClient(http: http),
                  http: http)
    }

    public func lookup(_ query: String) async -> LookupResults {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return LookupResults() }

        if let isbn = ISBN.normalize(query) {
            // GCD runs next to Open Library, and once the books are back it
            // gets at most `gcdGrace` more, so a novel isn't slowed down.
            // Any GCD failure or lateness is just "no GCD extras".
            let deadline = providerDeadline
            let tradeTask = gcd.map { gcd in
                Task { (try? await withDeadline(deadline) { try await gcd.lookup(isbn13: isbn) }) ?? nil }
            }
            let found = await books(isbn: isbn, title: query)
            var trade: GCDIssue?
            if let tradeTask {
                trade = await Self.first(of: tradeTask, within: gcdGrace)
                tradeTask.cancel()
            }
            return LookupResults(books: Self.merge(gcd: trade, books: found, isbn: isbn))
        }
        if let upc = UPC.normalize(query) {
            let metron = self.metron
            // 12 digits (no add-on): every issue with that start.
            let byPrefix = upc.count == 12
            switch await metronCall({
                byPrefix ? try await metron.issues(upcPrefix: upc) : try await metron.issues(upc: upc)
            }) {
            case .success(let issues): return LookupResults(issues: issues)
            case .failure(let problem): return LookupResults(metronProblem: problem)
            }
        }

        let metron = self.metron
        async let series = metronCall { try await metron.searchSeries(query) }
        let books = await books(isbn: nil, title: query)
        switch await series {
        case .success(let found): return LookupResults(books: books, series: found)
        case .failure(let problem): return LookupResults(books: books, metronProblem: problem)
        }
    }

    /// The series' current issue list, or nil on any failure. A `sourceID`
    /// that isn't a number gives nil.
    public func issueList(seriesID: String) async -> IssueList? {
        guard let id = Int(seriesID) else { return nil }
        let metron = self.metron
        return try? await withDeadline(refreshDeadline) { try await metron.issueList(seriesID: id) }
    }

    public func seriesDetail(id: Int) async -> SeriesCandidate? {
        let metron = self.metron
        return try? await withDeadline(providerDeadline) { try await metron.seriesDetail(id: id) }
    }

    /// The cover's bytes, or nil if it fails or takes too long.
    public func downloadCover(_ url: URL) async -> Data? {
        let http = self.http
        return try? await withDeadline(coverDeadline) { try await http.get(url) }
    }

    static let log = Logger(subsystem: "Remember", category: "lookup")

    // MARK: Books

    /// The task's result if it finishes in time, else nil.
    private static func first(of task: Task<GCDIssue?, Never>, within grace: Duration) async -> GCDIssue? {
        await withTaskGroup(of: GCDIssue?.self) { group in
            group.addTask { await task.value }
            group.addTask {
                try? await Task.sleep(for: grace)
                return nil
            }
            let result = await group.next() ?? nil
            // The group waits for every child, and the one awaiting GCD
            // only returns once GCD's own task stops.
            task.cancel()
            group.cancelAll()
            return result
        }
    }

    /// A comic trade GCD knows: GCD's title, date, and "Collects", with the
    /// author, pages, and cover from Open Library or Google when they have
    /// them. It keeps their source and ID, so duplicate checks work as
    /// before; only a trade GCD alone found gets `.gcd`.
    static func merge(gcd: GCDIssue?, books: [BookCandidate], isbn: String) -> [BookCandidate] {
        guard let gcd else { return books }
        let base = books.first
        return [BookCandidate(
            title: gcd.displayTitle,
            author: base?.author ?? "",
            isbn: isbn,
            pageCount: base?.pageCount,
            coverURL: base?.coverURL ?? gcd.coverURL,
            year: gcd.year ?? base?.year,
            source: base?.source ?? .gcd,
            sourceID: base == nil ? String(gcd.id) : base?.sourceID,
            collects: gcd.collects,
            isComic: true
        )]
    }

    /// Open Library first, then Google Books if it errors, runs out of time,
    /// or finds nothing. At most 10.
    private func books(isbn: String?, title: String) async -> [BookCandidate] {
        let openLibrary = self.openLibrary
        let fromOpenLibrary = try? await withDeadline(providerDeadline) {
            if let isbn { try await openLibrary.lookup(isbn13: isbn) }
            else { try await openLibrary.search(title: title) }
        }
        if var books = fromOpenLibrary, !books.isEmpty {
            // Open Library's record for my ISBN may have no cover. Google
            // Books may have one for the same ISBN, so that edition's cover.
            if let isbn, books[0].coverURL == nil, !Task.isCancelled {
                let googleBooks = self.googleBooks
                let fromGoogle = try? await withDeadline(providerDeadline) {
                    try await googleBooks.lookup(isbn13: isbn)
                }
                books[0].coverURL = fromGoogle?.first?.coverURL
            }
            return Array(books.prefix(10))
        }

        // A cancelled lookup was replaced by a newer one. Don't spend a
        // Google request on it.
        if Task.isCancelled { return [] }
        let googleBooks = self.googleBooks
        let fromGoogle = try? await withDeadline(providerDeadline) {
            if let isbn { try await googleBooks.lookup(isbn13: isbn) }
            else { try await googleBooks.search(title: title) }
        }
        return Array((fromGoogle ?? []).prefix(10))
    }

    // MARK: Metron

    /// Runs a Metron call under the provider deadline. A `LookupError` comes
    /// back as it is, a timeout as `.timedOut`, anything else as `.network`.
    private func metronCall<T: Sendable>(
        _ work: @escaping @Sendable () async throws -> T
    ) async -> Result<T, LookupError> {
        do {
            return .success(try await withDeadline(providerDeadline, work))
        } catch let error as LookupError {
            // "Couldn't reach Metron" covers several causes; the log says which.
            Self.log.error("Metron lookup failed: \(String(describing: error), privacy: .public)")
            return .failure(error)
        } catch {
            Self.log.error("Metron lookup failed: \(String(describing: error), privacy: .public)")
            return .failure(.network)
        }
    }
}

/// Runs `work`, and throws `.timedOut` if it isn't done by `deadline`.
/// Whichever side loses is cancelled.
func withDeadline<T: Sendable>(_ deadline: Duration,
                               _ work: @escaping @Sendable () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await work() }
        group.addTask {
            try await Task.sleep(for: deadline)
            throw LookupError.timedOut
        }
        defer { group.cancelAll() }
        guard let result = try await group.next() else { throw LookupError.timedOut }
        return result
    }
}
