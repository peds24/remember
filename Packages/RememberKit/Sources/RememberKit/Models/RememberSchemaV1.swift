import Foundation
import SwiftData

/// Version 1 of the data model. Every model follows SwiftData's CloudKit rules
/// (no unique attributes, a default on every attribute, optional relationships
/// with inverses), so iCloud sync can be turned on later without reshaping data.
public enum RememberSchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version { .init(1, 0, 0) }
    public static var models: [any PersistentModel.Type] { [Book.self, Reading.self, Entry.self] }

    @Model
    public final class Book {
        public var id: UUID = UUID()
        public var title: String = ""
        public var author: String = ""
        public var isbn: String?
        public var pageCount: Int?
        public var chapterCount: Int?
        public var progressUnit: String = "page"
        @Attribute(.externalStorage) public var coverImage: Data?
        public var source: String = "manual"
        public var sourceID: String?
        public var addedAt: Date = Date.now
        @Relationship(deleteRule: .cascade, inverse: \Reading.book)
        public var readings: [Reading]? = []

        public init(title: String = "", author: String = "") {
            self.title = title
            self.author = author
        }
    }

    /// One time through a book: the first read, then each reread.
    @Model
    public final class Reading {
        public var id: UUID = UUID()
        public var book: Book?
        public var startedAt: Date = Date.now
        public var endedAt: Date?
        public var endedReason: String?
        public var rating: Int?
        @Relationship(deleteRule: .cascade, inverse: \Entry.reading)
        public var entries: [Entry]? = []

        public init(startedAt: Date = .now) {
            self.startedAt = startedAt
        }
    }

    @Model
    public final class Entry {
        public var id: UUID = UUID()
        public var reading: Reading?
        public var createdAt: Date = Date.now
        public var body: String = ""
        public var kind: String = "session"
        public var progressUnit: String?
        public var progressValue: Int?

        public init(kind: EntryKind = .session) {
            self.kind = kind.rawString
        }
    }
}

public typealias Book = RememberSchemaV1.Book
public typealias Reading = RememberSchemaV1.Reading
public typealias Entry = RememberSchemaV1.Entry

public enum RememberMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [RememberSchemaV1.self] }
    public static var stages: [MigrationStage] { [] }
}
