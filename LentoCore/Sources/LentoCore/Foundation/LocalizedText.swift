import Foundation

/// Languages that reviewed content is available in.
public enum ContentLanguage: String, Codable, Sendable, CaseIterable {
    case en, de

    public init(locale: Locale) {
        self = locale.language.languageCode?.identifier == "de" ? .de : .en
    }
}

/// Text that ships with reviewed content. UI strings live in the String Catalog instead.
public struct LocalizedText: Codable, Hashable, Sendable {
    public var en: String
    public var de: String

    public init(en: String, de: String) {
        self.en = en
        self.de = de
    }

    public func text(_ language: ContentLanguage) -> String {
        switch language {
        case .en: en
        case .de: de
        }
    }

    public var isComplete: Bool {
        !en.trimmingCharacters(in: .whitespaces).isEmpty && !de.trimmingCharacters(in: .whitespaces).isEmpty
    }
}
