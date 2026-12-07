import Foundation

/// A comic series' issues in reading order, as saved from Metron.
///
/// Days are kept as the `yyyy-MM-dd` strings Metron sends and compared as
/// strings with today's date in my time zone, so a time zone can never move
/// a release by a day.
public struct IssueList: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public var metronID: Int
        public var label: String
        public var coverURL: URL?
        public var coverDay: String?
        public var storeDay: String?

        public init(metronID: Int, label: String, coverURL: URL?, coverDay: String?, storeDay: String?) {
            self.metronID = metronID
            self.label = label
            self.coverURL = coverURL
            self.coverDay = coverDay
            self.storeDay = storeDay
        }

        /// The store date, else the cover date.
        public var releaseDay: String? { storeDay ?? coverDay }
    }

    public private(set) var items: [Item]

    /// Sorted by release day, then the label's leading number, then the label.
    /// Items with no day go last, and labels with no number after numbered ones.
    public init(items: [Item]) {
        self.items = items.sorted(by: Self.inOrder)
    }

    public init(data: Data) throws {
        self = try JSONDecoder().decode(IssueList.self, from: data)
    }

    private enum CodingKeys: String, CodingKey { case items }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(items: try container.decode([Item].self, forKey: .items))
    }

    public func encoded() -> Data {
        // Encoding plain strings, ints, and URLs can't fail.
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    // MARK: Positions (1-based)

    public func position(ofMetronID id: Int) -> Int? {
        items.firstIndex { $0.metronID == id }.map { $0 + 1 }
    }

    /// Labels match ignoring case, a leading `#`, and spaces.
    public func position(ofLabel label: String) -> Int? {
        let key = Self.labelKey(label)
        return items.firstIndex { Self.labelKey($0.label) == key }.map { $0 + 1 }
    }

    /// By Metron ID, then by label, then the entry's stored value.
    public func position(for entry: Entry) -> Int? {
        if let id = entry.progressSourceID.flatMap(Int.init), let position = position(ofMetronID: id) {
            return position
        }
        if let label = entry.progressLabel, let position = position(ofLabel: label) {
            return position
        }
        return entry.progressValue
    }

    /// Where an issue that isn't in the list goes for now: the label's leading
    /// whole number, else one past the highest position.
    public static func placeholderPosition(label: String, highest: Int?) -> Int {
        if let match = cleaned(label).firstMatch(of: /^\d+/), let number = Int(match.output) {
            return number
        }
        return (highest ?? 0) + 1
    }

    // MARK: Next and out since

    /// The issue after a position. With no position, the first issue.
    public func next(after position: Int?) -> Item? {
        let index = position ?? 0
        return index < items.count ? items[index] : nil
    }

    /// How many issues after a position are out by today.
    public func outSince(after position: Int?, today: String) -> Int {
        guard let position, position < items.count else { return 0 }
        return items[position...].filter { ($0.releaseDay ?? "9999") <= today }.count
    }

    // MARK: Days

    /// `yyyy-MM-dd` for a date in the calendar's time zone.
    public static func day(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// "Dec 10", or "Dec 10, 2026" when the year isn't today's.
    public static func displayDay(_ day: String, today: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: day) else { return day }
        formatter.dateFormat = day.prefix(4) == today.prefix(4) ? "MMM d" : "MMM d, yyyy"
        return formatter.string(from: date)
    }

    // MARK: Helpers

    private static func cleaned(_ label: String) -> String {
        var text = label.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("#") { text.removeFirst() }
        return text.trimmingCharacters(in: .whitespaces)
    }

    private static func labelKey(_ label: String) -> String {
        cleaned(label).lowercased().filter { !$0.isWhitespace }
    }

    private static func leadingNumber(_ label: String) -> Double? {
        cleaned(label).firstMatch(of: /^\d+(\.\d+)?/).flatMap { Double($0.output.0) }
    }

    private static func inOrder(_ a: Item, _ b: Item) -> Bool {
        switch (a.releaseDay, b.releaseDay) {
        case let (x?, y?) where x != y: return x < y
        case (_?, nil): return true
        case (nil, _?): return false
        default: break
        }
        switch (leadingNumber(a.label), leadingNumber(b.label)) {
        case let (x?, y?) where x != y: return x < y
        case (_?, nil): return true
        case (nil, _?): return false
        default: return a.label < b.label
        }
    }
}
