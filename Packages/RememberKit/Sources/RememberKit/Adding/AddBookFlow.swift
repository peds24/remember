import Foundation
import Observation

/// The add screen's steps, from the lookup to "Write an entry now?". It
/// covers books, collected editions, comic series, and single issues.
@MainActor
@Observable
public final class AddBookFlow {
    public enum Origin: Sendable {
        case results
        case manual
    }

    /// What I picked, kept while a duplicate is shown.
    public enum Pick {
        case book(BookCandidate)
        case series(SeriesCandidate)
        case issue(IssueCandidate)
        case manualSeries(name: String, publisher: String?)
    }

    public enum State {
        case searching
        case results
        case manualForm
        case duplicate(DuplicateMatch, Pick)
        case chooseUnit(BookCandidate)
        case saving
        case askWrite(Book)
        /// "Write about #N now?"
        case askIssue(bookID: UUID, IssueCandidate)
        case needsMetronLogin
        case done(Destination)

        /// Where to go once the flow is done, else nil.
        public var destination: Destination? {
            if case .done(let destination) = self { destination } else { nil }
        }
    }

    public enum IssueAnswer: Sendable {
        case write
        case markRead
        case notNow
    }

    public let query: String
    public let previous: Destination
    private let lookup: LookupService
    private let library: Library
    private let refresher: IssueListRefresher

    public private(set) var state: State = .results
    public private(set) var results = LookupResults()
    public var manualDraft: (title: String, author: String, pageCount: Int?) = ("", "", nil)
    public private(set) var origin: Origin = .results
    /// The message shown on the current step, if something went wrong.
    public var error: String?
    /// The note above title-search books when Metron had a problem.
    public private(set) var metronNote: String?
    /// True once "Write" made an entry for an issue, so the host runs the
    /// next-issue check after selecting it. A cancel never sets it.
    public private(set) var wroteIssue = false
    /// The issue-list refresh started after saving a series.
    public private(set) var refreshTask: Task<Void, Never>?
    /// What I picked last, for the heading while it saves.
    private var pickedTitle: String?

    /// "Add “Project Hail Mary”" once I've picked something, never the ISBN
    /// or barcode I searched for; just "Add" before that.
    public var heading: String {
        let title: String? = switch state {
        case .chooseUnit(let candidate): candidate.title
        case .duplicate(_, let pick): pick.title
        case .askWrite(let book): book.title
        case .askIssue(_, let issue): "\(issue.series.name) #\(issue.label)"
        case .saving: pickedTitle
        default: nil
        }
        return title.map { "Add “\($0)”" } ?? "Add"
    }

    /// After "Not now" on a series added from an issue: waits for the issue
    /// list, then counts the issues before it as read.
    public private(set) var startingPointTask: Task<Void, Never>?
    /// True when this add came from the scanner, so the book is in my hand
    /// and a photo of its cover can be offered.
    public var fromScan = false

    public init(query: String, previous: Destination, lookup: LookupService, library: Library,
                refresher: IssueListRefresher) {
        self.query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        self.previous = previous
        self.lookup = lookup
        self.library = library
        self.refresher = refresher
    }

    // MARK: Searching

    /// Runs the lookup. A cancel while it runs wins, and the results are
    /// dropped.
    public func start() async {
        // ＋ Add opens an empty add screen: nothing to look up yet.
        guard !query.isEmpty else {
            state = .results
            return
        }
        state = .searching
        error = nil
        metronNote = nil
        let found = await lookup.lookup(query)
        guard case .searching = state, !Task.isCancelled else { return }
        results = found

        let isUPC = ISBN.normalize(query) == nil && UPC.normalize(query) != nil
        if isUPC {
            if results.metronProblem == .missingLogin {
                state = .needsMetronLogin
                return
            }
            if let problem = results.metronProblem {
                error = problem.userMessage(forUPC: true)
            }
        } else if let problem = results.metronProblem {
            metronNote = problem.userMessage(forUPC: false)
        }
        state = .results
    }

    /// Starts from an issue the scanner's confirm card already found, so it
    /// isn't looked up again. It goes through the same duplicate check and
    /// saving as picking it from the results.
    public func start(picking issue: IssueCandidate) async {
        results = LookupResults(issues: [issue])
        error = nil
        metronNote = nil
        state = .results
        await pick(issue: issue)
    }

    // MARK: Picking

    public func pick(_ candidate: BookCandidate) {
        pickedTitle = candidate.title
        origin = .results
        checkBook(candidate)
    }

    public func pick(series: SeriesCandidate) async {
        guard case .results = state else { return }
        pickedTitle = series.name
        origin = .results
        if let match = check({ try library.duplicate(ofSeriesNamed: series.name, metronID: series.metronID) }) {
            state = .duplicate(match, .series(series))
            return
        }
        await save(series: series)
    }

    public func pick(issue: IssueCandidate) async {
        guard case .results = state else { return }
        pickedTitle = "\(issue.series.name) #\(issue.label)"
        origin = .results
        let series = issue.series
        if let match = check({ try library.duplicate(ofSeriesNamed: series.name, metronID: series.metronID) }) {
            state = .duplicate(match, .issue(issue))
            return
        }
        await save(issue: issue)
    }

    public func openManualForm() {
        error = nil
        state = .manualForm
    }

    public func submitManual(title: String, author: String, pageCount: Int?) {
        manualDraft = (title, author, pageCount)
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            error = LibraryError.blankTitle.errorDescription
            return
        }
        error = nil
        origin = .manual
        checkBook(.manual(title: title, author: author, pageCount: pageCount))
    }

    public func submitManualSeries(name: String, publisher: String?) {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            error = LibraryError.blankTitle.errorDescription
            state = .manualForm
            return
        }
        error = nil
        origin = .manual
        if let match = check({ try library.duplicate(ofSeriesNamed: name, metronID: nil) }) {
            state = .duplicate(match, .manualSeries(name: name, publisher: publisher))
            return
        }
        saveManualSeries(name: name, publisher: publisher)
    }

    // MARK: Duplicates

    public func addAnyway() async {
        guard case .duplicate(_, let pick) = state else { return }
        switch pick {
        case .book(let candidate): state = .chooseUnit(candidate)
        case .series(let series): await save(series: series)
        case .issue(let issue): await save(issue: issue)
        case .manualSeries(let name, let publisher): saveManualSeries(name: name, publisher: publisher)
        }
    }

    public func openExisting() {
        guard case .duplicate(let match, _) = state else { return }
        state = .done(.book(match.book.id))
    }

    /// Starts a new reading of a finished book. Books only; series resume.
    public func readAgain() {
        guard case .duplicate(let match, .book) = state else { return }
        attempt {
            try library.readAgain(match.book)
            state = .done(.entry(try library.startEntry(for: match.book).id))
        }
    }

    /// Picks a stopped or finished series back up. From an issue, it then
    /// asks about that issue.
    public func resumeExisting() {
        guard case .duplicate(let match, let pick) = state else { return }
        let book = match.book
        attempt {
            if !book.isCurrent { try library.resume(book) }
            if case .issue(let issue) = pick {
                state = .askIssue(bookID: book.id, issue)
            } else {
                state = .done(.book(book.id))
            }
        }
    }

    /// The issue belongs to a series I'm reading: ask about it on that book.
    public func logIssue() {
        guard case .duplicate(let match, .issue(let issue)) = state else { return }
        state = .askIssue(bookID: match.book.id, issue)
    }

    // MARK: Saving

    public func chooseUnit(_ unit: ProgressUnit, chapterCount: Int?, isComic: Bool = false) async {
        guard case .chooseUnit(let candidate) = state else { return }
        state = .saving
        var cover: Data?
        if origin == .results, let url = candidate.coverURL {
            cover = await lookup.downloadCover(url)
            guard stillSaving else { return }
        }
        do {
            let book = try library.addBook(candidate, unit: unit, chapterCount: chapterCount, cover: cover,
                                           format: isComic ? .collected : .book)
            state = .askWrite(book)
        } catch {
            self.error = Self.message(error)
            state = .chooseUnit(candidate)
        }
    }

    /// "Write an entry now?"
    /// "Take a photo of the cover": offered on the "Write an entry now?" step
    /// for a scanned book that got no cover from Open Library or Google.
    public var offersCoverPhoto: Bool {
        guard fromScan, case .askWrite(let book) = state else { return false }
        return book.coverImage == nil
    }

    /// Saves the photo as the cover and stays on "Write an entry now?".
    public func setCover(_ data: Data) {
        guard case .askWrite(let book) = state else { return }
        attempt { try library.setCoverIfMissing(data, on: book) }
    }

    public func answerWrite(_ yes: Bool) {
        guard case .askWrite(let book) = state else { return }
        guard yes else {
            state = .done(.book(book.id))
            return
        }
        attempt { state = .done(.entry(try library.startEntry(for: book).id)) }
    }

    /// "Write about #N now?" If the issue list hasn't arrived yet, the issue
    /// gets a placeholder position that corrects itself once it does.
    public func answerIssue(_ answer: IssueAnswer) {
        guard case .askIssue(let bookID, let issue) = state else { return }
        attempt {
            guard let book = try library.book(id: bookID) else { return }
            switch answer {
            case .write:
                let entry = try library.startEntry(for: book)
                try library.setIssue(metronID: issue.metronID, label: issue.label, on: entry)
                wroteIssue = true
                state = .done(.entry(entry.id))
            case .markRead:
                try library.addMark(on: book, value: nil, label: issue.label)
                state = .done(.book(book.id))
            case .notNow:
                state = .done(.book(book.id))
                startAt(issue, on: book)
            }
        }
    }

    /// Adding a newer issue means I've read everything before it, so the
    /// series starts at that issue: a mark goes on the issue before it, once
    /// the issue list is in. Nothing for the first issue, or when the list
    /// doesn't have it.
    private func startAt(_ issue: IssueCandidate, on book: Book) {
        let refresh = refreshTask
        let library = library
        startingPointTask = Task { @MainActor in
            await refresh?.value
            guard let list = book.issues, let reading = book.openReading,
                  book.currentStop(in: reading) == nil,
                  let position = list.position(ofMetronID: issue.metronID) ?? list.position(ofLabel: issue.label),
                  position > 1 else { return }
            let before = list.items[position - 2]
            _ = try? library.addMark(on: book, value: nil, label: before.label)
        }
    }

    // MARK: Leaving

    public func back() {
        switch state {
        case .duplicate, .chooseUnit:
            state = origin == .manual ? .manualForm : .results
        case .manualForm:
            state = .results
        default:
            break
        }
    }

    /// Goes back to where I was. Once the flow is done, it stays done.
    public func cancel() {
        if case .done = state { return }
        state = .done(previous)
    }

    // MARK: Helpers

    private func checkBook(_ candidate: BookCandidate) {
        if let match = check({ try library.duplicate(of: candidate) }) {
            state = .duplicate(match, .book(candidate))
        } else {
            state = .chooseUnit(candidate)
        }
    }

    /// A series from a search: the publisher comes from the detail request.
    /// The cover and the issue list come later, from the refresher.
    private func save(series: SeriesCandidate) async {
        state = .saving
        var merged = series
        let detail = await lookup.seriesDetail(id: series.metronID)
        guard stillSaving else { return }
        if let detail {
            merged.publisher = detail.publisher ?? series.publisher
            merged.startYear = series.startYear ?? detail.startYear
        }
        attempt {
            let book = try library.addSeries(merged, writers: "", issues: nil, cover: nil)
            startRefresh(book)
            state = .askWrite(book)
        }
    }

    /// An issue from a barcode: its cover and the series detail are fetched
    /// at the same time, and either can fail without stopping the save.
    private func save(issue: IssueCandidate) async {
        state = .saving
        let lookup = self.lookup
        let coverURL = issue.coverURL
        async let cover: Data? = coverURL == nil ? nil : await lookup.downloadCover(coverURL!)
        async let detail = lookup.seriesDetail(id: issue.series.metronID)
        var series = issue.series
        if let detail = await detail {
            series.publisher = detail.publisher ?? series.publisher
            series.startYear = series.startYear ?? detail.startYear
        }
        let coverData = await cover
        guard stillSaving else { return }
        attempt {
            let book = try library.addSeries(series, writers: issue.writers, issues: nil, cover: coverData)
            startRefresh(book)
            state = .askIssue(bookID: book.id, issue)
        }
    }

    /// False once a cancel or back moved the flow on during an await, so
    /// nothing gets saved behind my back.
    private var stillSaving: Bool {
        if case .saving = state, !Task.isCancelled { return true }
        return false
    }

    private func saveManualSeries(name: String, publisher: String?) {
        attempt { state = .askWrite(try library.addManualSeries(name: name, publisher: publisher)) }
    }

    private func startRefresh(_ book: Book) {
        let refresher = self.refresher
        refreshTask = Task { await refresher.refresh(book) }
    }

    /// Runs a duplicate check. A failed fetch counts as no duplicate.
    private func check(_ run: () throws -> DuplicateMatch?) -> DuplicateMatch? {
        (try? run()) ?? nil
    }

    /// Runs a library change and shows its error, if any, on this step.
    private func attempt(_ run: () throws -> Void) {
        do {
            try run()
        } catch {
            self.error = Self.message(error)
            if case .saving = state { state = origin == .manual ? .manualForm : .results }
        }
    }

    private static func message(_ error: any Error) -> String {
        (error as? LibraryError)?.errorDescription ?? error.localizedDescription
    }
}

extension AddBookFlow.Pick {
    /// The name the heading shows for it.
    var title: String {
        switch self {
        case .book(let candidate): candidate.title
        case .series(let series): series.name
        case .issue(let issue): "\(issue.series.name) #\(issue.label)"
        case .manualSeries(let name, _): name
        }
    }
}

public extension DuplicateMatch {
    /// The book already in the library.
    var book: Book {
        switch self {
        case .current(let book), .finished(let book), .possible(let book): book
        }
    }
}
