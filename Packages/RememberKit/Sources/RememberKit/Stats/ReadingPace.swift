import Foundation

/// Minutes per page for the reading-time estimate, kept in `UserDefaults`.
public enum ReadingPace {
    public static let defaultMinutesPerPage = 1.5
    public static let range = 0.5...5.0
    public static let step = 0.1
    public static let defaultsKey = "minutesPerPage"
}
