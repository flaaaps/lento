import Foundation
import LentoCore
import SwiftData

/// Records are stored as versioned JSON next to the columns needed to find them.
///
/// The JSON is the same contract the export and a later Android app use. The database is only the index around it,
/// which keeps schema changes in one place.
enum LentoSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [StoredRecord.self] }

    @Model
    final class StoredRecord {
        #Index<StoredRecord>([\.kind, \.date])
        @Attribute(.unique) var key: String
        var kind: String
        var date: Date
        var version: Int
        var payload: Data

        init(key: String, kind: String, date: Date, version: Int, payload: Data) {
            self.key = key
            self.kind = kind
            self.date = date
            self.version = version
            self.payload = payload
        }
    }
}

enum LentoMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [LentoSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

typealias StoredRecord = LentoSchemaV1.StoredRecord

final class SwiftDataStore: LentoStore {
    private enum Kind: String { case document, session, checkIn, dismissal }

    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init(inMemory: Bool = false, url: URL? = nil) throws {
        let schema = Schema(versionedSchema: LentoSchemaV1.self)
        let configuration: ModelConfiguration = if inMemory {
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else {
            ModelConfiguration(schema: schema, url: try url ?? Self.defaultURL(), cloudKitDatabase: .none)
        }
        container = try ModelContainer(for: schema, migrationPlan: LentoMigrationPlan.self, configurations: configuration)
        container.mainContext.autosaveEnabled = false
    }

    static func defaultURL() throws -> URL {
        let folder = URL.applicationSupportDirectory.appending(path: "Lento", directoryHint: .isDirectory)
        // Sessions can end while the device is locked, so the file has to stay writable after the first unlock.
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        return folder.appending(path: "lento.store")
    }

    func load() throws -> StoredState {
        var state = StoredState()
        for record in try context.fetch(FetchDescriptor<StoredRecord>(sortBy: [SortDescriptor(\.date)])) {
            do {
                switch Kind(rawValue: record.kind) {
                case .document: state.document = try LentoCoding.document(from: record.payload, version: record.version)
                case .session: state.sessions.append(try decode(record))
                case .checkIn: state.checkIns.append(try decode(record))
                case .dismissal: state.dismissals.append(try decode(record))
                case nil: state.unreadable += 1
                }
            } catch StorageError.newerVersion(let version) where record.kind == Kind.document.rawValue {
                // Starting over with defaults would overwrite settings from a newer version.
                throw StorageError.newerVersion(version)
            } catch {
                state.unreadable += 1
            }
        }
        return state
    }

    func save(_ document: UserDocument) throws { try upsert(document, kind: .document, id: "current", date: .now) }
    func save(_ session: CompletedSession) throws { try upsert(session, kind: .session, id: session.id.uuidString, date: session.startedAt) }
    func save(_ checkIn: DailyCheckIn) throws { try upsert(checkIn, kind: .checkIn, id: checkIn.id.uuidString, date: checkIn.date) }
    func save(_ dismissal: RecommendationDismissal) throws { try upsert(dismissal, kind: .dismissal, id: dismissal.id.uuidString, date: dismissal.date) }

    func deleteSession(id: UUID) throws {
        let key = Self.key(.session, id.uuidString)
        try context.delete(model: StoredRecord.self, where: #Predicate { $0.key == key })
        try context.save()
    }

    func deleteEverything() throws {
        try context.delete(model: StoredRecord.self)
        try context.save()
    }

    private func upsert(_ value: some Encodable, kind: Kind, id: String, date: Date) throws {
        let key = Self.key(kind, id)
        let payload = try LentoCoding.encoder().encode(value)
        var descriptor = FetchDescriptor<StoredRecord>(predicate: #Predicate { $0.key == key })
        descriptor.fetchLimit = 1
        if let existing = try context.fetch(descriptor).first {
            existing.payload = payload
            existing.date = date
            existing.version = LentoCoding.documentVersion
        } else {
            context.insert(StoredRecord(key: key, kind: kind.rawValue, date: date, version: LentoCoding.documentVersion, payload: payload))
        }
        try context.save()
    }

    private func decode<T: Decodable>(_ record: StoredRecord) throws -> T {
        guard record.version <= LentoCoding.documentVersion else { throw StorageError.newerVersion(record.version) }
        return try LentoCoding.decoder().decode(T.self, from: record.payload)
    }

    private static func key(_ kind: Kind, _ id: String) -> String { "\(kind.rawValue):\(id)" }
}
