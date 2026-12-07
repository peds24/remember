import Foundation

/// A comic series found on Metron, before it's saved.
public struct SeriesCandidate: Equatable, Sendable {
    public var metronID: Int
    public var name: String
    public var startYear: Int?
    public var publisher: String?
    public var issueCount: Int?

    public init(metronID: Int, name: String, startYear: Int?, publisher: String?, issueCount: Int?) {
        self.metronID = metronID
        self.name = name
        self.startYear = startYear
        self.publisher = publisher
        self.issueCount = issueCount
    }
}

/// A single issue found on Metron by its barcode.
public struct IssueCandidate: Equatable, Sendable {
    public var metronID: Int
    public var label: String
    public var series: SeriesCandidate
    public var coverURL: URL?
    public var writers: String
    public var coverDay: String?
    public var storeDay: String?

    public init(metronID: Int, label: String, series: SeriesCandidate, coverURL: URL?,
                writers: String, coverDay: String?, storeDay: String?) {
        self.metronID = metronID
        self.label = label
        self.series = series
        self.coverURL = coverURL
        self.writers = writers
        self.coverDay = coverDay
        self.storeDay = storeDay
    }
}
