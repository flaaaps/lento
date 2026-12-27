import Foundation

public struct StoredState: Sendable {
    public var document: UserDocument
    public var sessions: [CompletedSession]
    public var checkIns: [DailyCheckIn]
    public var dismissals: [RecommendationDismissal]
    /// Records that exist but could not be read. Kept in storage and reported, never deleted silently.
    public var unreadable: Int

    public init(document: UserDocument = UserDocument(), sessions: [CompletedSession] = [], checkIns: [DailyCheckIn] = [], dismissals: [RecommendationDismissal] = [], unreadable: Int = 0) {
        self.document = document
        self.sessions = sessions
        self.checkIns = checkIns
        self.dismissals = dismissals
        self.unreadable = unreadable
    }
}

/// The seam for persistence. Sync or another database would be a second implementation of this protocol.
@MainActor
public protocol LentoStore: AnyObject {
    func load() throws -> StoredState
    func save(_ document: UserDocument) throws
    func save(_ session: CompletedSession) throws
    func save(_ checkIn: DailyCheckIn) throws
    func save(_ dismissal: RecommendationDismissal) throws
    func deleteSession(id: UUID) throws
    func deleteEverything() throws
}

@MainActor
public final class InMemoryStore: LentoStore {
    public private(set) var state: StoredState

    public init(_ state: StoredState = StoredState()) { self.state = state }

    public func load() -> StoredState { state }
    public func save(_ document: UserDocument) { state.document = document }
    public func save(_ session: CompletedSession) { Self.upsert(session, in: &state.sessions) }
    public func save(_ checkIn: DailyCheckIn) { Self.upsert(checkIn, in: &state.checkIns) }
    public func save(_ dismissal: RecommendationDismissal) { Self.upsert(dismissal, in: &state.dismissals) }
    public func deleteSession(id: UUID) { state.sessions.removeAll { $0.id == id } }
    public func deleteEverything() { state = StoredState() }

    private static func upsert<T: Identifiable>(_ value: T, in list: inout [T]) {
        if let index = list.firstIndex(where: { $0.id == value.id }) { list[index] = value } else { list.append(value) }
    }
}
