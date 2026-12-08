import Testing
@testable import RememberKit

@Suite struct SeriesSearchTests {
    static let names = ["Absolute Batman", "Batman", "Absolute Superman", "Batman/Superman",
                        "Absolute Wonder Woman", "Saga", "Spider-Man"]
    static let series = names.enumerated().map {
        SeriesCandidate(metronID: $0.offset + 1, name: $0.element, startYear: nil, publisher: nil, issueCount: nil)
    }

    private func ranked(_ text: String) -> [String] {
        SeriesSearch.rank(Self.series, for: text).map(\.name)
    }

    // MARK: Queries

    @Test func aTwoWordTypoDropsAWordEachWay() {
        #expect(SeriesSearch.queries(for: "absolute batmn") == ["absolute batmn", "absolute", "batmn"])
    }

    @Test func aOneWordTypoUsesItsPrefix() {
        #expect(SeriesSearch.queries(for: "batmn") == ["batmn", "batm"])
    }

    @Test func aLeadingTheIsIgnoredWhenDroppingWords() {
        #expect(SeriesSearch.queries(for: "the absolute batman") == ["the absolute batman", "absolute", "batman"])
    }

    @Test func aShortWordGetsNoPrefixQuery() {
        #expect(SeriesSearch.queries(for: "saga") == ["saga"])
    }

    @Test func neverMoreThanThree() {
        #expect(SeriesSearch.queries(for: "superman red son elseworlds").count <= SeriesSearch.maxRequests)
    }

    // MARK: Ranking

    @Test func aTypoStillFindsTheSeries() {
        #expect(ranked("absolute batmn").first == "Absolute Batman")
    }

    @Test func aShortenedWordFindsTheSeries() {
        #expect(ranked("abs batman").first == "Absolute Batman")
    }

    @Test func anExactNameComesFirst() {
        #expect(ranked("batman").first == "Batman")
    }

    @Test func nothingCloseIsDropped() {
        #expect(ranked("zzz").isEmpty)
    }

    @Test func eachSeriesOnce() {
        let doubled = Self.series + Self.series
        #expect(SeriesSearch.rank(doubled, for: "saga").map(\.name) == ["Saga"])
    }

    @Test func atMostTen() {
        let many = (1...15).map {
            SeriesCandidate(metronID: 100 + $0, name: "Batman \($0)", startYear: nil, publisher: nil, issueCount: nil)
        }
        #expect(SeriesSearch.rank(many, for: "batman").count == 10)
    }

    @Test func aNameTypedWithoutItsHyphenStillMatches() {
        #expect(ranked("spiderman").first == "Spider-Man")
    }
}
