import Testing
@testable import RememberKit

@Suite struct CredentialStoreTests {
    @Test func inMemoryRoundTrips() throws {
        let store = InMemoryCredentialStore()
        #expect(store.get(.metronUsername) == nil)
        try store.set("pedro", for: .metronUsername)
        #expect(store.get(.metronUsername) == "pedro")
    }

    @Test func emptyClears() throws {
        let store = InMemoryCredentialStore([.googleBooksKey: "abc"])
        try store.set("", for: .googleBooksKey)
        #expect(store.get(.googleBooksKey) == nil)
        try store.set("abc", for: .googleBooksKey)
        try store.set(nil, for: .googleBooksKey)
        #expect(store.get(.googleBooksKey) == nil)
    }
}

@Suite struct LookupErrorMessageTests {
    @Test func messagesForUPCAndTitleNote() {
        #expect(LookupError.missingLogin.userMessage(forUPC: true) == "Single issues need a Metron login")
        #expect(LookupError.missingLogin.userMessage(forUPC: false) == "Series results need a Metron login")
        #expect(LookupError.unauthorized.userMessage(forUPC: true) == "Metron didn't accept your login")
        #expect(LookupError.busy.userMessage(forUPC: false) == "Metron is busy, try again in a minute")
        #expect(LookupError.timedOut.userMessage(forUPC: true) == "Couldn't reach Metron")
        #expect(LookupError.network.userMessage(forUPC: false) == "Couldn't reach Metron")
    }
}
