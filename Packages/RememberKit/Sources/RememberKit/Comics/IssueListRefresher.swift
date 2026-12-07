import Foundation

/// Keeps a Metron series' saved issue list up to date, and fills in a
/// missing cover from the first issue. A failure leaves the old list.
@MainActor
public final class IssueListRefresher {
    private let library: Library
    private let lookup: LookupService
    private let now: () -> Date
    private var inFlight: Set<UUID> = []

    /// A list older than this is refreshed when the series is shown.
    public static let maxAge: TimeInterval = 24 * 3600

    public init(library: Library, lookup: LookupService, now: @escaping () -> Date = Date.init) {
        self.library = library
        self.lookup = lookup
        self.now = now
    }

    /// Refreshes a Metron series whose list was never fetched or is more
    /// than a day old.
    public func refreshIfStale(_ book: Book) async {
        guard isRefreshable(book) else { return }
        if let fetched = book.issueListFetchedAt, now().timeIntervalSince(fetched) <= Self.maxAge { return }
        await refresh(book)
    }

    /// Fetches the list now. A series already refreshing isn't fetched twice.
    public func refresh(_ book: Book) async {
        guard isRefreshable(book), let seriesID = book.sourceID else { return }
        let id = book.id
        guard inFlight.insert(id).inserted else { return }
        defer { inFlight.remove(id) }

        // The series can be deleted while a request is out, so it's fetched
        // again by ID after each one.
        guard let list = await lookup.issueList(seriesID: seriesID),
              let fresh = try? library.book(id: id) else { return }
        try? library.replaceIssueList(list, on: fresh)

        guard fresh.coverImage == nil, let url = list.items.first?.coverURL,
              let data = await lookup.downloadCover(url),
              let current = try? library.book(id: id) else { return }
        try? library.setCoverIfMissing(data, on: current)
    }

    private func isRefreshable(_ book: Book) -> Bool {
        book.isSeries && book.source == BookSource.metron.rawString
    }
}
