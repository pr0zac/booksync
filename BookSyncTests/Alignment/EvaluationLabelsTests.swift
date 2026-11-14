import BookSyncCore
import Foundation
import Testing
@testable import BookSyncAlignment

struct EvaluationLabelsTests {
    @Test("Source-v1 labels require an explicit historical decoding context")
    func legacySourceContext() throws {
        #if SWIFT_PACKAGE
        let url = try #require(Bundle.module.url(forResource: "synthetic-labels", withExtension: "json", subdirectory: "Fixtures"))
        #else
        let url = try #require(Bundle(for: AlignmentFixtureBundle.self).url(forResource: "synthetic-labels", withExtension: "json"))
        #endif
        var value = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        value["sourceIndexVersion"] = 1
        let data = try JSONSerialization.data(withJSONObject: value)
        #expect(throws: AlignmentError.incompatibleArtifacts) { try JSONDecoder().decode(EvaluationLabelSet.self, from: data) }
        let historical = JSONDecoder()
        historical.userInfo[CodingUserInfoKey(rawValue: "booksync.allowLegacySourceIndex")!] = true
        #expect(try historical.decode(EvaluationLabelSet.self, from: data).sourceIndexVersion == 1)
        value["schema"] = 1
        #expect(throws: AlignmentError.incompatibleArtifacts) {
            try historical.decode(EvaluationLabelSet.self, from: JSONSerialization.data(withJSONObject: value))
        }
    }
    private func anchor(_ i: Int, role: AnchorRole = .mainNarration) throws -> EvaluationAnchor {
        let time = Double(i + 1) * 1000 / 61
        let stratum: AnchorStratum = time < 150 ? .beginning : time > 850 ? .end : (350...650).contains(time) ? .middle : .chapterBoundary
        return try EvaluationAnchor(id: "a\(i)", role: role, stratum: stratum, sampleTime: role == .textOnly ? nil : time,
                                    sentenceID: role == .audioOnly ? nil : "s\(i)", sentenceStart: role == .mainNarration ? time - 0.2 : nil)
    }
    private func labels(_ anchors: [EvaluationAnchor], split: EvaluationSplit = .heldOut,
                        method: AnnotationMethod = .humanListening) throws -> EvaluationLabelSet {
        try EvaluationLabelSet(pairID: "fixture", bookSHA256: String(repeating: "a", count: 64), audioSHA256: String(repeating: "b", count: 64),
                               sourceIndexSignature: "test-index-v1", audioDuration: 1000, split: split, method: method, anchors: anchors)
    }
    @Test("Main-narration truth requires source identity and independent finite timing")
    func invalidAnchor() {
        #expect(throws: AlignmentError.invalidInput) {
            try EvaluationAnchor(id: "x", role: .mainNarration, stratum: .beginning, sampleTime: 1, sentenceID: nil, sentenceStart: 0)
        }
        #expect(throws: AlignmentError.invalidInput) {
            try EvaluationAnchor(id: "x", role: .mainNarration, stratum: .beginning, sampleTime: 1, sentenceID: "s", sentenceStart: .nan)
        }
        #expect(throws: AlignmentError.invalidInput) {
            try EvaluationAnchor(id: "x", role: .audioOnly, stratum: .beginning, sampleTime: 1, sentenceID: "s", sentenceStart: nil)
        }
    }
    @Test("JSON loading validates fingerprints rather than accepting incompatible labels")
    func decoding() throws {
        let original = try labels([anchor(0), anchor(1, role: .audioOnly), anchor(2, role: .textOnly)])
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(EvaluationLabelSet.self, from: data) == original)
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["bookSHA256"] = "different"
        let damaged = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(EvaluationLabelSet.self, from: damaged) }
    }
    @Test("Labels without an index signature cannot be applied to an OS-dependent sentence index")
    func indexSignature() throws {
        let data = try JSONEncoder().encode(labels([anchor(0)]))
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["sourceIndexSignature"] = ""
        let damaged = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(EvaluationLabelSet.self, from: damaged) }
    }
    @Test("Human label imports require the fixed-moment confirmation protocol")
    func annotationProtocol() throws {
        let data = try JSONEncoder().encode(labels([anchor(0)]))
        var object = try #require(JSONSerialization.jsonObject(with:data) as? [String:Any])
        object["annotationProtocol"] = "legacy-context"
        let old = try JSONSerialization.data(withJSONObject:object)
        #expect(throws:AlignmentError.incompatibleArtifacts) { try JSONDecoder().decode(EvaluationLabelSet.self,from:old) }
    }
    @Test("Held-out eligibility needs sixty distinct human-labelled source sentences spread across the recording")
    func gate() throws {
        let samples = try (0..<60).map { try anchor($0) }
        #expect(try labels(samples).eligibleForHeldOutGate)
        #expect(try !labels(Array(samples.prefix(59))).eligibleForHeldOutGate)
        #expect(try !labels(samples, method: .synthetic).eligibleForHeldOutGate)
        #expect(try !labels(samples, split: .development).eligibleForHeldOutGate)
    }
    @Test("Threshold-tuning data cannot reuse a held-out source sentence")
    func contamination() throws {
        let held = try labels([anchor(0)])
        let reused = try labels([anchor(0)], split: .development)
        #expect(throws: AlignmentError.invalidInput) { try held.requireDisjointDevelopment(reused) }
        try held.requireDisjointDevelopment(labels([anchor(1)], split: .development))
    }
    @Test("Duplicate labels and contradictory main-narration gaps are rejected")
    func contradictions() throws {
        let a = try anchor(0)
        #expect(throws: AlignmentError.invalidInput) { try labels([a, a]) }
        #expect(throws: AlignmentError.invalidInput) {
            try EvaluationLabelSet(pairID: "fixture", bookSHA256: String(repeating: "a", count: 64), audioSHA256: String(repeating: "b", count: 64),
                                   sourceIndexSignature: "test-index-v1", audioDuration: 1000, split: .heldOut, method: .humanListening, anchors: [a],
                                   gaps: [AudioTimeRange(start: 0, end: 100)])
        }
    }
    @Test("The shipped format example is explicitly synthetic and cannot satisfy the real-data gate")
    func example() throws {
        #if SWIFT_PACKAGE
        let url = try #require(Bundle.module.url(forResource: "synthetic-labels", withExtension: "json", subdirectory: "Fixtures"))
        #else
        let url = try #require(Bundle(for: AlignmentFixtureBundle.self).url(forResource: "synthetic-labels", withExtension: "json"))
        #endif
        let labels = try JSONDecoder().decode(EvaluationLabelSet.self, from: Data(contentsOf: url))
        #expect(labels.method == .synthetic)
        #expect(!labels.eligibleForHeldOutGate)
        #expect(labels.anchors.filter { $0.role == .mainNarration }.count == 1)
        #expect(labels.gaps == [try AudioTimeRange(start: 8, end: 12)])
    }

}

private final class AlignmentFixtureBundle {}
