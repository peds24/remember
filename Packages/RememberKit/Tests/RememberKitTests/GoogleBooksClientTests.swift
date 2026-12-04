import Foundation
import Testing
@testable import RememberKit

@Suite struct GoogleBooksClientTests {
    private func client(_ routes: [String: StubHTTPClient.Response]) -> GoogleBooksClient {
        GoogleBooksClient(http: StubHTTPClient(routes))
    }

    @Test func searchMapsTheFirstResult() async throws {
        let gb = client([StubURL.gbSearch("project hail mary"): .fixture("gb-search-project-hail-mary.json")])
        let first = try #require(try await gb.search(title: "project hail mary").first)
        #expect(first.title == "Project Hail Mary")
        #expect(first.author == "Andy Weir")
        #expect(first.isbn == "9780593135204")
        #expect((first.pageCount ?? 0) > 0)
        #expect(first.year == 2021)
        #expect(first.coverURL?.scheme == "https")
        #expect(first.source == .googleBooks)
        #expect(first.sourceID == "xhbbEAAAQBAJ")
    }

    @Test func isbnLookup() async throws {
        let gb = client([StubURL.gbISBN: .fixture("gb-isbn-9780593135204.json")])
        #expect(try await gb.lookup(isbn13: "9780593135204").count == 1)
    }

    @Test func isbn10OnlyIsConverted() async throws {
        let gb = client([StubURL.gbISBN: .fixture("gb-isbn10-only.json")])
        let book = try #require(try await gb.lookup(isbn13: "9780593135204").first)
        #expect(book.isbn == "9780593135204")
    }

    @Test func noItemsIsEmpty() async throws {
        let gb = client([StubURL.gbSearch("zzqqxxnotabook"): .fixture("gb-empty.json")])
        #expect(try await gb.search(title: "zzqqxxnotabook") == [])
    }

    @Test func yearNeedsFourDigits() async throws {
        let gb = client([StubURL.gbSearch("project hail mary"): .fixture("gb-search-project-hail-mary.json")])
        let results = try await gb.search(title: "project hail mary")
        #expect(results.count == 2)
        #expect(results[1].year == 2021)
        #expect(results[1].coverURL == nil)
    }

    @Test func zeroPageCountBecomesNil() async throws {
        let gb = client([StubURL.gbISBN: .fixture("gb-zero-pages.json")])
        let book = try #require(try await gb.lookup(isbn13: "9780593135204").first)
        #expect(book.pageCount == nil)
    }

    @Test func plusInATitleIsEscaped() async {
        let stub = StubHTTPClient()
        _ = try? await GoogleBooksClient(http: stub).search(title: "C++ Primer")
        #expect(await stub.calls.last?.absoluteString.contains("C%2B%2B") == true)
    }

    @Test func keyIsSentWhenSet() async {
        let stub = StubHTTPClient()
        let store = InMemoryCredentialStore([.googleBooksKey: "test-key"])
        _ = try? await GoogleBooksClient(http: stub, credentials: store).search(title: "dune")
        #expect(await stub.calls.last?.query?.contains("key=test-key") == true)
    }

    @Test func noKeyWhenBlankOrMissing() async {
        let stub = StubHTTPClient()
        _ = try? await GoogleBooksClient(http: stub).search(title: "dune")
        _ = try? await GoogleBooksClient(http: stub, credentials: InMemoryCredentialStore([.googleBooksKey: "  "]))
            .search(title: "dune")
        #expect(await stub.calls.allSatisfy { $0.query?.contains("key=") != true })
    }
}
