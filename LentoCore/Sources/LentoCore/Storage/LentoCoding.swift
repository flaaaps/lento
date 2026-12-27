import Foundation

public enum StorageError: Error, Equatable, Sendable {
    /// Written by a newer app version. Refused rather than guessed at, so nothing is lost by overwriting it.
    case newerVersion(Int)
    case unreadable
    case notALentoExport
}

/// JSON as every platform reads and writes it: ISO 8601 dates, sorted keys.
public enum LentoCoding {
    public static let documentVersion = 1

    public static func encoder(pretty: Bool = false) -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes] : [.sortedKeys]
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    /// Decodes `data` on top of `defaults`. Fields that did not exist when the data was written keep their default.
    public static func decode<T: Codable>(_ data: Data, over defaults: T) throws -> T {
        let base = try JSONSerialization.jsonObject(with: encoder().encode(defaults))
        guard let stored = try? JSONSerialization.jsonObject(with: data) else { throw StorageError.unreadable }
        let merged = try JSONSerialization.data(withJSONObject: merge(base, stored))
        do { return try decoder().decode(T.self, from: merged) } catch { throw StorageError.unreadable }
    }

    public static func document(from data: Data, version: Int) throws -> UserDocument {
        guard version <= documentVersion else { throw StorageError.newerVersion(version) }
        return try decode(data, over: UserDocument())
    }

    private static func merge(_ base: Any, _ stored: Any) -> Any {
        guard var result = base as? [String: Any], let stored = stored as? [String: Any] else { return stored }
        for (key, value) in stored { result[key] = result[key].map { merge($0, value) } ?? value }
        return result
    }
}

/// The complete, portable copy of someone's data.
public struct LentoExport: Codable, Hashable, Sendable {
    public static let formatName = "lento.export"

    public var format: String
    public var version: Int
    public var exportedAt: Date
    public var document: UserDocument
    public var sessions: [CompletedSession]
    public var checkIns: [DailyCheckIn]

    public init(exportedAt: Date, document: UserDocument, sessions: [CompletedSession], checkIns: [DailyCheckIn]) {
        format = Self.formatName
        version = LentoCoding.documentVersion
        self.exportedAt = exportedAt
        self.document = document
        self.sessions = sessions
        self.checkIns = checkIns
    }

    public func encoded() throws -> Data { try LentoCoding.encoder(pretty: true).encode(self) }

    public static func decode(_ data: Data) throws -> LentoExport {
        struct Header: Decodable { var format: String; var version: Int }
        guard let header = try? JSONDecoder().decode(Header.self, from: data), header.format == formatName else { throw StorageError.notALentoExport }
        guard header.version <= LentoCoding.documentVersion else { throw StorageError.newerVersion(header.version) }
        return try LentoCoding.decode(data, over: LentoExport(exportedAt: .distantPast, document: UserDocument(), sessions: [], checkIns: []))
    }
}
