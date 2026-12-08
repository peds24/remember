import Foundation

/// Open Library: title search and ISBN lookup.
public struct OpenLibraryClient: Sendable {
    private let http: any HTTPClient

    public init(http: any HTTPClient) {
        self.http = http
    }

    // MARK: Title search

    public func search(title: String) async throws -> [BookCandidate] {
        let url = queryURL("https://openlibrary.org/search.json", [
            URLQueryItem(name: "q", value: title),
            URLQueryItem(name: "limit", value: "10"),
            URLQueryItem(name: "fields",
                         value: "key,title,author_name,first_publish_year,number_of_pages_median,isbn,cover_i"),
        ])
        let response = try decode(SearchResponse.self, from: try await http.get(url))
        return response.docs.prefix(10).compactMap { doc in
            guard let title = doc.title else { return nil }
            return BookCandidate(
                title: title,
                author: (doc.author_name ?? []).joined(separator: ", "),
                isbn: doc.isbn?.first { $0.count == 13 && ISBN.normalize($0) == $0 },
                pageCount: positive(doc.number_of_pages_median),
                coverURL: Self.coverURL(doc.cover_i),
                year: doc.first_publish_year,
                source: .openLibrary,
                sourceID: doc.key
            )
        }
    }

    // MARK: ISBN lookup

    /// Zero or one result. A 404 means Open Library doesn't know the ISBN.
    public func lookup(isbn13: String) async throws -> [BookCandidate] {
        let data: Data
        do {
            data = try await http.get(Self.url("/isbn/\(isbn13)"))
        } catch LookupError.badStatus(404) {
            return []
        }
        let edition = try decode(Edition.self, from: data)
        guard let title = edition.title else { return [] }

        var authorKeys = (edition.authors ?? []).map(\.key)
        var coverID = edition.covers?.first { $0 > 0 }
        // The work fills in what the edition is missing. Some editions only
        // have a placeholder cover (-1) while the work has real ones.
        if authorKeys.isEmpty || coverID == nil, let workKey = edition.works?.first?.key,
           let work = await work(workKey) {
            if authorKeys.isEmpty { authorKeys = (work.authors ?? []).map(\.author.key) }
            if coverID == nil { coverID = work.covers?.first { $0 > 0 } }
        }
        let names = await authorNames(Array(authorKeys.prefix(3)))

        return [BookCandidate(
            title: title,
            author: names.joined(separator: ", "),
            isbn: isbn13,
            pageCount: positive(edition.number_of_pages),
            coverURL: Self.coverURL(coverID),
            year: Self.year(in: edition.publish_date),
            source: .openLibrary,
            sourceID: edition.works?.first?.key
        )]
    }

    /// The work record, or nil if it can't be fetched.
    private func work(_ workKey: String) async -> Work? {
        guard let data = try? await http.get(Self.url(workKey)) else { return nil }
        return try? decode(Work.self, from: data)
    }

    /// Fetches the author records in parallel, keeping their order. A failed
    /// fetch leaves that name out.
    private func authorNames(_ keys: [String]) async -> [String] {
        await withTaskGroup(of: (Int, String?).self) { group in
            for (index, key) in keys.enumerated() {
                group.addTask {
                    guard let data = try? await http.get(Self.url(key)),
                          let author = try? decode(Author.self, from: data) else { return (index, nil) }
                    return (index, author.name)
                }
            }
            var names = [String?](repeating: nil, count: keys.count)
            for await (index, name) in group { names[index] = name }
            return names.compactMap { $0 }
        }
    }

    // MARK: Helpers

    private static func url(_ key: String) -> URL {
        URL(string: "https://openlibrary.org\(key).json")!
    }

    private static func coverURL(_ id: Int?) -> URL? {
        guard let id, id > 0 else { return nil }
        return URL(string: "https://covers.openlibrary.org/b/id/\(id)-M.jpg")
    }

    /// The first run of four digits, like 2021 in "May 04, 2021".
    private static func year(in text: String?) -> Int? {
        guard let text, let match = text.firstMatch(of: /\d{4}/) else { return nil }
        return Int(match.output)
    }

    // MARK: Response shapes

    private struct SearchResponse: Decodable {
        let docs: [Doc]
    }

    private struct Doc: Decodable {
        let key: String?
        let title: String?
        let author_name: [String]?
        let first_publish_year: Int?
        let number_of_pages_median: Int?
        let isbn: [String]?
        let cover_i: Int?
    }

    private struct KeyRef: Decodable {
        let key: String
    }

    private struct Edition: Decodable {
        let title: String?
        let authors: [KeyRef]?
        let works: [KeyRef]?
        let number_of_pages: Int?
        let publish_date: String?
        let covers: [Int]?
    }

    private struct Work: Decodable {
        struct Entry: Decodable { let author: KeyRef }
        let authors: [Entry]?
        let covers: [Int]?
    }

    private struct Author: Decodable {
        let name: String?
    }
}
