import Foundation

/// "Where you left off": one card per book I'm reading, with my last line,
/// where I stopped and when, and one way to keep going. Built from what's
/// already saved; nothing new is stored.
@MainActor
public enum PickUp {
    public enum Action: Equatable, Sendable {
        /// A series whose next issue is out: write about that issue.
        case readNext(String)
        case continueReading
        /// Nothing written or marked yet.
        case start
    }

    public struct Card: Equatable, Identifiable {
        /// The book's ID.
        public var id: UUID
        public var title: String
        public var isComic: Bool
        /// The first line of my newest entry (not a mark), if it has text.
        public var lastLine: String?
        /// "p. 212 · Tuesday", "Read #15 · today".
        public var whereAndWhen: String?
        /// "#16 is out", or "#16 comes out Sunday" within a week.
        public var pill: String?
        public var action: Action
    }

    /// How far ahead a coming issue still gets a pill.
    static let soonDays = 7

    public static func cards(for books: [Book], today: Date, calendar: Calendar) -> [Card] {
        LibraryOrdering.currentReads(books).map { card(for: $0, today: today, calendar: calendar) }
    }

    private static func card(for book: Book, today: Date, calendar: Calendar) -> Card {
        let entries = book.openReading?.entriesByDate ?? []
        // The newest entry that has text: "Where did you stop?" can save one
        // with only a page, and that shouldn't hide my last real line.
        let lastLine = entries.reversed().lazy
            .filter { !$0.isMark }
            .map(DisplayText.firstLine(of:))
            .first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        let whereAndWhen = entries.last { $0.progressValue != nil }.map { stop in
            let place = place(of: stop)
            return "\(stop.isMark ? "Read \(place)" : place) · \(relativeDay(stop.createdAt, today: today, calendar: calendar))"
        }

        var pill: String?
        var action: Action = entries.isEmpty ? .start : .continueReading
        if book.isSeries, let reading = book.openReading {
            let result = NextIssueCheck.result(list: book.issues, position: book.currentStop(in: reading)?.value,
                                               today: IssueList.day(today, calendar: calendar))
            switch result {
            case .askToStart(let next):
                pill = "#\(next.label) is out"
                action = .readNext(next.label)
            case .comesOut(let next, let day):
                if let date = date(day, calendar: calendar), let days = daysBetween(today, date, calendar: calendar),
                   days >= 0, days <= soonDays {
                    pill = "#\(next.label) comes out \(days == 0 ? "today" : days == 1 ? "tomorrow" : weekday(date, calendar: calendar))"
                }
            case .noDate, .nothing:
                break
            }
        }

        return Card(id: book.id, title: book.title, isComic: book.isComic, lastLine: lastLine,
                    whereAndWhen: whereAndWhen, pill: pill, action: action)
    }

    /// "p. 212", "ch. 4", "#15".
    private static func place(of entry: Entry) -> String {
        let value = entry.progressValue ?? 0
        switch entry.unitValue {
        case .issue?: return "#\(entry.progressLabel ?? String(value))"
        case .chapter?: return "ch. \(value)"
        default: return "p. \(value)"
        }
    }

    /// "today", "yesterday", the weekday within 6 days, then "Dec 2", or
    /// "Nov 5, 2025" in another year. A date ahead of today (another device's
    /// clock) counts as today.
    public static func relativeDay(_ date: Date, today: Date, calendar: Calendar) -> String {
        let days = daysBetween(date, today, calendar: calendar) ?? 0
        switch days {
        case ...0: return "today"
        case 1: return "yesterday"
        case 2...6: return weekday(date, calendar: calendar)
        default:
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.locale = Locale(identifier: "en_US_POSIX")
            let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: today)
            formatter.dateFormat = sameYear ? "MMM d" : "MMM d, yyyy"
            return formatter.string(from: date)
        }
    }

    private static func daysBetween(_ from: Date, _ to: Date, calendar: Calendar) -> Int? {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: from), to: calendar.startOfDay(for: to)).day
    }

    private static func weekday(_ date: Date, calendar: Calendar) -> String {
        var english = calendar
        english.locale = Locale(identifier: "en_US_POSIX")
        return english.weekdaySymbols[calendar.component(.weekday, from: date) - 1]
    }

    /// A `yyyy-MM-dd` day as a date at its start.
    private static func date(_ day: String, calendar: Calendar) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
