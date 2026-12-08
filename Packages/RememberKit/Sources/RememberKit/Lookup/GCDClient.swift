import Foundation

/// A comic trade (or any issue) the Grand Comics Database has for an ISBN.
public struct GCDIssue: Equatable, Sendable {
    public var id: Int
    public var seriesName: String
    /// As GCD stores it: "2", or "[nn]" for an unnumbered book.
    public var number: String
    public var title: String
    /// "2026-09-15", or shorter when only the month or year is known.
    public var onSaleDate: String?
    public var publisher: String?
    public var notes: String
    public var coverURL: URL?

    public init(id: Int, seriesName: String, number: String, title: String, onSaleDate: String?,
                publisher: String?, notes: String, coverURL: URL?) {
        self.id = id
        self.seriesName = seriesName
        self.number = number
        self.title = title
        self.onSaleDate = onSaleDate
        self.publisher = publisher
        self.notes = notes
        self.coverURL = coverURL
    }

    /// The series name, then " Vol. N" for a real number, then ": <title>".
    /// Without the number, Vol. 1 and Vol. 2 of a trade series would get the
    /// same name.
    public var displayTitle: String {
        var name = seriesName
        let number = number.trimmingCharacters(in: .whitespaces)
        if !number.isEmpty, number != "[nn]" { name += " Vol. \(number)" }
        let title = title.trimmingCharacters(in: .whitespaces)
        if !title.isEmpty { name += ": \(title)" }
        return name
    }

    /// The first sentence of the notes, when it says what the book collects.
    public var collects: String? {
        let first = notes.components(separatedBy: .newlines).first?.trimmingCharacters(in: .whitespaces) ?? ""
        guard first.hasPrefix("Collects") else { return nil }
        // Up to the first ". " so a second sentence on the same line is left out.
        if let end = first.range(of: ". ") { return String(first[..<end.lowerBound]) + "." }
        return first
    }

    public var year: Int? {
        onSaleDate.flatMap { Int($0.prefix(4)) }
    }
}

/// The Grand Comics Database (comics.org), for finding comic trades by ISBN.
/// No login: GCD allows 30 requests an hour per address without one. GCD's
/// data is CC BY-SA 4.0, credited in the README and the About window.
public struct GCDClient: Sendable {
    private let http: any HTTPClient

    public init(http: any HTTPClient) {
        self.http = http
    }

    /// GCD matches an ISBN only as it stores it, with hyphens, so this tries
    /// the range table's form and then one with a longer publisher part. Nil
    /// when GCD has nothing, or the ISBN can't be hyphenated (no request then).
    public func lookup(isbn13: String) async throws -> GCDIssue? {
        for form in ISBNHyphenator.forms(isbn13) {
            let url = queryURL("https://www.comics.org/api/v2/issues/",
                               [URLQueryItem(name: "isbn", value: form), URLQueryItem(name: "format", value: "json")])
            let page = try decode(Page.self, from: try await http.get(url))
            if let found = page.results.first { return found.issue }
        }
        return nil
    }

    private struct Page: Decodable {
        let results: [Issue]
    }

    private struct Issue: Decodable {
        struct Named: Decodable { let name: String }
        let id: Int
        let series: Named
        let number: String?
        let title: String?
        let on_sale_date: String?
        let indicia_publisher: Named?
        let notes: String?
        let cover_url: String?

        var issue: GCDIssue {
            GCDIssue(id: id, seriesName: series.name, number: number ?? "", title: title ?? "",
                     onSaleDate: on_sale_date.flatMap { $0.isEmpty ? nil : $0 },
                     publisher: indicia_publisher?.name, notes: notes ?? "",
                     coverURL: cover_url.flatMap { $0.isEmpty ? nil : URL(string: $0) })
        }
    }
}
