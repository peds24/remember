import Foundation

public enum LookupResult: Equatable, Sendable {
    /// At most 10 books.
    case found([BookCandidate])
    case nothing
}

/// Looks a book up on Open Library first and Google Books second, each under
/// its own deadline. Never throws: anything that goes wrong ends as `.nothing`.
/// A cancelled lookup also returns `.nothing`, so callers check
/// `Task.isCancelled` before showing the result.
public final class BookLookupService: Sendable {
    private let openLibrary: OpenLibraryClient
    private let googleBooks: GoogleBooksClient
    private let http: any HTTPClient
    private let providerDeadline: Duration
    private let coverDeadline: Duration

    public init(openLibrary: OpenLibraryClient, googleBooks: GoogleBooksClient,
                http: any HTTPClient,
                providerDeadline: Duration = .seconds(8),
                coverDeadline: Duration = .seconds(5)) {
        self.openLibrary = openLibrary
        self.googleBooks = googleBooks
        self.http = http
        self.providerDeadline = providerDeadline
        self.coverDeadline = coverDeadline
    }

    public convenience init(http: any HTTPClient = URLSessionHTTPClient()) {
        self.init(openLibrary: OpenLibraryClient(http: http),
                  googleBooks: GoogleBooksClient(http: http),
                  http: http)
    }

    /// An ISBN (10 or 13, hyphens fine) looks up that edition. Anything else
    /// is a title search.
    public func lookup(_ query: String) async -> LookupResult {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return .nothing }
        let isbn = ISBN.normalize(query)

        let openLibrary = self.openLibrary
        let fromOpenLibrary = try? await withDeadline(providerDeadline) {
            if let isbn { try await openLibrary.lookup(isbn13: isbn) }
            else { try await openLibrary.search(title: query) }
        }
        if let books = fromOpenLibrary, !books.isEmpty {
            return .found(Array(books.prefix(10)))
        }

        // A cancelled lookup was replaced by a newer one. Don't spend a
        // Google request on it.
        if Task.isCancelled { return .nothing }
        let googleBooks = self.googleBooks
        let fromGoogle = try? await withDeadline(providerDeadline) {
            if let isbn { try await googleBooks.lookup(isbn13: isbn) }
            else { try await googleBooks.search(title: query) }
        }
        if let books = fromGoogle, !books.isEmpty {
            return .found(Array(books.prefix(10)))
        }
        return .nothing
    }

    /// The cover's bytes, or nil if it fails or takes too long.
    public func downloadCover(_ url: URL) async -> Data? {
        let http = self.http
        return try? await withDeadline(coverDeadline) { try await http.get(url) }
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
