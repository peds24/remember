import Foundation

/// Barcodes on single comic issues: a 12-digit UPC-A, usually followed by a
/// 5-digit add-on that tells the issues apart.
public enum UPC {
    /// The digits to send to Metron, or nil if this isn't a valid UPC.
    ///
    /// Spaces and hyphens are stripped. A 13- or 18-digit code starting with
    /// 0 is the EAN-13 form of a UPC-A, so the 0 is dropped. The first 12
    /// digits must pass the UPC-A check digit; the add-on has none.
    public static func normalize(_ text: String) -> String? {
        var digits = text.filter { $0 != " " && $0 != "-" }
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        if (digits.count == 13 || digits.count == 18), digits.first == "0" {
            digits.removeFirst()
        }
        guard digits.count == 12 || digits.count == 17,
              checkDigitIsValid(digits.prefix(12)) else { return nil }
        return digits
    }

    /// 3 × (digits in places 1, 3, …, 11) + (digits in places 2, 4, …, 12)
    /// must be a multiple of 10.
    private static func checkDigitIsValid(_ code: Substring) -> Bool {
        let values = code.compactMap { $0.wholeNumberValue }
        let sum = values.enumerated().reduce(0) { total, pair in
            total + pair.element * (pair.offset.isMultiple(of: 2) ? 3 : 1)
        }
        return sum.isMultiple(of: 10)
    }
}
