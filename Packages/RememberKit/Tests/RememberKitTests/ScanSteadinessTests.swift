import Testing
@testable import RememberKit

@Suite struct ScanSteadinessTests {
    static let isbn = "9780593135204"
    static let u = "761941385846"
    static let v = "761941387413"

    /// Feeds readings 0.1 s apart from `start`, returning each result.
    private func feed(_ s: inout ScanSteadiness, _ readings: [ScanReading], from start: Double = 0) -> [ScanOutcome?] {
        readings.enumerated().map { s.feed($1, at: start + Double($0) * 0.1) }
    }

    @Test func anISBNCountsAfterThreeFrames() {
        var s = ScanSteadiness()
        let results = feed(&s, Array(repeating: .isbn(Self.isbn), count: 3))
        #expect(results == [nil, nil, .isbn(Self.isbn)])
    }

    @Test func aFlickeringISBNDoesNotCount() {
        var s = ScanSteadiness()
        let results = feed(&s, [.isbn(Self.isbn), .nothing, .isbn(Self.isbn), .isbn(Self.isbn)])
        #expect(results == [nil, nil, nil, nil])
    }

    @Test func aComicWithASteadyAddOnCounts() {
        var s = ScanSteadiness()
        let bars = Array(repeating: ScanReading.comic(upc: Self.u, addOn: nil), count: 3)
        let addOn = Array(repeating: ScanReading.comic(upc: Self.u, addOn: "00111"), count: 2)
        let results = feed(&s, bars + addOn)
        #expect(results == [nil, nil, nil, nil, .comic(upc: Self.u, addOn: "00111")])
    }

    @Test func twoDifferentAddOnsWaitForOneToRepeat() {
        var s = ScanSteadiness()
        let results = feed(&s, Array(repeating: .comic(upc: Self.u, addOn: nil), count: 3) + [
            .comic(upc: Self.u, addOn: "00111"),
            .comic(upc: Self.u, addOn: "00117"),
            .comic(upc: Self.u, addOn: "00111"),
        ])
        #expect(results.suffix(3) == [nil, nil, .comic(upc: Self.u, addOn: "00111")])
    }

    @Test func theAddOnWaitRunsOut() {
        var s = ScanSteadiness()
        _ = feed(&s, Array(repeating: .comic(upc: Self.u, addOn: nil), count: 3))
        // The UPC settled at t = 0.2.
        #expect(s.feed(.comic(upc: Self.u, addOn: nil), at: 3.1) == nil)
        #expect(s.feed(.comic(upc: Self.u, addOn: nil), at: 3.2) == .comic(upc: Self.u, addOn: nil))
    }

    @Test func aDifferentUPCStartsOver() {
        var s = ScanSteadiness()
        _ = feed(&s, Array(repeating: .comic(upc: Self.u, addOn: nil), count: 3))
        let results = feed(&s, Array(repeating: .comic(upc: Self.v, addOn: "00111"), count: 2), from: 0.3)
        #expect(results == [nil, nil])
    }

    @Test func otherIsAHintAfterThreeFrames() {
        var s = ScanSteadiness()
        let results = feed(&s, Array(repeating: .other("9771234567003"), count: 3))
        #expect(results == [nil, nil, .other("9771234567003")])
    }
}
