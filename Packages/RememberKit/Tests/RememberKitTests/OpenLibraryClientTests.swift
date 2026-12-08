import Foundation
import Testing
@testable import RememberKit

@Suite struct OpenLibraryClientTests {
    private func client(_ routes: [String: StubHTTPClient.Response]) -> OpenLibraryClient {
        OpenLibraryClient(http: StubHTTPClient(routes))
    }

    @Test func searchMapsTheFirstResult() async throws {
        let ol = client([StubURL.olSearch("project%20hail%20mary"): .fixture("ol-search-project-hail-mary.json")])
        let first = try #require(try await ol.search(title: "project hail mary").first)
        #expect(first.title == "Project Hail Mary")
        #expect(first.author == "Andy Weir")
        #expect(first.isbn?.count == 13)
        #expect((first.pageCount ?? 0) > 0)
        #expect(first.year == 2021)
        #expect(first.coverURL?.absoluteString.hasPrefix("https://covers.openlibrary.org/b/id/") == true)
        #expect(first.source == .openLibrary)
        #expect(first.sourceID?.hasPrefix("/works/") == true)
    }

    @Test func searchReturnsAtMostTen() async throws {
        let ol = client([StubURL.olSearch("project hail mary"): .fixture("ol-search-project-hail-mary.json")])
        let results = try await ol.search(title: "project hail mary")
        #expect(!results.isEmpty && results.count <= 10)
    }

    @Test func severalAuthorsAreJoined() async throws {
        let ol = client([StubURL.olSearch("good omens"): .fixture("ol-search-good-omens.json")])
        let first = try #require(try await ol.search(title: "good omens").first)
        #expect(first.author.contains(", "))
    }

    @Test func emptySearch() async throws {
        let ol = client([StubURL.olSearch("zzqqxxnotabook"): .fixture("ol-search-empty.json")])
        #expect(try await ol.search(title: "zzqqxxnotabook") == [])
    }

    @Test func isbnLookupUsesTheEditionAndAuthor() async throws {
        let ol = client([
            StubURL.olEdition: .fixture("ol-edition-9780593135204.json"),
            StubURL.olAuthor: .fixture("ol-author-andy-weir.json"),
        ])
        let results = try await ol.lookup(isbn13: "9780593135204")
        #expect(results.count == 1)
        let book = try #require(results.first)
        #expect(book.title == "Project Hail Mary")
        #expect(book.author == "Andy Weir")
        #expect(book.isbn == "9780593135204")
        #expect(book.sourceID?.hasPrefix("/works/") == true)
        #expect(book.pageCount == 496)
        #expect(book.year == 2021)
        #expect(book.coverURL?.absoluteString.hasPrefix("https://covers.openlibrary.org/b/id/") == true)
    }

    /// Some editions only have a placeholder cover (-1). The work's covers are
    /// other editions', so they aren't used: I want my edition's cover.
    @Test func isbnLookupDoesNotUseAnotherEditionsCover() async throws {
        let ol = client([
            StubURL.olEdition: .fixture("ol-edition-no-cover.json"),
            StubURL.olWork: .fixture("ol-work-project-hail-mary.json"),
            StubURL.olAuthor: .fixture("ol-author-andy-weir.json"),
        ])
        let book = try #require(try await ol.lookup(isbn13: "9780593135204").first)
        #expect(book.coverURL == nil)
        #expect(book.author == "Andy Weir")
    }

    @Test func isbnLookupFallsBackToTheWorkForAuthors() async throws {
        let ol = client([
            StubURL.olEdition: .fixture("ol-edition-no-authors.json"),
            StubURL.olWork: .fixture("ol-work-project-hail-mary.json"),
            StubURL.olAuthor: .fixture("ol-author-andy-weir.json"),
        ])
        let book = try #require(try await ol.lookup(isbn13: "9780593135204").first)
        #expect(book.author == "Andy Weir")
    }

    @Test func aFailedAuthorFetchLeavesTheAuthorBlank() async throws {
        let ol = client([
            StubURL.olEdition: .fixture("ol-edition-9780593135204.json"),
            StubURL.olAuthor: .error(.network),
        ])
        let results = try await ol.lookup(isbn13: "9780593135204")
        #expect(results.count == 1)
        #expect(results.first?.author == "")
        #expect(results.first?.sourceID != nil)
    }

    @Test func unknownIsbnIsEmpty() async throws {
        let ol = client([StubURL.olEdition: .error(.badStatus(404))])
        #expect(try await ol.lookup(isbn13: "9780593135204") == [])
    }

    @Test func otherErrorsAreThrown() async {
        let ol = client([StubURL.olEdition: .error(.badStatus(500))])
        await #expect(throws: LookupError.badStatus(500)) {
            try await ol.lookup(isbn13: "9780593135204")
        }
    }

    @Test func plusInATitleIsEscaped() async {
        let stub = StubHTTPClient()
        _ = try? await OpenLibraryClient(http: stub).search(title: "C++ Primer")
        #expect(await stub.calls.last?.absoluteString.contains("C%2B%2B") == true)
    }
}
