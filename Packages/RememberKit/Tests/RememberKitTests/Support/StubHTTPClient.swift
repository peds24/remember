import Foundation
@testable import RememberKit

/// Answers requests from canned responses. A request matches a registered URL
/// when the host, the path, and the set of decoded query items are equal.
actor StubHTTPClient: HTTPClient {
    indirect enum Response: Sendable {
        case fixture(String)
        case error(LookupError)
        case delayed(Duration, then: Response)
    }

    private struct Key: Hashable {
        let host: String
        let path: String
        let query: Set<String>

        init(_ url: URL) {
            let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
            host = parts?.host ?? ""
            path = parts?.path ?? ""
            query = Set((parts?.queryItems ?? []).map { item in
                let value = (item.value ?? "").replacingOccurrences(of: "+", with: " ")
                return item.name + "=" + (value.removingPercentEncoding ?? value)
            })
        }
    }

    private var routes: [Key: Response] = [:]
    private(set) var calls: [URL] = []
    /// The headers of each call, in the same order as `calls`.
    private(set) var headers: [[String: String]] = []

    init(_ routes: [String: Response] = [:]) {
        for (url, response) in routes {
            self.routes[Key(URL(string: url)!)] = response
        }
    }

    func get(_ url: URL, headers: [String: String]) async throws -> Data {
        calls.append(url)
        self.headers.append(headers)
        guard let response = routes[Key(url)] else { throw LookupError.network }
        return try await answer(response)
    }

    private func answer(_ response: Response) async throws -> Data {
        switch response {
        case .fixture(let name):
            let url = Bundle.module.url(forResource: name, withExtension: nil,
                                        subdirectory: "Fixtures")!
            return try Data(contentsOf: url)
        case .error(let error):
            throw error
        case .delayed(let delay, let next):
            try await Task.sleep(for: delay)
            return try await answer(next)
        }
    }
}

/// The request URLs the lookup tests register.
enum StubURL {
    static let olFields = "fields=key,title,author_name,first_publish_year,number_of_pages_median,isbn,cover_i"
    static func olSearch(_ q: String) -> String {
        "https://openlibrary.org/search.json?q=\(q)&limit=10&\(olFields)"
    }
    static let olEdition = "https://openlibrary.org/isbn/9780593135204.json"
    static let olWork = "https://openlibrary.org/works/OL21745884W.json"
    static let olAuthor = "https://openlibrary.org/authors/OL7234434A.json"
    static func gbSearch(_ q: String) -> String {
        "https://www.googleapis.com/books/v1/volumes?q=\(q)&maxResults=10"
    }
    static let gbISBN = gbSearch("isbn:9780593135204")

    static let metronBase = "https://metron.cloud/api"
    static func metronUPC(_ code: String) -> String { "\(metronBase)/issue/?upc=\(code)" }
    static func metronUPCPrefix(_ code: String) -> String { "\(metronBase)/issue/?upc_starts_with=\(code)" }
    static let metronUPCPrefixPage2 = "\(metronBase)/issue/?page=2&upc_starts_with=761941385846"
    static func metronIssue(_ id: Int) -> String { "\(metronBase)/issue/\(id)/" }
    static func metronSeriesSearch(_ name: String) -> String { "\(metronBase)/series/?name=\(name)" }
    static func metronSeries(_ id: Int) -> String { "\(metronBase)/series/\(id)/" }
    static func metronIssueList(_ id: Int) -> String { "\(metronBase)/series/\(id)/issue_list/" }

    static func gcdISBN(_ hyphenated: String) -> String {
        "https://www.comics.org/api/v2/issues/?isbn=\(hyphenated)&format=json"
    }
    static let gargoyleOfficial = gcdISBN("978-1-7995-0117-6")
    static let gargoyleLonger = gcdISBN("978-1-79950-117-6")
}
