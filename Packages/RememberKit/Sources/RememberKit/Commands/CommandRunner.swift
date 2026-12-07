import Foundation

/// The command bar's panel and the app around it.
@MainActor
public protocol CommandRunnerHost: AnyObject {
    func hidePanel()
    func showMainWindow()
}

/// What the bar does after a command runs.
public enum CommandOutcome: Equatable, Sendable {
    /// The bar hides.
    case close
    /// Shown in place of the suggestions, then the bar closes.
    case message(String)
    /// Shown under the field. The bar stays open and nothing was saved.
    case hint(String)
}

/// Runs a command from the bar. Every verb except `mark` hides the bar,
/// shows the main window, and goes through the exit guard. `mark` stays in
/// the bar unless the guard needs to ask.
@MainActor
public final class CommandRunner {
    private let navigator: Navigator
    private weak var host: CommandRunnerHost?
    private let today: () -> Date
    private let calendar: Calendar

    private var library: Library { navigator.library }

    public init(navigator: Navigator, host: CommandRunnerHost, today: @escaping () -> Date = Date.init,
                calendar: Calendar = .current) {
        self.navigator = navigator
        self.host = host
        self.today = today
        self.calendar = calendar
    }

    @discardableResult
    public func run(_ verb: CommandVerb, query: String, book: Book?, location: String?) -> CommandOutcome {
        if verb == .mark, let book { return mark(book, query: query, location: location) }

        // Show the window while the panel still has focus, so the app is
        // allowed to come to the front, then hide the panel.
        host?.showMainWindow()
        host?.hidePanel()
        let bookID = book?.id
        navigator.requestExit(for: .command { [weak self] in
            self?.carryOut(verb, query: query, bookID: bookID)
        })
        return .close
    }

    // MARK: Verbs that open the window

    private func carryOut(_ verb: CommandVerb, query: String, bookID: UUID?) {
        do {
            if verb == .add {
                navigator.select(.add(query: query))
                return
            }
            guard let bookID, let book = try library.book(id: bookID) else { return }
            switch verb {
            case .write:
                navigator.select(.entry(try library.startEntry(for: book).id))
            case .remember:
                if let newest = book.navigableEntries.last {
                    navigator.select(.entry(newest.id))
                } else {
                    navigator.select(.book(book.id))
                }
            case .finish:
                navigator.select(.entry(try library.finish(book).id))
            case .add, .mark:
                break
            }
        } catch {
            navigator.lastError = Self.libraryError(error)
        }
    }

    // MARK: mark

    private final class MarkResult {
        var line: String?
        var deferred = false
    }

    private func mark(_ book: Book, query: String, location: String?) -> CommandOutcome {
        if let hint = hint(for: book, query: query, location: location) { return .hint(hint) }

        let result = MarkResult()
        let bookID = book.id
        let value = location.flatMap { Int($0) }
        let exit = navigator.requestExit(for: .command { [weak self] in
            guard let self else { return }
            do {
                guard let book = try library.book(id: bookID) else { return }
                let mark = try library.addMark(on: book, value: book.isSeries ? nil : value,
                                               label: book.isSeries ? location : nil)
                result.line = line(for: mark, on: book)
            } catch {
                let error = Self.libraryError(error)
                if result.deferred { navigator.lastError = error } else { result.line = error.errorDescription }
            }
        })
        switch exit {
        case .allowed:
            return .message(result.line ?? "")
        case .blocked:
            // The sheet is showing in the main window, so the bar loses focus.
            result.deferred = true
            return .close
        case .dropped:
            host?.showMainWindow()
            host?.hidePanel()
            return .close
        }
    }

    /// A book needs a page or chapter. A series needs an issue, unless the
    /// list knows the next one.
    private func hint(for book: Book, query: String, location: String?) -> String? {
        let title = query.isEmpty ? book.title.lowercased() : query
        if book.isSeries {
            guard location == nil else { return nil }
            let stop = book.openReading.flatMap { book.currentStop(in: $0)?.value }
            return book.issues?.next(after: stop) == nil ? "type the issue: mark \(title) #15" : nil
        }
        guard location.flatMap({ Int($0) }) == nil else { return nil }
        let unit = book.unit == .chapter ? "chapter" : "page"
        return "type the \(unit): mark \(title) \(unit == "chapter" ? 12 : 142)"
    }

    /// "Marked page 142", or "Marked #16 · #17 is out" for a series.
    private func line(for mark: Entry, on book: Book) -> String {
        guard book.isSeries else {
            return "Marked \(DisplayText.stoppedAt(mark) ?? "")"
        }
        let marked = "Marked #\(mark.progressLabel ?? "")"
        let todayDay = IssueList.day(today(), calendar: calendar)
        let stop = book.openReading.flatMap { book.currentStop(in: $0)?.value }
        switch NextIssueCheck.result(list: book.issues, position: stop, today: todayDay) {
        case .askToStart(let next): return "\(marked) · #\(next.label) is out"
        case .comesOut(let next, let day):
            return "\(marked) · #\(next.label) comes out \(IssueList.displayDay(day, today: todayDay))"
        case .noDate(let next): return "\(marked) · #\(next.label) has no date yet"
        case .nothing: return marked
        }
    }

    private static func libraryError(_ error: any Error) -> LibraryError {
        error as? LibraryError ?? .saveFailed(error.localizedDescription)
    }
}
