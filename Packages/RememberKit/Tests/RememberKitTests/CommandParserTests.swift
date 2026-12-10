import Testing
@testable import RememberKit

@Suite struct CommandParserTests {
    @Test func prefixPicksTheVerb() {
        let parsed = CommandParser.parse("w hail")
        #expect(parsed.verb == .write)
        #expect(parsed.query == "hail")
    }

    @Test func caseAndSpacing() {
        let parsed = CommandParser.parse("REMEMBER  the  hobbit ")
        #expect(parsed.verb == .remember)
        #expect(parsed.query == "the  hobbit")
    }

    @Test func emptyTextOffersEveryVerb() {
        let parsed = CommandParser.parse("")
        #expect(parsed.verb == nil)
        #expect(parsed.verbCandidates == [.add, .write, .remember, .finish, .mark])
    }

    @Test func unknownWordHasNoCandidates() {
        let parsed = CommandParser.parse("x foo")
        #expect(parsed.verb == nil)
        #expect(parsed.verbCandidates.isEmpty)
    }

    @Test func verbWithNoQuery() {
        let parsed = CommandParser.parse("fin")
        #expect(parsed.verb == .finish)
        #expect(parsed.query == "")
    }

    @Test func mIsMark() {
        #expect(CommandParser.parse("m").verb == .mark)
    }

    @Test func markKeepsTheWholeRest() {
        let parsed = CommandParser.parse("mark absolute batman #annual 1")
        #expect(parsed.verb == .mark)
        #expect(parsed.query == "absolute batman #annual 1")
    }
}

/// Which characters the bar colors as the command.
@Suite struct CommandWordRangeTests {
    private func word(_ text: String) -> String? {
        CommandParser.verbRange(in: text).map { String(text[$0]) }
    }

    @Test func aRecognizedVerbIsColored() {
        #expect(word("add project hail mary") == "add")
        #expect(word("  Write dune") == "Write")
        #expect(word("w") == "w")
    }

    @Test func anAmbiguousOrUnknownWordIsNot() {
        #expect(word("") == nil)
        #expect(word("xyz dune") == nil)
        #expect(word("project hail mary") == nil)
    }

    @Test func blankIsBlank() {
        #expect(CommandParser.parse("").isBlank)
        #expect(CommandParser.parse("   ").isBlank)
        #expect(!CommandParser.parse("w").isBlank)
    }
}
