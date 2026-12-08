import Foundation
import SwiftData
import Testing
@testable import RememberKit

/// The command bar's rows and what Return does (entry 44, comics C26).
@MainActor
@Suite struct CommandSuggestionsTests {
    let container: ModelContainer
    let library: Library
    let dune: Book
    let finished: Book

    init() throws {
        container = try ModelContainerFactory.make(inMemory: true)
        library = Library(context: container.mainContext)
        dune = try library.addBook(.manual(title: "Dune", author: "Frank Herbert", pageCount: 600),
                                   unit: .page, chapterCount: nil, cover: nil)
        finished = try library.addBook(.manual(title: "Dune Messiah", author: "Frank Herbert", pageCount: 300),
                                       unit: .page, chapterCount: nil, cover: nil)
        try library.finish(finished)
    }

    private func rows(_ text: String) throws -> [CommandRow] {
        CommandSuggestions.rows(for: CommandParser.parse(text), in: try library.allBooks())
    }

    private func titles(_ rows: [CommandRow]) -> [String] {
        rows.compactMap {
            switch $0 {
            case .book(let book): book.title
            case .mark(let match): match.book.title
            default: nil
            }
        }
    }

    /// With nothing being read, an empty bar lists every command. (With
    /// current reads it lists those instead; see "The empty bar".)
    @Test func emptyTextSuggestsEveryVerb() throws {
        try library.finish(dune)
        let verbs = try rows("").compactMap { if case .verb(let verb) = $0 { verb } else { nil } }
        #expect(verbs == CommandVerb.allCases)
    }

    @Test func anUnknownWordHasNoRows() throws {
        #expect(try rows("xyz dune").isEmpty)
    }

    @Test func writeAndFinishMatchCurrentReads() throws {
        #expect(titles(try rows("w dune")) == ["Dune"])
        #expect(titles(try rows("finish dune")) == ["Dune"])
    }

    @Test func rememberMatchesFinishedBooksToo() throws {
        #expect(Set(titles(try rows("r dune"))) == ["Dune", "Dune Messiah"])
    }

    @Test func writeWithAnEmptyQuerySuggestsBooks() throws {
        #expect(titles(try rows("write")) == ["Dune"])
    }

    @Test func addHasNoRows() throws {
        #expect(try rows("add dune").isEmpty)
    }

    @Test func markRowsCarryTheLocation() throws {
        guard case .mark(let match)? = try rows("mark dune 142").first else {
            Issue.record("expected a mark row"); return
        }
        #expect(match.book.id == dune.id)
        #expect(match.location == "142")
    }

    @Test func noMatchRowsOfferAdd() throws {
        let write = try rows("write gideon")
        #expect(write.count == 1)
        #expect(write.first?.text == "No current read matches 'gideon'")
        #expect(try rows("mark gideon").first?.text == "No current read matches 'gideon'")
        #expect(try rows("remember gideon").first?.text == "No book matches 'gideon'")
    }

    @Test func anEmptyQueryWithNothingToMatchHasNoRows() throws {
        try library.finish(dune)
        #expect(try rows("write").isEmpty)
    }

    // MARK: Return

    private func choice(_ text: String) throws -> CommandChoice {
        let command = CommandParser.parse(text)
        let rows = CommandSuggestions.rows(for: command, in: try library.allBooks())
        return CommandSuggestions.choice(for: command, row: rows.first)
    }

    @Test func returnFillsInAVerb() throws {
        try library.finish(dune)
        #expect(try choice("") == .fill(.add))
        #expect(try choice("re").isRun(.remember))
    }

    @Test func returnDoesNothingForEmptyFinishOrAdd() throws {
        #expect(try choice("finish") == .nothing)
        #expect(try choice("add") == .nothing)
        #expect(try choice("add  ") == .nothing)
        #expect(try choice("xyz") == .nothing)
    }

    @Test func returnAddsWithAQuery() throws {
        #expect(try choice("add dune") == .add("dune"))
        #expect(try choice("write gideon") == .add("gideon"))
    }

    @Test func returnRunsTheHighlightedBook() throws {
        guard case .run(.mark, let book, let location) = try choice("mark dune 142") else {
            Issue.record("expected run"); return
        }
        #expect(book.id == dune.id)
        #expect(location == "142")
    }
    // MARK: The empty bar: where I left off

    private func currentTitles(_ rows: [CommandRow]) -> [String] {
        rows.compactMap { if case .current(let book) = $0 { book.title } else { nil } }
    }

    @Test func theEmptyBarListsCurrentReads() throws {
        let neuro = try library.addBook(.manual(title: "Neuromancer", author: "", pageCount: 271),
                                        unit: .page, chapterCount: nil, cover: nil)
        let entry = try library.startEntry(for: neuro)
        entry.createdAt = .now.addingTimeInterval(60)
        #expect(currentTitles(try rows("")) == ["Neuromancer", "Dune"])
    }

    @Test func theEmptyBarListsOnlyCurrentReads() throws {
        #expect(currentTitles(try rows("")) == ["Dune"])
    }

    @Test func theEmptyBarWithNothingReadListsCommands() throws {
        try library.finish(dune)
        let found = try rows("")
        #expect(currentTitles(found).isEmpty)
        #expect(found.contains { if case .verb = $0 { true } else { false } })
    }

    /// Typing anything is today's behavior: "w" is already write, so books.
    @Test func typingGivesTodaysRows() throws {
        let found = try rows("w")
        #expect(currentTitles(found).isEmpty)
        guard case .book(let book)? = found.first else { Issue.record("expected a book, got \(found)"); return }
        #expect(book.title == "Dune")
    }

    @Test func returnOnACurrentRowRemembers() {
        let choice = CommandSuggestions.choice(for: CommandParser.parse(""), row: .current(dune))
        #expect(choice == .run(.remember, dune, location: nil))
    }

    /// Rows are worked out from the text on every redraw, so clearing the
    /// field (or leaving only spaces) shows the list again.
    @Test func clearingTheFieldBringsTheListBack() throws {
        #expect(CommandParser.parse("   ").isBlank)
        #expect(currentTitles(try rows("")) == ["Dune"])
    }

}

extension CommandChoice {
    func isRun(_ verb: CommandVerb) -> Bool {
        if case .run(verb, _, _) = self { return true }
        return false
    }

}
