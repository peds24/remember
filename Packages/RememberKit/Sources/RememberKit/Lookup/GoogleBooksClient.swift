import Foundation

/// Google Books, the fallback when Open Library has nothing. Sends my API
/// key when one is saved, and otherwise runs on Google's shared quota.
public struct GoogleBooksClient: Sendable {
    private let http: any HTTPClient
    private let credentials: (any CredentialStore)?

    public init(http: any HTTPClient, credentials: (any CredentialStore)? = nil) {
        self.http = http
        self.credentials = credentials
    }

    public func search(title: String) async throws -> [BookCandidate] {
        try await volumes(query: title)
    }

    public func lookup(isbn13: String) async throws -> [BookCandidate] {
        try await volumes(query: "isbn:\(isbn13)")
    }

    private func volumes(query: String) async throws -> [BookCandidate] {
        var items = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "maxResults", value: "10"),
        ]
        if let key = credentials?.get(.googleBooksKey)?.trimmingCharacters(in: .whitespaces),
           !key.isEmpty {
            items.append(URLQueryItem(name: "key", value: key))
        }
        let url = queryURL("https://www.googleapis.com/books/v1/volumes", items)
        let response = try decode(Response.self, from: try await http.get(url))
        return (response.items ?? []).prefix(10).compactMap(Self.candidate)
    }

    private static func candidate(_ item: Item) -> BookCandidate? {
        let info = item.volumeInfo
        guard let title = info.title else { return nil }
        return BookCandidate(
            title: title,
            author: (info.authors ?? []).joined(separator: ", "),
            isbn: isbn(info.industryIdentifiers ?? []),
            pageCount: positive(info.pageCount),
            coverURL: coverURL(info.imageLinks?.thumbnail),
            year: year(info.publishedDate),
            source: .googleBooks,
            sourceID: item.id
        )
    }

    /// The ISBN-13 identifier, else the ISBN-10 converted, else none.
    private static func isbn(_ identifiers: [Identifier]) -> String? {
        for type in ["ISBN_13", "ISBN_10"] {
            if let id = identifiers.first(where: { $0.type == type }),
               let isbn = ISBN.normalize(id.identifier) {
                return isbn
            }
        }
        return nil
    }

    /// The first 4 characters, if they're all digits.
    private static func year(_ date: String?) -> Int? {
        guard let prefix = date?.prefix(4), prefix.count == 4,
              prefix.allSatisfy(\.isASCII), prefix.allSatisfy(\.isNumber) else { return nil }
        return Int(prefix)
    }

    /// Google hands out http thumbnail links, so they're switched to https.
    private static func coverURL(_ link: String?) -> URL? {
        guard var link else { return nil }
        if link.hasPrefix("http://") { link = "https://" + link.dropFirst("http://".count) }
        return URL(string: link)
    }

    // MARK: Response shapes

    private struct Response: Decodable {
        let items: [Item]?
    }

    private struct Item: Decodable {
        let id: String
        let volumeInfo: VolumeInfo
    }

    private struct VolumeInfo: Decodable {
        let title: String?
        let authors: [String]?
        let industryIdentifiers: [Identifier]?
        let pageCount: Int?
        let publishedDate: String?
        let imageLinks: ImageLinks?
    }

    private struct Identifier: Decodable {
        let type: String
        let identifier: String
    }

    private struct ImageLinks: Decodable {
        let thumbnail: String?
    }
}
