import Foundation
import Testing
@testable import RememberKit

@Suite struct GCDClientTests {
    static let isbn = "9781799501176"

    @Test func findsATradeByISBN() async throws {
        let stub = StubHTTPClient([
            StubURL.gargoyleOfficial: .fixture("gcd-isbn-empty.json"),
            StubURL.gargoyleLonger: .fixture("gcd-isbn-gargoyle.json"),
        ])
        let issue = try #require(try await GCDClient(http: stub).lookup(isbn13: Self.isbn))
        #expect(issue.id == 2867693)
        #expect(issue.displayTitle == "Batman: Gargoyle of Gotham: The Deluxe Edition")
        #expect(issue.collects == "Collects Batman: Gargoyle of Gotham (DC, 2023 series) #1-4.")
        #expect(issue.year == 2026)
        #expect(issue.publisher == "DC Comics")
        #expect(issue.coverURL == nil)
        #expect(await stub.calls.count == 2)
    }

    @Test func aHitOnTheTableFormStopsThere() async throws {
        let stub = StubHTTPClient([StubURL.gargoyleOfficial: .fixture("gcd-isbn-gargoyle.json")])
        #expect(try await GCDClient(http: stub).lookup(isbn13: Self.isbn) != nil)
        #expect(await stub.calls.count == 1)
    }

    @Test func aMissIsNil() async throws {
        let stub = StubHTTPClient([
            StubURL.gargoyleOfficial: .fixture("gcd-isbn-empty.json"),
            StubURL.gargoyleLonger: .fixture("gcd-isbn-empty.json"),
        ])
        #expect(try await GCDClient(http: stub).lookup(isbn13: Self.isbn) == nil)
    }

    @Test func anUnplaceableISBNSendsNothing() async throws {
        let stub = StubHTTPClient([:])
        #expect(try await GCDClient(http: stub).lookup(isbn13: "9786800000000") == nil)
        #expect(await stub.calls.isEmpty)
    }

    @Test func aRateLimitThrowsWithoutASecondTry() async {
        let stub = StubHTTPClient([StubURL.gargoyleOfficial: .error(.badStatus(429))])
        await #expect(throws: LookupError.self) { try await GCDClient(http: stub).lookup(isbn13: Self.isbn) }
        #expect(await stub.calls.count == 1)
    }

    // MARK: The title rule

    private func issue(number: String, title: String = "", notes: String = "") -> GCDIssue {
        GCDIssue(id: 1, seriesName: "Absolute Batman", number: number, title: title, onSaleDate: "2025-06",
                 publisher: "DC Comics", notes: notes, coverURL: nil)
    }

    @Test func volumesGetTheirNumber() {
        #expect(issue(number: "1").displayTitle == "Absolute Batman Vol. 1")
        #expect(issue(number: "2").displayTitle == "Absolute Batman Vol. 2")
    }

    @Test func aTitleIsAdded() {
        #expect(issue(number: "3", title: "Abomination").displayTitle == "Absolute Batman Vol. 3: Abomination")
    }

    @Test func noNumberNoVolume() {
        #expect(issue(number: "[nn]").displayTitle == "Absolute Batman")
        #expect(issue(number: "").displayTitle == "Absolute Batman")
    }

    @Test func collectsNeedsTheWord() {
        #expect(issue(number: "1", notes: "Reprints #1-4.").collects == nil)
        #expect(issue(number: "1", notes: "Collects #1-6.\r\n\r\nVariant cover gallery.").collects == "Collects #1-6.")
    }

    @Test func collectsKeepsAbbreviations() {
        let notes = "Collects Ms. Marvel (2014 series) #1-5.\r\n\r\nOn sale through booksellers."
        #expect(issue(number: "1", notes: notes).collects == "Collects Ms. Marvel (2014 series) #1-5.")
    }

    @Test func aMonthOnlyDateStillHasAYear() {
        #expect(issue(number: "1").year == 2025)
    }
}
