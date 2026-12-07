import Foundation

/// The numbers shown for one reading of a book or series. Never stored;
/// worked out again whenever the reading or its entries change.
public struct BookStats: Equatable, Sendable {
    public var unit: ProgressUnit
    public var position: Int?
    public var total: Int?
    public var percentDone: Int?
    public var remaining: Int?
    public var dayNumber: Int
    public var estimatedMinutes: Int?
    /// The issue I stopped at, for a series.
    public var issueLabel: String?
    /// How many issues after mine are out by today, for a series.
    public var outSince: Int?

    public static func make(book: Book, reading: Reading, minutesPerPage: Double,
                            today: Date, calendar: Calendar) -> BookStats {
        let unit = book.unit
        let stop = book.currentStop(in: reading)
        let end = reading.endedAt ?? today
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: reading.startedAt),
                                           to: calendar.startOfDay(for: end)).day ?? 0
        var stats = BookStats(unit: unit, position: stop?.value, total: nil, percentDone: nil,
                              remaining: nil, dayNumber: max(0, days) + 1, estimatedMinutes: nil,
                              issueLabel: nil, outSince: nil)

        if book.isSeries {
            if let stop {
                stats.issueLabel = stop.label ?? String(stop.value)
                stats.outSince = book.issues?.outSince(after: stop.value,
                                                       today: IssueList.day(today, calendar: calendar))
            }
            return stats
        }

        stats.total = book.total
        if let position = stop?.value, let total = book.total {
            stats.percentDone = min(100, max(0, position * 100 / total))
            stats.remaining = max(0, total - position)
        }
        if unit == .page {
            stats.estimatedMinutes = estimate(reading: reading, unit: unit, minutesPerPage: minutesPerPage)
        }
        return stats
    }

    /// Forward jumps in pages, from page 0, times the pace. Backward jumps
    /// are skipped. Nil when nothing has been logged.
    private static func estimate(reading: Reading, unit: ProgressUnit, minutesPerPage: Double) -> Int? {
        let values = reading.entriesByDate.filter { $0.unitValue == unit }.compactMap(\.progressValue)
        guard !values.isEmpty else { return nil }
        var last = 0
        var pages = 0
        for value in values {
            if value > last { pages += value - last }
            last = value
        }
        return Int((Double(pages) * minutesPerPage).rounded())
    }

    // MARK: Showing

    /// "≈ 35 m read (estimate)", "≈ 4 h 10 m read (estimate)", or nil for 0.
    public static func formatEstimate(minutes: Int) -> String? {
        guard minutes > 0 else { return nil }
        let hours = minutes / 60
        let rest = minutes % 60
        let time = switch (hours, rest) {
        case (0, _): "\(rest) m"
        case (_, 0): "\(hours) h"
        default: "\(hours) h \(rest) m"
        }
        return "≈ \(time) read (estimate)"
    }

    /// The parts that apply, in order. "day N" is always there.
    public func displayParts() -> [String] {
        var parts: [String] = []
        if let issueLabel {
            parts.append("#\(issueLabel)")
            if let outSince, outSince > 0 { parts.append("\(outSince) out since") }
        } else if let position {
            parts.append("\(unit.rawString) \(position)")
            if let percentDone { parts.append("\(percentDone)%") }
            if let remaining {
                parts.append("\(remaining) \(ProgressValidator.unitName(unit, count: remaining)) left")
            }
        }
        parts.append("day \(dayNumber)")
        if unit == .page, let estimatedMinutes, let estimate = Self.formatEstimate(minutes: estimatedMinutes) {
            parts.append(estimate)
        }
        return parts
    }

    public var displayString: String { displayParts().joined(separator: " · ") }
}
