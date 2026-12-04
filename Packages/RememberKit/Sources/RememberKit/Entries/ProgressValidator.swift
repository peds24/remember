import Foundation

/// Why a stopping point was rejected.
public enum ProgressError: Error, Equatable, Sendable {
    case negative
    case overTotal(Int, ProgressUnit)

    /// The text shown next to the field or in the sheet.
    public var message: String {
        switch self {
        case .negative:
            return "Can't be below 0."
        case .overTotal(let total, let unit):
            return "This book has \(total) \(ProgressValidator.unitName(unit, count: total))."
        }
    }
}

public enum ProgressValidator {
    /// A stopping point has to be 0 or more, and no more than the book's
    /// total when it has one. On `.overTotal` the UI offers to raise the total.
    public static func validate(_ value: Int, total: Int?, unit: ProgressUnit) -> Result<Int, ProgressError> {
        if value < 0 { return .failure(.negative) }
        if let total, value > total { return .failure(.overTotal(total, unit)) }
        return .success(value)
    }

    /// "page" / "pages", "chapter" / "chapters".
    public static func unitName(_ unit: ProgressUnit, count: Int) -> String {
        let singular = unit.rawString
        return count == 1 ? singular : singular + "s"
    }
}
