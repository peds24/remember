import CoreGraphics
import Foundation

/// What the camera saw in one frame: barcodes and printed text, with boxes in
/// Vision's normalized coordinates (0 to 1, origin bottom-left). The app fills
/// it from Vision; the kit never imports Vision.
public struct ScanFrame: Sendable, Equatable {
    public struct Barcode: Sendable, Equatable {
        public var payload: String
        public var box: CGRect
        public init(payload: String, box: CGRect) {
            self.payload = payload
            self.box = box
        }
    }

    public struct Text: Sendable, Equatable {
        public var string: String
        public var box: CGRect
        public init(string: String, box: CGRect) {
            self.string = string
            self.box = box
        }
    }

    public var barcodes: [Barcode]
    public var texts: [Text]

    public init(barcodes: [Barcode], texts: [Text]) {
        self.barcodes = barcodes
        self.texts = texts
    }
}

/// What a frame holds: a book's ISBN, a comic's UPC with its add-on if it
/// could be read, some other product barcode, or nothing usable.
public enum ScanReading: Sendable, Equatable {
    /// ISBN-13.
    case isbn(String)
    /// `upc` is the 12-digit UPC-A. `addOn` is the 5 digits printed by the
    /// add-on, read as text, when they were found.
    case comic(upc: String, addOn: String?)
    case other(String)
    case nothing

    public static func read(_ frame: ScanFrame) -> ScanReading {
        guard let barcode = frame.barcodes.first else { return .nothing }
        let payload = barcode.payload
        if payload.hasPrefix("978") || payload.hasPrefix("979") {
            return ISBN.normalize(payload).map(ScanReading.isbn) ?? .nothing
        }
        if let upc = UPC.normalize(payload), upc.count == 12 {
            return .comic(upc: upc, addOn: addOn(near: barcode, upc: upc, in: frame.texts))
        }
        return passesEAN13Check(payload) ? .other(payload) : .nothing
    }

    /// The add-on's printed digits: exactly 5 digits, starting past the main
    /// barcode's right edge, level with the bars or just above them, and not
    /// part of the UPC's own printed number. The nearest one wins.
    private static func addOn(near barcode: ScanFrame.Barcode, upc: String,
                              in texts: [ScanFrame.Text]) -> String? {
        let box = barcode.box
        let edge = box.maxX - 0.01
        let rows = box.minY...(box.maxY + box.height * 0.5)
        return texts
            .map { (digits: $0.string.filter { $0 != " " }, box: $0.box) }
            .filter { text in
                text.digits.count == 5
                    && text.digits.allSatisfy { $0.isASCII && $0.isNumber }
                    && !upc.contains(text.digits)
                    && text.box.minX >= edge
                    && text.box.minY <= rows.upperBound && text.box.maxY >= rows.lowerBound
            }
            .min { $0.box.minX < $1.box.minX }?
            .digits
    }

    private static func passesEAN13Check(_ code: String) -> Bool {
        let digits = code.compactMap { $0.isASCII ? $0.wholeNumberValue : nil }
        guard digits.count == 13, code.count == 13 else { return false }
        let sum = digits.enumerated().reduce(0) { $0 + $1.element * ($1.offset.isMultiple(of: 2) ? 1 : 3) }
        return sum.isMultiple(of: 10)
    }
}
