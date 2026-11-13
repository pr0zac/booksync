import Foundation

public struct AlignmentEvaluation: Codable, Equatable, Sendable {
    public let mainNarrationAnchors: Int
    public let trustedMainNarration: Int
    public let correctTrusted: Int
    public let trustedMainNarrationTimedUnit: Int
    public let trustedMainNarrationContinuity: Int
    public let correctTrustedTimedUnit: Int
    public let correctTrustedContinuity: Int
    public let unmatched: Int
    public let wrongSentence: Int
    public let trustedWithinTwoSeconds: Int
    public let falseAudioOnly: Int
    public let falseAudioOnlyTimedUnit: Int
    public let falseAudioOnlyContinuity: Int
    public let falseTextOnly: Int
    public let trustedGapOverlapSeconds: Double
    public let timedUnitGapOverlapSeconds: Double
    public let continuityGapOverlapSeconds: Double
    public let medianCorrectStartError: Double?
    public let p95CorrectStartError: Double?
    public let eligibleHeldOutLabels: Bool
    public var correctSentenceCoverage: Double { mainNarrationAnchors > 0 ? Double(correctTrusted) / Double(mainNarrationAnchors) : 0 }
    public var trustedTimingSuccess: Double { trustedMainNarration > 0 ? Double(trustedWithinTwoSeconds) / Double(trustedMainNarration) : 0 }
    public var meetsNumericalTargets: Bool { correctSentenceCoverage >= 0.95 && trustedTimingSuccess >= 0.95 }
}

public enum AlignmentEvaluator {
    public static func evaluate(map: AlignmentMap, labels: EvaluationLabelSet) throws -> AlignmentEvaluation {
        let p = map.provenance
        guard labels.bookSHA256 == p.bookSHA256, labels.audioSHA256 == p.audioSHA256,
              labels.sourceIndexSignature == p.sourceIndexSignature, labels.audioDuration == p.audioDuration else { throw AlignmentError.incompatibleArtifacts }
        let source = Set(map.sentences.map(\.sentenceID) + map.unmatchedSentenceIDs)
        var main = 0, trusted = 0, correct = 0, unmatched = 0, wrong = 0, within = 0, extraAudio = 0, extraText = 0
        var trustedTimed = 0, trustedContinuity = 0, correctTimed = 0, correctContinuity = 0, extraTimed = 0, extraContinuity = 0
        var errors: [Double] = []
        for anchor in labels.anchors {
            try Task.checkCancellation()
            if let id = anchor.sentenceID, !source.contains(id) { throw AlignmentError.invalidInput }
            switch anchor.role {
            case .mainNarration:
                main += 1
                guard let span = map.span(at:anchor.sampleTime!) else { unmatched += 1; continue }
                let id = span.sentenceID
                trusted += 1
                if span.kind == .timedUnit { trustedTimed += 1 } else { trustedContinuity += 1 }
                guard id == anchor.sentenceID else { wrong += 1; continue }
                correct += 1
                if span.kind == .timedUnit { correctTimed += 1 } else { correctContinuity += 1 }
                let error = abs(map.time(for:id)! - anchor.sentenceStart!)
                errors.append(error)
                if error <= 2 { within += 1 }
            case .audioOnly:
                if let span = map.span(at:anchor.sampleTime!) {
                    extraAudio += 1
                    if span.kind == .timedUnit { extraTimed += 1 } else { extraContinuity += 1 }
                }
            case .textOnly:
                if map.time(for:anchor.sentenceID!) != nil { extraText += 1 }
            }
        }
        errors.sort()
        var spanIndex = 0, gapIndex = 0, gapOverlap = 0.0, timedGapOverlap = 0.0, continuityGapOverlap = 0.0
        while spanIndex < map.spans.count && gapIndex < labels.gaps.count {
            try Task.checkCancellation()
            let span = map.spans[spanIndex].range, gap = labels.gaps[gapIndex]
            let overlap = max(0,min(span.end,gap.end) - max(span.start,gap.start))
            gapOverlap += overlap
            if map.spans[spanIndex].kind == .timedUnit { timedGapOverlap += overlap } else { continuityGapOverlap += overlap }
            if span.end <= gap.end { spanIndex += 1 } else { gapIndex += 1 }
        }
        let n = errors.count
        let median = n == 0 ? nil : n % 2 == 1 ? errors[n/2] : (errors[n/2-1] + errors[n/2]) / 2
        let p95 = n == 0 ? nil : errors[Int(ceil(Double(n) * 0.95))-1]
        return AlignmentEvaluation(mainNarrationAnchors:main,trustedMainNarration:trusted,correctTrusted:correct,
            trustedMainNarrationTimedUnit:trustedTimed,trustedMainNarrationContinuity:trustedContinuity,
            correctTrustedTimedUnit:correctTimed,correctTrustedContinuity:correctContinuity,
            unmatched:unmatched,wrongSentence:wrong,trustedWithinTwoSeconds:within,falseAudioOnly:extraAudio,
            falseAudioOnlyTimedUnit:extraTimed,falseAudioOnlyContinuity:extraContinuity,falseTextOnly:extraText,
            trustedGapOverlapSeconds:gapOverlap,timedUnitGapOverlapSeconds:timedGapOverlap,continuityGapOverlapSeconds:continuityGapOverlap,
            medianCorrectStartError:median,p95CorrectStartError:p95,eligibleHeldOutLabels:labels.eligibleForHeldOutGate)
    }
}
