import Foundation

public enum StudyType: String, Codable, Sendable, CaseIterable {
    case metaAnalysis, systematicReview, randomisedTrial, experiment, pilot, review, guidance
}

/// How a source relates to the claim that breathing exercises help.
public enum EvidenceStance: String, Codable, Sendable { case supportive, mixed, critical, context }

public struct EvidenceSource: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var authors: String
    public var year: Int
    public var journal: String
    public var doi: String?
    public var url: URL
    public var studyType: StudyType
    public var participants: Int?
    public var population: LocalizedText
    public var findings: LocalizedText
    public var limitations: LocalizedText
    public var stance: EvidenceStance
    public var lastReviewed: String
    public var reviewStatus: ReviewStatus

    public var shortCitation: String {
        let first = authors.split(separator: ",").first.map(String.init) ?? authors
        let surname = first.split(separator: " ").dropLast(first.contains("(") ? 0 : 1).joined(separator: " ")
        let name = surname.isEmpty ? first : surname
        return authors.contains(",") ? "\(name) et al., \(year)" : "\(name), \(year)"
    }
}

public struct LearnArticle: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var minutes: Int
    public var sources: [String]
    public var lastReviewed: String
    public var reviewStatus: ReviewStatus
    public var title: LocalizedText
    public var lead: LocalizedText
    public var body: [LocalizedText]
}
