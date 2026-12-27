import Foundation

public struct SessionConfiguration: Codable, Hashable, Sendable {
    public var protocolID: String
    public var paceID: String
    public var minutes: Int
    public var source: SessionSource

    public init(protocolID: String, paceID: String, minutes: Int, source: SessionSource) {
        self.protocolID = protocolID
        self.paceID = paceID
        self.minutes = minutes
        self.source = source
    }
}

/// `lento://session?protocol=long-exhale&minutes=5&pace=light&source=routine`
public struct SessionLink: Hashable, Sendable {
    public static let scheme = "lento"
    public var protocolID: String?
    public var paceID: String?
    public var minutes: Int?
    public var source: SessionSource

    public init(protocolID: String? = nil, paceID: String? = nil, minutes: Int? = nil, source: SessionSource) {
        self.protocolID = protocolID
        self.paceID = paceID
        self.minutes = minutes
        self.source = source
    }

    public init?(url: URL) {
        guard url.scheme == Self.scheme, url.host() == "session",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        func value(_ name: String) -> String? { items.queryItems?.first { $0.name == name }?.value }
        self.init(protocolID: value("protocol"), paceID: value("pace"), minutes: value("minutes").flatMap(Int.init),
                  source: value("source").flatMap(SessionSource.init) ?? .shortcut)
    }

    public var url: URL {
        var components = URLComponents()
        components.scheme = Self.scheme
        components.host = "session"
        components.queryItems = [
            protocolID.map { URLQueryItem(name: "protocol", value: $0) },
            paceID.map { URLQueryItem(name: "pace", value: $0) },
            minutes.map { URLQueryItem(name: "minutes", value: String($0)) },
            URLQueryItem(name: "source", value: source.rawValue),
        ].compactMap { $0 }
        return components.url!
    }
}
