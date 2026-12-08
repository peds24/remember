import Foundation
import Observation

/// Where the main window is.
public enum Destination: Equatable, Sendable {
    case none
    case book(UUID)
    case entry(UUID)
    case add(query: String)
}

/// Why I'm trying to leave the current entry.
public enum ExitReason {
    case navigate(Destination)
    case command(@MainActor @Sendable () -> Void)
    case quit
}

public enum ExitResult: Equatable, Sendable {
    case allowed
    /// The guard is asking; the reason runs after the sheet closes.
    case blocked
    /// Another exit is already waiting on the sheet, so this one was
    /// ignored. A quit answers `.terminateCancel`.
    case dropped
}

/// A leave that's waiting on the "Where did you stop?" or "Which issue?"
/// sheet.
public struct PendingExit: Identifiable {
    public let id: UUID
    public let entryID: UUID
    public let reason: ExitReason
    /// Whether the sheet asks for a page or an issue, and what it suggests.
    public let decision: ExitDecision
}

/// How the sheet was closed.
public enum PendingOutcome: Equatable, Sendable {
    case saved(Int, raisingTotal: Bool)
    case savedIssue(String)
    case deleted
    case cancelled
}

@MainActor
public protocol NavigatorHost: AnyObject {
    func showMainWindow()
    func replyToTerminate(_ shouldQuit: Bool)
}

/// The main window's selection, and the exit guard that every way of
/// leaving an entry goes through. It has no network access.
@MainActor
@Observable
public final class Navigator {
    public let library: Library
    public weak var host: NavigatorHost?
    private let today: () -> Date
    private let calendar: Calendar

    public private(set) var selection: Destination = .none {
        didSet {
            guard selection != oldValue else { return }
            lastError = nil
            notice = nil
            // Going from one add screen to another keeps the first place I
            // came from, so Esc always gets back there.
            if case .add = selection {
                if case .add = oldValue {} else { previousSelection = oldValue }
            }
        }
    }

    /// The selection from just before it became `.add`.
    public private(set) var previousSelection: Destination = .none
    public private(set) var pendingExit: PendingExit?
    /// Shown by whoever made the change. Cleared when the selection changes.
    public var lastError: LibraryError?
    /// The entry view's next-issue banner. Cleared when the entry changes.
    public private(set) var notice: NextIssueResult?

    public init(library: Library, today: @escaping () -> Date = Date.init, calendar: Calendar = .current) {
        self.library = library
        self.today = today
        self.calendar = calendar
    }

    public var selectedEntry: Entry? {
        guard case .entry(let id) = selection else { return nil }
        return try? library.entry(id: id)
    }

    public var selectedBook: Book? {
        switch selection {
        case .book(let id): try? library.book(id: id)
        case .entry: selectedEntry?.book
        default: nil
        }
    }

    // MARK: Leaving

    /// Saves, runs the guard on the selected entry, and either carries out
    /// the reason or blocks and shows the sheet. While a sheet is up, every
    /// other request is dropped.
    @discardableResult
    public func requestExit(for reason: ExitReason) -> ExitResult {
        guard pendingExit == nil else { return .dropped }
        try? library.save()

        let entry = selectedEntry
        let decision = entry.map(EntryExitGuard.decide(for:)) ?? .leave
        switch decision {
        case .leave:
            carryOut(reason, after: false)
            return .allowed
        case .deleteThenLeave:
            if let entry { deleteAndShowBook(entry) }
            carryOut(reason, after: false)
            return .allowed
        case .askForProgress, .askForIssue:
            guard let entry else { return .allowed }
            pendingExit = PendingExit(id: UUID(), entryID: entry.id, reason: reason, decision: decision)
            host?.showMainWindow()
            return .blocked
        }
    }

    /// Tabs, the sidebar, and back/forward.
    public func navigate(to destination: Destination) {
        guard destination != selection else { return }
        requestExit(for: .navigate(destination))
    }

    /// Sets the selection without the guard. Only for when no entry is
    /// selected, or right after the selected entry was deleted.
    public func select(_ destination: Destination) {
        selection = destination
    }

    /// Applies the sheet's answer, then carries out the waiting reason. On
    /// an error the sheet stays up and the error is returned.
    @discardableResult
    public func resolvePendingExit(_ outcome: PendingOutcome) -> LibraryError? {
        guard let pending = pendingExit else { return nil }
        if outcome == .cancelled {
            pendingExit = nil
            if case .quit = pending.reason { host?.replyToTerminate(false) }
            return nil
        }
        do {
            if let entry = try library.entry(id: pending.entryID) {
                switch outcome {
                case .saved(let value, let raisingTotal):
                    try library.setProgress(value, on: entry, raisingTotal: raisingTotal)
                case .savedIssue(let label):
                    try library.setIssue(label, on: entry)
                case .deleted:
                    let bookID = entry.book?.id
                    try library.delete(entry)
                    if let bookID { selection = .book(bookID) }
                case .cancelled:
                    break
                }
            }
        } catch {
            return Self.libraryError(error)
        }
        pendingExit = nil
        carryOut(pending.reason, after: true)
        return nil
    }

    /// "New entry" from the footer, the overview, or the Debug menu.
    public func newEntry(in book: Book) {
        let id = book.id
        requestExit(for: .command { [weak self] in self?.startEntry(inBookWith: id) })
    }

    // MARK: Adding and scanning

    /// True while the scanner sheet is up.
    public private(set) var scannerOpen = false
    /// An issue the scanner's confirm card found, and the search it belongs
    /// to, for that add screen to start from.
    private var pendingIssue: (issue: IssueCandidate, query: String)?

    /// ＋ Add and ⌘N: an empty add screen, after the exit guard.
    public func openAdd() {
        pendingIssue = nil
        scannedQuery = nil
        requestExit(for: .command { [weak self] in self?.select(.add(query: "")) })
    }

    /// 📷: the exit guard first, then an empty add screen with the scanner
    /// over it. So a scan result never has to wait on "Where did you stop?".
    public func openScanner() {
        pendingIssue = nil
        scannedQuery = nil
        // Back to false first, so a sheet that never appeared can't leave
        // this stuck at true with no change for the window to see.
        scannerOpen = false
        requestExit(for: .command { [weak self] in
            self?.select(.add(query: ""))
            self?.scannerOpen = true
        })
    }

    public func closeScanner() {
        scannerOpen = false
    }

    /// The confirm card's "Add": opens the add screen for that code and
    /// leaves the issue for it to start from.
    public func add(issue: IssueCandidate, query: String) {
        pendingIssue = (issue, query)
        select(.add(query: query))
    }

    /// The ISBN the scanner just read, so that add screen knows the book is in
    /// my hand.
    private var scannedQuery: String?

    /// The scanner read a book's ISBN: its add screen, marked as scanned.
    public func addScanned(_ isbn: String) {
        scannedQuery = isbn
        select(.add(query: isbn))
    }

    /// Whether this search came from the scanner. Once, and only for the
    /// same search.
    public func takeScanned(for query: String) -> Bool {
        defer { scannedQuery = nil }
        return scannedQuery == query
    }

    /// The issue left by `add(issue:query:)`, once, and only for the same
    /// search. Anything else drops it, so it can't be added later unseen.
    public func takePendingIssue(for query: String) -> IssueCandidate? {
        defer { pendingIssue = nil }
        guard let pendingIssue, pendingIssue.query == query else { return nil }
        return pendingIssue.issue
    }

    // MARK: Comics

    /// Runs the next-issue check for the banner. Called after the footer
    /// saves an issue, and after the add flow's "Write" selects its entry.
    public func didSaveIssue(on book: Book) {
        guard let reading = book.openReading ?? book.latestReading else { return }
        let result = NextIssueCheck.result(list: book.issues,
                                           position: book.currentStop(in: reading)?.value,
                                           today: IssueList.day(today(), calendar: calendar))
        notice = result == .nothing ? nil : result
    }

    /// The banner's "Start #N": a new session entry on the same series,
    /// once the guard lets me leave this one.
    public func startNextIssue() {
        guard let id = selectedBook?.id else { return }
        requestExit(for: .command { [weak self] in self?.startEntry(inBookWith: id) })
    }

    public func dismissNotice() {
        notice = nil
    }

    // MARK: Helpers

    private func startEntry(inBookWith id: UUID) {
        do {
            guard let book = try library.book(id: id) else { return }
            select(.entry(try library.startEntry(for: book).id))
        } catch {
            lastError = Self.libraryError(error)
        }
    }

    /// Deletes the selected entry and lands on its book, so a command that
    /// doesn't navigate never leaves the window on a deleted entry.
    private func deleteAndShowBook(_ entry: Entry) {
        let bookID = entry.book?.id
        guard (try? library.delete(entry)) != nil else { return }
        if let bookID { selection = .book(bookID) }
    }

    private func carryOut(_ reason: ExitReason, after waiting: Bool) {
        switch reason {
        case .navigate(let destination): selection = destination
        case .command(let run): run()
        case .quit: if waiting { host?.replyToTerminate(true) }
        }
    }

    private static func libraryError(_ error: any Error) -> LibraryError {
        error as? LibraryError ?? .saveFailed(error.localizedDescription)
    }
}
