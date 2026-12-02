import Foundation

/// ISBN parsing. Every ISBN the app stores or sends to an API is ISBN-13.
public enum ISBN {
    /// Returns the query as an ISBN-13, or nil if it isn't a valid ISBN-10
    /// or ISBN-13. Hyphens and spaces are ignored, and `x` is read as `X`.
    public static func normalize(_ query: String) -> String? {
        let cleaned = query
            .filter { $0 != "-" && $0 != " " }
            .uppercased()
        let chars = Array(cleaned)

        switch chars.count {
        case 10:
            return fromISBN10(chars)
        case 13:
            return isValidISBN13(chars) ? cleaned : nil
        default:
            return nil
        }
    }

    private static func fromISBN10(_ chars: [Character]) -> String? {
        // 9 digits, then a digit or X.
        var sum = 0
        for (i, c) in chars.enumerated() {
            let weight = 10 - i
            if let d = c.wholeNumberValue, c.isASCII {
                sum += d * weight
            } else if c == "X", i == 9 {
                sum += 10 * weight
            } else {
                return nil
            }
        }
        guard sum % 11 == 0 else { return nil }

        let first12 = Array("978") + chars.prefix(9)
        return String(first12) + String(isbn13CheckDigit(first12))
    }

    private static func isValidISBN13(_ chars: [Character]) -> Bool {
        guard chars.allSatisfy({ $0.isASCII && $0.isNumber }) else { return false }
        let prefix = String(chars.prefix(3))
        guard prefix == "978" || prefix == "979" else { return false }
        return isbn13CheckDigit(Array(chars.prefix(12))) == chars[12].wholeNumberValue
    }

    /// Weights 1 and 3, alternating; the check digit makes the sum a multiple of 10.
    private static func isbn13CheckDigit(_ first12: [Character]) -> Int {
        let sum = first12.enumerated().reduce(0) { total, pair in
            let digit = pair.element.wholeNumberValue ?? 0
            return total + digit * (pair.offset.isMultiple(of: 2) ? 1 : 3)
        }
        return (10 - sum % 10) % 10
    }
}
