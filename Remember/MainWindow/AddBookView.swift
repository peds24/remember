import RememberKit
import SwiftUI

/// The add screen. Every step of `AddBookFlow` shows inline, with no alerts.
struct AddBookView: View {
    let query: String
    @Environment(Navigator.self) private var navigator
    @Environment(\.services) private var services
    @State private var flow: AddBookFlow?
    @State private var leaving = false

    var body: some View {
        // A ZStack, not a Group: a Group hands its modifiers to its children,
        // and before the flow exists there are none, so the task never ran.
        ZStack(alignment: .top) {
            if let flow {
                AddFlowContent(flow: flow, search: search)
                    .onChange(of: flow.state.destination) { _, destination in
                        if let destination, !leaving { finish(destination, wroteIssue: flow.wroteIssue) }
                    }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.rememberBackground)
        .task(id: query) {
            guard let services else { return }
            let flow = AddBookFlow(query: query, previous: navigator.previousSelection,
                                   lookup: services.lookup, library: services.library,
                                   refresher: services.refresher)
            flow.fromScan = navigator.takeScanned(for: query)
            self.flow = flow
            if let issue = navigator.takePendingIssue(for: query) {
                await flow.start(picking: issue)
            } else {
                await flow.start()
            }
        }
        .onExitCommand { flow?.cancel() }
        // Clicking a tab or the sidebar mid-save leaves this screen. Cancel
        // the flow so nothing gets saved behind my back.
        .onDisappear {
            leaving = true
            flow?.cancel()
        }
    }

    /// Return in the search box: a fresh add flow for the new text. The
    /// same text again just searches again.
    private func search(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == query {
            Task { await flow?.start() }
        } else {
            navigator.select(.add(query: trimmed))
        }
    }

    /// Selects where the flow ended. After "Write" on an issue, the entry is
    /// selected first and then the next-issue check runs.
    private func finish(_ destination: Destination, wroteIssue: Bool) {
        navigator.select(destination)
        if wroteIssue, case .entry(let id) = destination,
           let book = (try? navigator.library.entry(id: id))?.book {
            navigator.didSaveIssue(on: book)
        }
    }
}

private struct AddFlowContent: View {
    @Bindable var flow: AddBookFlow
    let search: (String) -> Void
    @Environment(\.openSettings) private var openSettings
    @State private var text = ""
    @State private var takingPhoto = false
    @FocusState private var searchFocused: Bool

    /// The search box shows while searching and on the results. The later
    /// steps keep the title, so it's clear what's being added.
    private var showsSearch: Bool {
        switch flow.state {
        case .searching, .results: true
        default: false
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    if showsSearch {
                        TextField("Title, ISBN, or barcode", text: $text)
                            .textFieldStyle(.roundedBorder)
                            .font(.literata(size: 17))
                            .focused($searchFocused)
                            .accessibilityIdentifier("addSearchField")
                            .onSubmit { search(text) }
                    } else {
                        Text("Add “\(flow.query)”").font(.literata(size: 22))
                    }
                    Spacer()
                    // Esc may have nothing focused to reach, so every step
                    // has a way back.
                    Button("Cancel") { flow.cancel() }
                }
                content
                if let error = flow.error {
                    Text(error).foregroundStyle(Color.rememberSecondaryText)
                }
            }
            .padding(24)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .task {
            text = flow.query
            guard flow.query.isEmpty else { return }
            // Focus set during the first layout is lost when the sidebar
            // button that opened this screen keeps it, so wait a moment.
            try? await Task.sleep(for: .milliseconds(150))
            searchFocused = true
        }
    }

    @ViewBuilder private var content: some View {
        switch flow.state {
        case .searching:
            HStack {
                ProgressView().controlSize(.small)
                Text("Looking it up…")
            }
        case .results:
            ResultsList(flow: flow)
        case .manualForm:
            ManualForm(flow: flow)
        case .duplicate(let match, let pick):
            DuplicateView(flow: flow, match: match, pick: pick)
        case .chooseUnit:
            UnitStep(flow: flow)
        case .saving:
            HStack { ProgressView().controlSize(.small); Text("Saving…") }
        case .askWrite(let book):
            VStack(alignment: .leading, spacing: 10) {
                Text("Added \(book.displayTitle). Write an entry now?")
                HStack {
                    Button("Yes") { flow.answerWrite(true) }.keyboardShortcut(.defaultAction)
                    Button("Not now") { flow.answerWrite(false) }
                    if flow.offersCoverPhoto {
                        Button("Take a photo of the cover") { takingPhoto = true }
                    }
                }
            }
            .sheet(isPresented: $takingPhoto) {
                CoverPhotoSheet { data in flow.setCover(data) }
            }
        case .askIssue(_, let issue):
            VStack(alignment: .leading, spacing: 10) {
                Text("Write about #\(issue.label) now?")
                HStack {
                    Button("Write") { flow.answerIssue(.write) }.keyboardShortcut(.defaultAction)
                    Button("Just mark it read") { flow.answerIssue(.markRead) }
                    Button("Not now") { flow.answerIssue(.notNow) }
                }
            }
        case .needsMetronLogin:
            VStack(alignment: .leading, spacing: 10) {
                Text(LookupError.missingLogin.userMessage(forUPC: true))
                HStack {
                    Button("Open Settings") {
                        NSApp.activate()
                        openSettings()
                    }
                    Button("Add by hand") { flow.openManualForm() }
                }
            }
        case .done:
            EmptyView()
        }
    }
}

private struct ResultsList: View {
    let flow: AddBookFlow

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !flow.results.isEmpty {
                results
                // Below the box, so it doesn't read as the next step for a
                // result. It's for when my book isn't in the list.
                Button("Not in the list? Add it by hand") { flow.openManualForm() }
                    .buttonStyle(.borderless)
                    .foregroundStyle(Color.accentColor)
                    .font(.footnote)
                    .accessibilityIdentifier("addByHand")
            } else if let note = flow.metronNote {
                Text(note).font(.footnote).foregroundStyle(Color.rememberSecondaryText)
            }
            // An empty add screen (＋ Add, ⌘N) hasn't searched for anything,
            // so there's nothing to fall back from yet.
            // A lookup error shows its own message above; adding by hand is
            // still the way out.
            if flow.results.isEmpty, !flow.query.isEmpty {
                if flow.error == nil {
                    Text("Nothing found.").foregroundStyle(Color.rememberSecondaryText)
                }
                Button("Add by hand") { flow.openManualForm() }
                    .accessibilityIdentifier("addByHand")
            }
        }
    }

    /// The search results, in their own box.
    private var results: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !flow.results.issues.isEmpty {
                section("Issues") {
                    ForEach(flow.results.issues, id: \.metronID) { issue in
                        row {
                            Task { await flow.pick(issue: issue) }
                        } label: {
                            HStack(spacing: 10) {
                                RemoteCoverView(url: issue.coverURL)
                                VStack(alignment: .leading) {
                                    Text("\(issue.series.name) #\(issue.label)")
                                    Text([issue.series.startYear.map(String.init), issue.writers.isEmpty ? nil : issue.writers]
                                        .compactMap { $0 }.joined(separator: " · "))
                                        .font(.caption).foregroundStyle(Color.rememberSecondaryText)
                                }
                            }
                        }
                    }
                }
            }
            if !flow.results.series.isEmpty {
                section("Series") {
                    ForEach(flow.results.series, id: \.metronID) { series in
                        row {
                            Task { await flow.pick(series: series) }
                        } label: {
                            VStack(alignment: .leading) {
                                Text(series.startYear.map { "\(series.name) (\($0))" } ?? series.name)
                                if let count = series.issueCount {
                                    Text("\(count) issues").font(.caption).foregroundStyle(Color.rememberSecondaryText)
                                }
                            }
                        }
                    }
                }
            }
            if let note = flow.metronNote {
                Text(note).font(.footnote).foregroundStyle(Color.rememberSecondaryText)
            }
            if !flow.results.books.isEmpty {
                section("Books") {
                    ForEach(Array(flow.results.books.enumerated()), id: \.offset) { _, book in
                        row {
                            flow.pick(book)
                        } label: {
                            HStack(spacing: 10) {
                                RemoteCoverView(url: book.coverURL)
                                VStack(alignment: .leading) {
                                    Text(book.title)
                                    Text([book.author.isEmpty ? nil : book.author, book.year.map(String.init),
                                          book.pageCount.map { "\($0) pages" }]
                                        .compactMap { $0 }.joined(separator: " · "))
                                        .font(.caption).foregroundStyle(Color.rememberSecondaryText)
                                    // A comic trade GCD knows: what's in it.
                                    if let collects = book.collects {
                                        Text(collects)
                                            .font(.caption).foregroundStyle(Color.rememberSecondaryText)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.rememberSidebar, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.rememberTab, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("searchResults")
    }

    private func section(_ title: String, @ViewBuilder _ rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            rows()
        }
    }

    private func row(action: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
        Button(action: action) {
            label().frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct ManualForm: View {
    let flow: AddBookFlow
    @State private var isSeries = false
    @State private var title = ""
    @State private var author = ""
    @State private var pages = ""
    @State private var publisher = ""

    var body: some View {
        Form {
            Picker("", selection: $isSeries) {
                Text("Book").tag(false)
                Text("Series").tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            TextField(isSeries ? "Series name" : "Title", text: $title).accessibilityIdentifier("titleField")
            if isSeries {
                TextField("Publisher", text: $publisher)
            } else {
                TextField("Author", text: $author)
                TextField("Pages", text: $pages).accessibilityIdentifier("pagesField")
            }
            HStack {
                Button("Back") { flow.back() }
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear {
            title = flow.manualDraft.title
            author = flow.manualDraft.author
            pages = flow.manualDraft.pageCount.map(String.init) ?? ""
        }
    }

    private func save() {
        if isSeries {
            let trimmed = publisher.trimmingCharacters(in: .whitespaces)
            flow.submitManualSeries(name: title, publisher: trimmed.isEmpty ? nil : trimmed)
        } else {
            flow.submitManual(title: title, author: author, pageCount: Int(pages.trimmingCharacters(in: .whitespaces)))
        }
    }
}

private struct DuplicateView: View {
    let flow: AddBookFlow
    let match: DuplicateMatch
    let pick: AddBookFlow.Pick

    private var isBookPick: Bool {
        if case .book = pick { return true }
        return false
    }

    private var isIssuePick: Bool {
        if case .issue = pick { return true }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(message)
            HStack { buttons }
        }
    }

    private var message: String {
        let book = match.book
        switch match {
        case .current: return "Already reading this"
        case .possible:
            return book.author.isEmpty ? "Possible duplicate: \(book.displayTitle)"
                : "Possible duplicate: \(book.title) by \(book.author)"
        case .finished:
            let reading = book.latestReading
            if book.isSeries, reading?.endedReasonValue == .stopped {
                let label = reading.flatMap { book.currentStop(in: $0)?.label }
                return label.map { "You stopped this at #\($0)" } ?? "You stopped this"
            }
            let date = reading?.endedAt?.shortDay ?? ""
            return isBookPick ? "You finished this on \(date). Read again?" : "You finished this on \(date)"
        }
    }

    @ViewBuilder private var buttons: some View {
        switch match {
        case .current:
            if isIssuePick { Button("Log this issue") { flow.logIssue() }.keyboardShortcut(.defaultAction) }
            Button("Open it") { flow.openExisting() }
            Button(isBookPick ? "Back to results" : "Back") { flow.back() }
        case .finished:
            if isBookPick {
                Button("Yes") { flow.readAgain() }.keyboardShortcut(.defaultAction)
                Button("No") { flow.back() }
            } else {
                Button("Resume") { flow.resumeExisting() }.keyboardShortcut(.defaultAction)
                Button("Open it") { flow.openExisting() }
                Button("Back") { flow.back() }
            }
        case .possible:
            Button("Add anyway") { Task { await flow.addAnyway() } }
            Button("Open existing") { flow.openExisting() }
            Button("Back") { flow.back() }
        }
    }
}

private struct UnitStep: View {
    let flow: AddBookFlow
    @State private var unit: ProgressUnit = .page
    @State private var chapters = ""
    @State private var isComic = false

    var body: some View {
        Form {
            Picker("Track by", selection: $unit) {
                Text("Pages").tag(ProgressUnit.page)
                Text("Chapters").tag(ProgressUnit.chapter)
            }
            .pickerStyle(.segmented)
            if unit == .chapter {
                TextField("How many chapters? (optional)", text: $chapters)
            }
            Toggle("Comic (collected edition)", isOn: $isComic)
            HStack {
                Button("Back") { flow.back() }
                Button("Add") {
                    let count = unit == .chapter ? Int(chapters.trimmingCharacters(in: .whitespaces)) : nil
                    Task { await flow.chooseUnit(unit, chapterCount: count, isComic: isComic) }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        // A trade GCD found starts with "Comic (collected edition)" on.
        .onAppear {
            if case .chooseUnit(let candidate) = flow.state { isComic = candidate.isComic }
        }
    }
}
