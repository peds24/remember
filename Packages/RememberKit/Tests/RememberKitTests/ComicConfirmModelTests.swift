import Foundation
import Testing
@testable import RememberKit

@MainActor
@Suite struct ComicConfirmModelTests {
    static let upc = "761941387413"
    static let addOn = "01411"
    static let full = upc + addOn

    private func model(_ routes: [String: StubHTTPClient.Response], addOn: String? = ComicConfirmModelTests.addOn,
                       credentials: InMemoryCredentialStore = AddBookFlowTests.login) -> (ComicConfirmModel, StubHTTPClient) {
        let stub = StubHTTPClient(routes)
        let lookup = LookupService(openLibrary: OpenLibraryClient(http: stub),
                                   googleBooks: GoogleBooksClient(http: stub),
                                   metron: MetronClient(http: stub, credentials: credentials),
                                   http: stub)
        return (ComicConfirmModel(upc: Self.upc, addOn: addOn, lookup: lookup), stub)
    }

    private var oneIssue: [String: StubHTTPClient.Response] {
        [StubURL.metronUPC(Self.full): .fixture("metron-upc-absolute-batman-1.json"),
         StubURL.metronIssue(152001): .fixture("metron-issue-152001.json")]
    }

    @Test func aFullCodeFindsOneIssue() async {
        let (model, _) = model(oneIssue)
        await model.lookUp()
        guard case .one(let issue) = model.state else { Issue.record("expected .one, got \(model.state)"); return }
        #expect(issue.label == "1")
        #expect(model.query == Self.full)
    }

    @Test func noAddOnLooksUpTheTwelveDigits() async {
        let (model, _) = model([StubURL.metronUPCPrefix(Self.upc): .fixture("metron-upc-prefix-page1.json")], addOn: nil)
        await model.lookUp()
        guard case .several(let issues) = model.state else { Issue.record("expected .several, got \(model.state)"); return }
        #expect(issues.count == 3)
    }

    @Test func aPartialAddOnWaits() async {
        let (model, stub) = model(oneIssue, addOn: "001")
        await model.lookUp()
        #expect(model.state == .needsAddOn)
        #expect(await stub.calls.isEmpty)
    }

    @Test func severalResultsAreListed() async {
        let (model, _) = model([
            StubURL.metronUPC(Self.full): .fixture("metron-upc-12-digit.json"),
            StubURL.metronIssue(152001): .fixture("metron-issue-152001.json"),
            StubURL.metronIssue(152099): .fixture("metron-issue-152099.json"),
        ])
        await model.lookUp()
        guard case .several(let issues) = model.state else { Issue.record("expected .several, got \(model.state)"); return }
        #expect(issues.count == 2)
    }

    @Test func noLoginIsAProblem() async {
        let (model, _) = model(oneIssue, credentials: InMemoryCredentialStore())
        await model.lookUp()
        #expect(model.state == .problem(LookupError.missingLogin.userMessage(forUPC: true)))
    }

    @Test func editingTheAddOnClearsTheMatch() async {
        let (model, _) = model(oneIssue)
        await model.lookUp()
        model.addOn = "0141"
        #expect(model.state == .needsAddOn)
    }

    @Test func noAddOnAndNothingFoundAsksForTheDigits() async {
        let (model, _) = model([StubURL.metronUPCPrefix(Self.upc): .fixture("metron-upc-empty.json")], addOn: nil)
        await model.lookUp()
        #expect(model.state == .problem("Nothing found. Type the 5 digits printed above the small barcode on the right."))
    }

    /// The card's lookup runs in a view task, which SwiftUI cancels when the
    /// card redraws. A cancelled lookup isn't a Metron problem.
    @Test func aCancelledLookupIsNotAProblem() async throws {
        let (model, _) = model([
            StubURL.metronUPC(Self.full): .delayed(.seconds(2), then: .fixture("metron-upc-absolute-batman-1.json")),
            StubURL.metronIssue(152001): .fixture("metron-issue-152001.json"),
        ])
        let task = Task { await model.lookUp() }
        try await Task.sleep(for: .milliseconds(100))
        task.cancel()
        await task.value
        if case .problem(let message) = model.state { Issue.record("a cancel showed: \(message)") }
    }

    /// Two lookups for the same code: only the newest one's result counts.
    @Test func anOlderLookupCantOverwriteANewerOne() async throws {
        let (model, _) = model([
            StubURL.metronUPC(Self.full): .delayed(.milliseconds(300), then: .fixture("metron-upc-absolute-batman-1.json")),
            StubURL.metronIssue(152001): .fixture("metron-issue-152001.json"),
        ])
        let older = Task { await model.lookUp() }
        try await Task.sleep(for: .milliseconds(50))
        older.cancel()
        await model.lookUp()
        await older.value
        guard case .one = model.state else { Issue.record("expected .one, got \(model.state)"); return }
    }
}
