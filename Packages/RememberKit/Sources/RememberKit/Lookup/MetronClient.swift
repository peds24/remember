import Foundation

/// Metron, the comics database: single issues by barcode, series search, and
/// a series' issue list. Every request needs my Metron login.
public struct MetronClient: Sendable {
    private let http: any HTTPClient
    private let credentials: any CredentialStore
    private static let base = "https://metron.cloud/api"

    public init(http: any HTTPClient, credentials: any CredentialStore) {
        self.http = http
        self.credentials = credentials
    }

    // MARK: Issues by barcode

    /// The issues with this UPC (with or without the add-on), up to 5, each
    /// with its series. A failed detail request drops only that issue.
    public func issues(upc: String) async throws -> [IssueCandidate] {
        let headers = try authHeaders()
        let url = queryURL("\(Self.base)/issue/", [URLQueryItem(name: "upc", value: upc)])
        let refs = try decode(Page<Ref>.self, from: try await fetch(url, headers)).results.prefix(5)

        let outcomes = await withTaskGroup(of: (Int, Result<IssueCandidate, Error>).self) { group in
            for (index, ref) in refs.enumerated() {
                group.addTask {
                    do { return (index, .success(try await issue(id: ref.id, headers: headers))) }
                    catch { return (index, .failure(error)) }
                }
            }
            var outcomes: [(Int, Result<IssueCandidate, Error>)] = []
            for await outcome in group { outcomes.append(outcome) }
            return outcomes.sorted { $0.0 < $1.0 }.map(\.1)
        }
        let found = outcomes.compactMap { try? $0.get() }
        if found.isEmpty, case .failure(let error)? = outcomes.first { throw error }
        return found
    }

    /// The issues whose UPC starts with these 12 digits, for a comic whose
    /// add-on didn't read. List data only (no writers), at most 2 pages,
    /// newest store date first, at most 10. If the list leaves out a series'
    /// ID, one issue's details fill it in for every issue of that series.
    public func issues(upcPrefix: String) async throws -> [IssueCandidate] {
        let headers = try authHeaders()
        var items: [ListIssue] = []
        var next: URL? = queryURL("\(Self.base)/issue/", [URLQueryItem(name: "upc_starts_with", value: upcPrefix)])
        for _ in 0..<2 {
            guard let url = next else { break }
            let page = try decode(Page<ListIssue>.self, from: try await fetch(url, headers))
            items += page.results
            next = try page.next.map(Self.safeNextPage)
        }
        let newest = items
            .sorted { ($0.store_date ?? "") > ($1.store_date ?? "") }
            .prefix(10)

        var seriesIDs: [String: Int] = [:]
        for item in newest {
            if let id = item.series.id { seriesIDs[item.series.name] = id }
        }
        for item in newest where seriesIDs[item.series.name] == nil {
            if let detail = try? await issue(id: item.id, headers: headers) {
                seriesIDs[item.series.name] = detail.series.metronID
            }
        }
        return newest.compactMap { item in
            guard let seriesID = seriesIDs[item.series.name] else { return nil }
            return IssueCandidate(
                metronID: item.id,
                label: item.number,
                series: SeriesCandidate(metronID: seriesID, name: Self.withoutYear(item.series.name),
                                        startYear: item.series.year_began, publisher: nil, issueCount: nil),
                coverURL: item.image.flatMap(URL.init(string:)),
                writers: "",
                coverDay: item.cover_date,
                storeDay: item.store_date
            )
        }
    }

    private func issue(id: Int, headers: [String: String]) async throws -> IssueCandidate {
        let url = URL(string: "\(Self.base)/issue/\(id)/")!
        let detail = try decode(IssueDetail.self, from: try await fetch(url, headers))
        return IssueCandidate(
            metronID: detail.id,
            label: detail.number,
            series: SeriesCandidate(metronID: detail.series.id, name: detail.series.name,
                                    startYear: detail.series.year_began,
                                    publisher: detail.publisher?.name, issueCount: nil),
            coverURL: detail.image.flatMap(URL.init(string:)),
            writers: Self.writers(detail.credits ?? []),
            coverDay: detail.cover_date,
            storeDay: detail.store_date
        )
    }

    // MARK: Series

    /// Series matching every word, first page only (up to 100). The display
    /// name's trailing " (2024)" is removed.
    public func series(name: String) async throws -> [SeriesCandidate] {
        let headers = try authHeaders()
        let url = queryURL("\(Self.base)/series/", [URLQueryItem(name: "name", value: name)])
        let page = try decode(Page<SeriesListItem>.self, from: try await fetch(url, headers))
        return page.results.map {
            SeriesCandidate(metronID: $0.id, name: Self.withoutYear($0.series),
                            startYear: $0.year_began, publisher: nil, issueCount: $0.issue_count)
        }
    }

    /// A forgiving search: `SeriesSearch`'s queries one at a time, stopping
    /// once there are enough, then ranked. Only the first query's failure is
    /// thrown; a later one just ends the search.
    public func searchSeries(_ text: String) async throws -> [SeriesCandidate] {
        var found: [SeriesCandidate] = []
        for (index, query) in SeriesSearch.queries(for: text).enumerated() {
            do {
                found += try await series(name: query)
            } catch {
                if index == 0 { throw error }
                break
            }
            if Set(found.map(\.metronID)).count >= SeriesSearch.enough { break }
        }
        return SeriesSearch.rank(found, for: text)
    }

    public func seriesDetail(id: Int) async throws -> SeriesCandidate {
        let headers = try authHeaders()
        let url = URL(string: "\(Self.base)/series/\(id)/")!
        let detail = try decode(SeriesDetail.self, from: try await fetch(url, headers))
        return SeriesCandidate(metronID: detail.id, name: detail.name, startYear: detail.year_began,
                               publisher: detail.publisher?.name, issueCount: detail.issue_count)
    }

    /// Every issue in the series, following `next` until the last page.
    ///
    /// `next` comes from the response, so it's only followed on Metron's own
    /// host, always over https (the login goes with every request), and a
    /// page already fetched ends the list with `.decoding`.
    public func issueList(seriesID: Int) async throws -> IssueList {
        let headers = try authHeaders()
        var next: URL? = URL(string: "\(Self.base)/series/\(seriesID)/issue_list/")
        var fetched = Set<URL>()
        var items: [IssueList.Item] = []
        while let url = next {
            guard fetched.insert(url).inserted else { throw LookupError.decoding }
            let data = try await fetch(url, headers)
            let results: [ListItem]
            if let page = try? JSONDecoder().decode(Page<ListItem>.self, from: data) {
                results = page.results
                next = try page.next.map(Self.safeNextPage)
            } else {
                results = try decode([ListItem].self, from: data)
                next = nil
            }
            items += results.map {
                IssueList.Item(metronID: $0.id, label: $0.number,
                               coverURL: $0.image.flatMap(URL.init(string:)),
                               coverDay: $0.cover_date, storeDay: $0.store_date)
            }
        }
        return IssueList(items: items)
    }

    // MARK: Requests

    private func authHeaders() throws -> [String: String] {
        guard let user = credentials.get(.metronUsername), !user.isEmpty,
              let password = credentials.get(.metronPassword), !password.isEmpty else {
            throw LookupError.missingLogin
        }
        return ["Authorization": "Basic " + Data("\(user):\(password)".utf8).base64EncodedString()]
    }

    private func fetch(_ url: URL, _ headers: [String: String]) async throws -> Data {
        do {
            return try await http.get(url, headers: headers)
        } catch LookupError.badStatus(401) {
            throw LookupError.unauthorized
        } catch LookupError.badStatus(429) {
            throw LookupError.busy
        }
    }

    // MARK: Mapping

    /// A `next` link on metron.cloud, moved to https. Anything else is refused,
    /// so the login never goes to another host.
    private static func safeNextPage(_ link: String) throws -> URL {
        guard var parts = URLComponents(string: link), parts.host == "metron.cloud",
              parts.scheme == "https" || parts.scheme == "http" else { throw LookupError.decoding }
        parts.scheme = "https"
        guard let url = parts.url else { throw LookupError.decoding }
        return url
    }

    /// The credited writers, else everyone credited, without repeats.
    static func writers(_ credits: [Credit]) -> String {
        let writers = credits.filter { $0.role.contains { $0.name.lowercased().contains("writer") } }
        var seen = Set<String>()
        return (writers.isEmpty ? credits : writers)
            .map(\.creator)
            .filter { seen.insert($0).inserted }
            .joined(separator: ", ")
    }

    /// "Absolute Batman (2024)" → "Absolute Batman".
    static func withoutYear(_ name: String) -> String {
        name.replacing(/\s*\(\d{4}\)$/, with: "")
    }

    // MARK: Response shapes

    private struct Page<T: Decodable>: Decodable {
        let next: String?
        let results: [T]
    }

    private struct Ref: Decodable { let id: Int }

    /// An issue in a list: no credits or publisher, and the series' ID may
    /// be missing.
    private struct ListIssue: Decodable {
        struct Series: Decodable {
            let id: Int?
            let name: String
            let year_began: Int?
        }
        let id: Int
        let number: String
        let series: Series
        let cover_date: String?
        let store_date: String?
        let image: String?
    }

    struct Named: Decodable { let name: String }

    private struct SeriesRef: Decodable {
        let id: Int
        let name: String
        let year_began: Int?
    }

    struct Credit: Decodable {
        let creator: String
        let role: [Named]
    }

    private struct IssueDetail: Decodable {
        let id: Int
        let number: String
        let series: SeriesRef
        let publisher: Named?
        let cover_date: String?
        let store_date: String?
        let image: String?
        let credits: [Credit]?
    }

    private struct SeriesListItem: Decodable {
        let id: Int
        let series: String
        let year_began: Int?
        let issue_count: Int?
    }

    private struct SeriesDetail: Decodable {
        let id: Int
        let name: String
        let year_began: Int?
        let publisher: Named?
        let issue_count: Int?
    }

    private struct ListItem: Decodable {
        let id: Int
        let number: String
        let cover_date: String?
        let store_date: String?
        let image: String?
    }
}
