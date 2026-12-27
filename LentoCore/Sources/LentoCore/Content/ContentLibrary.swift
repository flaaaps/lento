import Foundation

public enum ContentError: Error, Equatable, Sendable {
    case unreadable(file: String, reason: String)
    case unsupportedSchema(file: String, version: Int)
    case noUsableProtocols
}

/// A problem that made the loader drop one entry instead of failing the whole library.
public struct ContentIssue: Hashable, Sendable {
    public var entry: String
    public var problem: String
}

/// Everything reviewed that ships with the app. Entries that fail validation never reach the interface.
public struct ContentLibrary: Sendable {
    public static let supportedSchema = 1

    public let protocols: [BreathworkProtocol]
    public let sources: [EvidenceSource]
    public let articles: [LearnArticle]
    public let safety: SafetyPolicy
    public let rules: RecommendationRules
    public let contentVersion: String
    public let issues: [ContentIssue]

    public subscript(protocolID id: String) -> BreathworkProtocol? { protocols.first { $0.id == id } }
    public subscript(sourceID id: String) -> EvidenceSource? { sources.first { $0.id == id } }

    /// Whether every shipped entry has been signed off by a qualified expert.
    public var isClearedForPublicRelease: Bool {
        let required = safety.publicReleaseReviewStatus
        return issues.isEmpty
            && safety.reviewStatus >= required
            && protocols.allSatisfy { $0.review.status >= required }
            && articles.allSatisfy { $0.reviewStatus >= required }
            && sources.allSatisfy { $0.reviewStatus >= required }
    }

    // MARK: Loading

    /// Loads the library. `read` returns the bytes of a content file such as "protocols.json".
    public static func load(read: (String) throws -> Data) throws -> ContentLibrary {
        let safety: SafetyPolicy = try document("safety-policy.json", read: read)
        let rules: RecommendationRules = try document("recommendation-rules.json", read: read)
        let evidence: EvidenceFile = try document("evidence.json", read: read)
        let protocolFile: ProtocolFile = try document("protocols.json", read: read)
        let articleFile: ArticleFile = try document("articles.json", read: read)

        var issues = evidence.sources.issues + protocolFile.protocols.issues + articleFile.articles.issues
        let sources = evidence.sources.values
        let sourceIDs = Set(sources.map(\.id))

        var seen: Set<String> = []
        let protocols = protocolFile.protocols.values.filter { item in
            var problems = Self.problems(in: item, safety: safety, sourceIDs: sourceIDs)
            if !seen.insert(item.id).inserted { problems.append("duplicate id") }
            issues += problems.map { ContentIssue(entry: item.id, problem: $0) }
            return problems.isEmpty
        }
        guard !protocols.isEmpty else { throw ContentError.noUsableProtocols }

        let articles = articleFile.articles.values.filter { article in
            let missing = article.sources.filter { !sourceIDs.contains($0) }
            let complete = article.title.isComplete && article.lead.isComplete && article.body.allSatisfy(\.isComplete)
            if !missing.isEmpty { issues.append(ContentIssue(entry: article.id, problem: "unknown sources: \(missing.joined(separator: ", "))")) }
            if !complete { issues.append(ContentIssue(entry: article.id, problem: "missing translation")) }
            return missing.isEmpty && complete && article.reviewStatus >= safety.minimumReviewStatus
        }

        return ContentLibrary(
            protocols: protocols, sources: sources, articles: articles, safety: safety, rules: rules,
            contentVersion: protocolFile.contentVersion, issues: issues
        )
    }

    public static func load(directory: URL) throws -> ContentLibrary {
        try load { try Data(contentsOf: directory.appendingPathComponent($0)) }
    }

    /// Structural and safety checks for one protocol. An empty result means it may be offered.
    static func problems(in item: BreathworkProtocol, safety: SafetyPolicy, sourceIDs: Set<String>) -> [String] {
        var problems: [String] = []
        if item.paces.isEmpty { return ["no paces"] }
        if !item.paces.contains(where: { $0.id == item.defaultPace }) { problems.append("default pace missing") }
        if item.categories.isEmpty { problems.append("no category") }
        if item.review.status < safety.minimumReviewStatus { problems.append("not reviewed") }
        if item.science.references.isEmpty { problems.append("no evidence reference") }
        for reference in item.science.references where !sourceIDs.contains(reference.source) {
            problems.append("unknown source \(reference.source)")
        }
        for pace in item.paces {
            if pace.phases.isEmpty || pace.phases.contains(where: { $0.seconds <= 0 || !$0.seconds.isFinite }) {
                problems.append("invalid phase duration in \(pace.id)")
                continue
            }
            for violation in safety.violations(pace: pace) { problems.append("\(pace.id): \(violation)") }
        }
        let durations = item.durations
        if durations.customMin < 1 || durations.customMax > safety.limits.maxSessionMinutes || durations.customMin > durations.customMax {
            problems.append("invalid duration range")
        }
        if durations.options.isEmpty || !durations.options.allSatisfy(durations.allows) || !durations.options.contains(durations.default) {
            problems.append("invalid duration options")
        }
        if item.intents.contains(where: { BreathCategory(rawValue: $0.key) == nil || !(0...1).contains($0.value) }) {
            problems.append("invalid suitability")
        }
        let science = item.science
        let texts = [item.name, item.summary, item.intention, science.rationale, science.studied, science.confidence, science.limits]
            + item.howTo + item.paces.map(\.name) + item.paces.flatMap { $0.phases.compactMap(\.cue) } + science.references.map(\.relation)
        if !texts.allSatisfy(\.isComplete) { problems.append("missing translation") }
        return problems
    }

    private static func document<T: Decodable>(_ file: String, read: (String) throws -> Data) throws -> T {
        do {
            let data = try read(file)
            let header = try JSONDecoder().decode(SchemaHeader.self, from: data)
            guard header.schemaVersion == supportedSchema else {
                throw ContentError.unsupportedSchema(file: file, version: header.schemaVersion)
            }
            return try JSONDecoder().decode(T.self, from: data)
        } catch let error as ContentError {
            throw error
        } catch {
            throw ContentError.unreadable(file: file, reason: String(describing: error))
        }
    }

    private struct SchemaHeader: Decodable { var schemaVersion: Int }
    private struct ProtocolFile: Decodable { var contentVersion: String; var protocols: LossyArray<BreathworkProtocol> }
    private struct EvidenceFile: Decodable { var sources: LossyArray<EvidenceSource> }
    private struct ArticleFile: Decodable { var articles: LossyArray<LearnArticle> }
}

/// Decodes what it can. A single damaged entry is reported instead of taking the others down.
struct LossyArray<Element: Decodable & Sendable>: Decodable, Sendable {
    var values: [Element] = []
    var issues: [ContentIssue] = []

    private struct Skip: Decodable {}
    private struct Identity: Decodable { var id: String? }

    init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        while !container.isAtEnd {
            let index = container.currentIndex
            let entry = try container.superDecoder()
            do {
                values.append(try Element(from: entry))
            } catch {
                let id = (try? Identity(from: entry))?.id ?? "#\(index)"
                issues.append(ContentIssue(entry: id, problem: "could not be decoded"))
            }
        }
    }
}
