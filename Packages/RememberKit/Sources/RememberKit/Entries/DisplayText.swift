import Foundation

/// Short pieces of text the views show, kept here so they can be tested.
public enum DisplayText {
    /// "1st", "2nd", "3rd", "4th", "11th", "21st".
    public static func ordinal(_ n: Int) -> String {
        let suffix: String
        switch (n % 10, n % 100) {
        case (_, 11...13): suffix = "th"
        case (1, _): suffix = "st"
        case (2, _): suffix = "nd"
        case (3, _): suffix = "rd"
        default: suffix = "th"
        }
        return "\(n)\(suffix)"
    }

    /// "2nd read".
    public static func readLabel(_ n: Int) -> String { "\(ordinal(n)) read" }

    /// The first line with text, without heading marks.
    @MainActor
    public static func firstLine(of entry: Entry) -> String {
        let line = entry.body.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""
        return line.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces)
    }

    /// "page 142", "chapter 7", or "#15". Nil with no stopping point.
    @MainActor
    public static func stoppedAt(_ entry: Entry) -> String? {
        guard let value = entry.progressValue, let unit = entry.unitValue else { return nil }
        if unit == .issue { return "#\(entry.progressLabel ?? String(value))" }
        return "\(unit.rawString) \(value)"
    }

    /// "Read #15 · Dec 4" or "Read to page 142 · Dec 4".
    @MainActor
    public static func markLine(_ mark: Entry, today: String, calendar: Calendar) -> String {
        let day = IssueList.displayDay(IssueList.day(mark.createdAt, calendar: calendar), today: today)
        let what: String
        if mark.unitValue == .issue {
            what = "Read #\(mark.progressLabel ?? mark.progressValue.map(String.init) ?? "")"
        } else {
            what = "Read to \(stoppedAt(mark) ?? "")"
        }
        return "\(what) · \(day)"
    }

    /// Up to five issue labels on each side of where I stopped, for the
    /// footer's issue field.
    public static func issueSuggestions(_ list: IssueList?, around position: Int?, each: Int = 5) -> [String] {
        guard let list, !list.items.isEmpty else { return [] }
        let center = position ?? 0
        let low = max(1, center - each)
        let high = min(list.items.count, center + each)
        guard low <= high else { return [] }
        return (low...high).map { list.items[$0 - 1].label }
    }
}
