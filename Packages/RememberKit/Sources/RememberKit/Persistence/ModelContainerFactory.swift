import Foundation
import SwiftData

public enum ModelContainerFactory {
    /// `~/Library/Application Support/Remember/Remember.store`. Set explicitly,
    /// because a non-sandboxed app would otherwise share `default.store`.
    public static let storeURL: URL = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Remember", isDirectory: true)
        .appendingPathComponent("Remember.store")

    /// Opens the store. It never deletes or replaces an existing store; a
    /// failure is thrown to the caller.
    public static func make(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: RememberSchemaV1.self)
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else {
            try FileManager.default.createDirectory(
                at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, migrationPlan: RememberMigrationPlan.self,
                                  configurations: [configuration])
    }
}
