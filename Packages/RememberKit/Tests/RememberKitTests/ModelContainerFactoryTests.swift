import Foundation
import SwiftData
import Testing
@testable import RememberKit

/// Debug builds keep their own store next to the real one, so manual checks
/// never touch my notes.
@Suite struct ModelContainerFactoryTests {
    @Test func aNamedStoreSitsNextToTheRealOne() {
        let debug = ModelContainerFactory.storeURL(fileName: "Remember-Debug.store")
        #expect(debug.lastPathComponent == "Remember-Debug.store")
        #expect(debug.deletingLastPathComponent() == ModelContainerFactory.storeURL.deletingLastPathComponent())
    }

    @Test func makeOpensTheStoreAtTheGivenURL() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("Test.store")

        _ = try ModelContainerFactory.make(at: url)
        #expect(FileManager.default.fileExists(atPath: url.path))
    }
}
