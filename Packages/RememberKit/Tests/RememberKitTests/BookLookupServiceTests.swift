import Foundation
import Testing
@testable import RememberKit

@Suite struct BookLookupServiceTests {
    private let query = "project hail mary"

    private func service(_ stub: StubHTTPClient,
                         providerDeadline: Duration = .seconds(8),
                         coverDeadline: Duration = .seconds(5)) -> BookLookupService {
        BookLookupService(openLibrary: OpenLibraryClient(http: stub),
                          googleBooks: GoogleBooksClient(http: stub),
                          http: stub,
                          providerDeadline: providerDeadline,
                          coverDeadline: coverDeadline)
    }

    private func sources(_ result: LookupResult) -> Set<BookSource> {
        guard case .found(let books) = result else { return [] }
        return Set(books.map(\.source))
    }

    // MARK: Fallback

    @Test func openLibraryHitSkipsGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .fixture("ol-search-project-hail-mary.json"),
            StubURL.gbSearch(query): .fixture("gb-search-project-hail-mary.json"),
        ])
        let result = await service(stub).lookup(query)
        #expect(sources(result) == [.openLibrary])
        #expect(await stub.calls.allSatisfy { $0.host != "www.googleapis.com" })
    }

    @Test func openLibraryErrorFallsBackToGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .error(.network),
            StubURL.gbSearch(query): .fixture("gb-search-project-hail-mary.json"),
        ])
        #expect(sources(await service(stub).lookup(query)) == [.googleBooks])
    }

    @Test func openLibraryEmptyFallsBackToGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .fixture("ol-search-empty.json"),
            StubURL.gbSearch(query): .fixture("gb-search-project-hail-mary.json"),
        ])
        #expect(sources(await service(stub).lookup(query)) == [.googleBooks])
    }

    @Test func bothEmptyIsNothing() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .fixture("ol-search-empty.json"),
            StubURL.gbSearch(query): .fixture("gb-empty.json"),
        ])
        #expect(await service(stub).lookup(query) == .nothing)
    }

    @Test func slowOpenLibraryFallsBackToGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .delayed(.seconds(1), then: .fixture("ol-search-project-hail-mary.json")),
            StubURL.gbSearch(query): .fixture("gb-search-project-hail-mary.json"),
        ])
        let clock = ContinuousClock()
        let start = clock.now
        let result = await service(stub, providerDeadline: .milliseconds(100)).lookup(query)
        #expect(sources(result) == [.googleBooks])
        #expect(clock.now - start < .milliseconds(900))
    }

    @Test func blankQueryIsNothingWithoutRequests() async {
        let stub = StubHTTPClient()
        #expect(await service(stub).lookup("   ") == .nothing)
        #expect(await stub.calls.isEmpty)
    }

    // MARK: ISBN path

    @Test func isbnQueryUsesTheIsbnLookup() async throws {
        let stub = StubHTTPClient([
            StubURL.olEdition: .fixture("ol-edition-9780593135204.json"),
            StubURL.olAuthor: .fixture("ol-author-andy-weir.json"),
        ])
        let result = await service(stub).lookup("978-0-593-13520-4")
        guard case .found(let books) = result else {
            Issue.record("expected results, got \(result)")
            return
        }
        #expect(books.count == 1)
        #expect(await stub.calls.contains { $0.path == "/isbn/9780593135204.json" })
    }

    // MARK: Covers

    @Test func coverFailureIsNil() async {
        let url = URL(string: "https://covers.openlibrary.org/b/id/1-M.jpg")!
        let stub = StubHTTPClient([url.absoluteString: .error(.network)])
        #expect(await service(stub).downloadCover(url) == nil)
    }

    @Test func coverReturnsTheBytes() async {
        let url = URL(string: "https://covers.openlibrary.org/b/id/1-M.jpg")!
        let stub = StubHTTPClient([url.absoluteString: .fixture("ol-author-andy-weir.json")])
        #expect(await service(stub).downloadCover(url)?.isEmpty == false)
    }

    @Test func slowCoverIsNil() async {
        let url = URL(string: "https://covers.openlibrary.org/b/id/1-M.jpg")!
        let stub = StubHTTPClient([url.absoluteString: .delayed(.seconds(1), then: .fixture("ol-author-andy-weir.json"))])
        #expect(await service(stub, coverDeadline: .milliseconds(100)).downloadCover(url) == nil)
    }

    @Test func cancelledLookupDoesNotTryGoogle() async {
        let stub = StubHTTPClient([
            StubURL.olSearch(query): .delayed(.seconds(1), then: .fixture("ol-search-empty.json")),
            StubURL.gbSearch(query): .fixture("gb-search-project-hail-mary.json"),
        ])
        let lookup = service(stub)
        let task = Task { await lookup.lookup(query) }
        try? await Task.sleep(for: .milliseconds(50))
        task.cancel()
        #expect(await task.value == .nothing)
        #expect(await stub.calls.allSatisfy { $0.host != "www.googleapis.com" })
    }
}
