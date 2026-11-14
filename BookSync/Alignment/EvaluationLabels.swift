import BookSyncCore
import Foundation

public enum EvaluationSplit: String, Codable, Sendable { case development, heldOut }
public enum AnnotationMethod: String, Codable, Sendable { case humanListening, synthetic }
public enum AnchorRole: String, Codable, Sendable { case mainNarration, audioOnly, textOnly }
public enum AnchorStratum: String, Codable, Sendable { case beginning, middle, end, chapterBoundary }

public struct EvaluationAnchor: Codable, Equatable, Sendable {
    public let id: String
    public let role: AnchorRole
    public let stratum: AnchorStratum
    public let sampleTime: Double?
    public let sentenceID: String?
    public let sentenceStart: Double?
    public init(id: String, role: AnchorRole, stratum: AnchorStratum, sampleTime: Double?, sentenceID: String?, sentenceStart: Double?) throws {
        guard !id.isEmpty, id.utf8.count <= 256 else { throw AlignmentError.invalidInput }
        if let sampleTime { guard sampleTime.isFinite, sampleTime >= 0 else { throw AlignmentError.invalidInput } }
        if let sentenceID { guard !sentenceID.isEmpty, sentenceID.utf8.count <= 512 else { throw AlignmentError.invalidInput } }
        if let sentenceStart { guard sentenceStart.isFinite, sentenceStart >= 0 else { throw AlignmentError.invalidInput } }
        switch role {
        case .mainNarration:
            guard let sampleTime, let sentenceStart, sentenceID != nil, sentenceStart <= sampleTime else { throw AlignmentError.invalidInput }
        case .audioOnly:
            guard sampleTime != nil, sentenceID == nil, sentenceStart == nil else { throw AlignmentError.invalidInput }
        case .textOnly:
            guard sampleTime == nil, sentenceID != nil, sentenceStart == nil else { throw AlignmentError.invalidInput }
        }
        self.id = id; self.role = role; self.stratum = stratum; self.sampleTime = sampleTime
        self.sentenceID = sentenceID; self.sentenceStart = sentenceStart
    }
    private enum CodingKeys: String, CodingKey { case id, role, stratum, sampleTime, sentenceID, sentenceStart }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(id: c.decode(String.self, forKey: .id), role: c.decode(AnchorRole.self, forKey: .role),
                      stratum: c.decode(AnchorStratum.self, forKey: .stratum), sampleTime: c.decodeIfPresent(Double.self, forKey: .sampleTime),
                      sentenceID: c.decodeIfPresent(String.self, forKey: .sentenceID), sentenceStart: c.decodeIfPresent(Double.self, forKey: .sentenceStart))
    }

}

public struct EvaluationLabelSet: Codable, Equatable, Sendable {
    /// Only migration/history tools may opt into source-v1 accuracy labels.
    /// This never accepts the obsolete cue-based label schema1.
    public static let allowLegacySourceIndex = CodingUserInfoKey(rawValue: "booksync.allowLegacySourceIndex")!
    public let schema: Int
    public let pairID: String
    public let bookSHA256: String
    public let audioSHA256: String
    public let sourceIndexVersion: Int
    public let sourceIndexSignature: String
    public let audioDuration: Double
    public let split: EvaluationSplit
    public let method: AnnotationMethod
    public let annotationProtocol: String
    public let anchors: [EvaluationAnchor]
    public let gaps: [AudioTimeRange]
    public init(pairID: String, bookSHA256: String, audioSHA256: String, sourceIndexSignature: String, audioDuration: Double,
                split: EvaluationSplit, method: AnnotationMethod, anchors: [EvaluationAnchor], gaps: [AudioTimeRange] = [], sourceIndexVersion: Int = 2) throws {
        guard !pairID.isEmpty, pairID.utf8.count <= 256, audioDuration.isFinite, audioDuration > 0,
              Self.fingerprint(bookSHA256), Self.fingerprint(audioSHA256), !anchors.isEmpty,
              !sourceIndexSignature.isEmpty, sourceIndexSignature.utf8.count <= 512 else { throw AlignmentError.invalidInput }
        guard anchors.count <= 10_000, gaps.count <= 10_000 else { throw AlignmentError.resourceLimit }
        var ids = Set<String>(), times = Set<Double>()
        for anchor in anchors {
            guard ids.insert(anchor.id).inserted else { throw AlignmentError.invalidInput }
            if let time = anchor.sampleTime {
                guard time < audioDuration, times.insert(time).inserted else { throw AlignmentError.invalidInput }
                if anchor.role == .mainNarration, gaps.contains(where: { $0.start <= time && time < $0.end }) { throw AlignmentError.invalidInput }
            }
        }
        guard gaps.allSatisfy({ $0.end <= audioDuration }) else { throw AlignmentError.invalidInput }
        guard [1, 2].contains(sourceIndexVersion) else { throw AlignmentError.incompatibleArtifacts }
        schema = 2; self.sourceIndexVersion = sourceIndexVersion
        annotationProtocol = method == .humanListening ? "fixed-moment-v2" : "synthetic"
        self.sourceIndexSignature = sourceIndexSignature
        self.pairID = pairID; self.bookSHA256 = bookSHA256.lowercased(); self.audioSHA256 = audioSHA256.lowercased()
        self.audioDuration = audioDuration; self.split = split; self.method = method; self.anchors = anchors; self.gaps = try TranscriptStitcher.mergedGaps(gaps)
    }
    /// Validates declared sampling metadata; it does not establish human provenance or accuracy.
    public var eligibleForHeldOutGate: Bool {
        let main = anchors.filter { $0.role == .mainNarration }
        return split == .heldOut && method == .humanListening && Set(main.compactMap(\.sentenceID)).count >= 60 &&
            main.contains { $0.stratum == .beginning && $0.sampleTime! <= audioDuration * 0.15 } &&
            main.contains { $0.stratum == .middle && (audioDuration * 0.35...audioDuration * 0.65).contains($0.sampleTime!) } &&
            main.contains { $0.stratum == .end && $0.sampleTime! >= audioDuration * 0.85 } &&
            main.filter { $0.stratum == .chapterBoundary }.count >= 2
    }
    public func requireDisjointDevelopment(_ development: EvaluationLabelSet) throws {
        guard split == .heldOut, development.split == .development else { throw AlignmentError.invalidInput }
        guard bookSHA256 == development.bookSHA256, audioSHA256 == development.audioSHA256,
              audioDuration == development.audioDuration, sourceIndexVersion == development.sourceIndexVersion,
              sourceIndexSignature == development.sourceIndexSignature else { throw AlignmentError.incompatibleArtifacts }
        let source = Set(anchors.compactMap(\.sentenceID)), times = Set(anchors.compactMap(\.sampleTime))
        guard source.isDisjoint(with: development.anchors.compactMap(\.sentenceID)),
              times.isDisjoint(with: development.anchors.compactMap(\.sampleTime)) else { throw AlignmentError.invalidInput }
    }
    private static func fingerprint(_ value: String) -> Bool {
        value.utf8.count == 64 && value.lowercased().utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
    private enum CodingKeys: String, CodingKey { case schema, pairID, bookSHA256, audioSHA256, sourceIndexVersion, sourceIndexSignature, audioDuration, split, method, annotationProtocol, anchors, gaps }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let version = try c.decode(Int.self, forKey: .sourceIndexVersion)
        guard try c.decode(Int.self, forKey: .schema) == 2,
              version == 2 || (version == 1 && decoder.userInfo[Self.allowLegacySourceIndex] as? Bool == true) else { throw AlignmentError.incompatibleArtifacts }
        let method = try c.decode(AnnotationMethod.self,forKey:.method)
        guard try c.decode(String.self,forKey:.annotationProtocol) == (method == .humanListening ? "fixed-moment-v2" : "synthetic") else { throw AlignmentError.incompatibleArtifacts }
        try self.init(pairID: c.decode(String.self, forKey: .pairID), bookSHA256: c.decode(String.self, forKey: .bookSHA256),
                      audioSHA256: c.decode(String.self, forKey: .audioSHA256), sourceIndexSignature: c.decode(String.self, forKey: .sourceIndexSignature), audioDuration: c.decode(Double.self, forKey: .audioDuration),
                      split: c.decode(EvaluationSplit.self, forKey: .split), method: method,
                      anchors: c.decode([EvaluationAnchor].self, forKey: .anchors), gaps: c.decode([AudioTimeRange].self, forKey: .gaps), sourceIndexVersion: version)
    }
}
