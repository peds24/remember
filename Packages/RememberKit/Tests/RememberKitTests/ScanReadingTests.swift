import CoreGraphics
import Testing
@testable import RememberKit

@Suite struct ScanReadingTests {
    static let box = CGRect(x: 0.3, y: 0.4, width: 0.3, height: 0.2)
    static let upc = "0761941385846"

    private func frame(_ payload: String, _ texts: [(String, CGRect)] = []) -> ScanFrame {
        ScanFrame(barcodes: [.init(payload: payload, box: Self.box)],
                  texts: texts.map { .init(string: $0.0, box: $0.1) })
    }

    @Test func readsAnISBN() {
        #expect(ScanReading.read(frame("9780593135204")) == .isbn("9780593135204"))
    }

    @Test func readsAUPCWithItsAddOn() {
        let reading = ScanReading.read(frame(Self.upc, [("00111", CGRect(x: 0.62, y: 0.55, width: 0.08, height: 0.04))]))
        #expect(reading == .comic(upc: "761941385846", addOn: "00111"))
    }

    @Test func readsAUPCWithNoAddOn() {
        #expect(ScanReading.read(frame(Self.upc)) == .comic(upc: "761941385846", addOn: nil))
    }

    @Test func ignoresTheUPCsOwnDigits() {
        let reading = ScanReading.read(frame(Self.upc, [
            ("7 61941 38584 6", CGRect(x: 0.28, y: 0.38, width: 0.3, height: 0.03)),
            ("38584", CGRect(x: 0.48, y: 0.41, width: 0.08, height: 0.03)),
        ]))
        #expect(reading == .comic(upc: "761941385846", addOn: nil))
    }

    @Test func ignoresFiveDigitsFarAway() {
        let reading = ScanReading.read(frame(Self.upc, [("12345", CGRect(x: 0.9, y: 0.05, width: 0.08, height: 0.04))]))
        #expect(reading == .comic(upc: "761941385846", addOn: nil))
    }

    @Test func picksTheAddOnNearestTheBarcode() {
        let reading = ScanReading.read(frame(Self.upc, [
            ("99999", CGRect(x: 0.8, y: 0.55, width: 0.08, height: 0.04)),
            ("00111", CGRect(x: 0.62, y: 0.55, width: 0.08, height: 0.04)),
        ]))
        #expect(reading == .comic(upc: "761941385846", addOn: "00111"))
    }

    @Test func rejectsABadCheckDigit() {
        #expect(ScanReading.read(frame("0761941385847")) == .nothing)
    }

    @Test func readsA977AsOther() {
        #expect(ScanReading.read(frame("9771234567003")) == .other("9771234567003"))
    }

    @Test func readsNothingFromAnEmptyFrame() {
        #expect(ScanReading.read(ScanFrame(barcodes: [], texts: [])) == .nothing)
    }
}
