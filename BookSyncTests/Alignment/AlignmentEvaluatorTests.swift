import BookSyncCore
import Foundation
import Testing
@testable import BookSyncAlignment

struct AlignmentEvaluatorTests {
    @Test("Reports preserve voice-absence labels and separate original timing from within-sentence continuity")
    func continuityReporting() throws {
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"s1",chapter:"one",words:["one two three four five"])])
        let p=try map().provenance
        let map=try AlignmentMap(provenance:p,index:index,sentences:[SentenceTiming(sentenceID:"s1",start:2,matchedWords:5,totalWords:5)],spans:[
            AudioSentenceSpan(sentenceID:"s1",range:AudioTimeRange(start:2,end:2.2)),
            AudioSentenceSpan(sentenceID:"s1",range:AudioTimeRange(start:2.2,end:2.4),kind:.sentenceContinuity),
            AudioSentenceSpan(sentenceID:"s1",range:AudioTimeRange(start:2.4,end:2.6))])
        let truth=try EvaluationLabelSet(pairID:"synthetic",bookSHA256:p.bookSHA256,audioSHA256:p.audioSHA256,sourceIndexSignature:p.sourceIndexSignature,audioDuration:10,split:.development,method:.synthetic,anchors:[
            EvaluationAnchor(id:"timed",role:.mainNarration,stratum:.beginning,sampleTime:2.1,sentenceID:"s1",sentenceStart:2),
            EvaluationAnchor(id:"continuity",role:.mainNarration,stratum:.beginning,sampleTime:2.3,sentenceID:"s1",sentenceStart:2),
            EvaluationAnchor(id:"quiet",role:.audioOnly,stratum:.beginning,sampleTime:2.35,sentenceID:nil,sentenceStart:nil)],gaps:[AudioTimeRange(start:2.32,end:2.38)])
        let result=try AlignmentEvaluator.evaluate(map:map,labels:truth)
        let report=try #require(JSONSerialization.jsonObject(with:JSONEncoder().encode(result)) as? [String:Any])
        #expect(report["correctTrustedTimedUnit"] as? Int == 1)
        #expect(report["correctTrustedContinuity"] as? Int == 1)
        #expect(report["falseAudioOnlyTimedUnit"] as? Int == 0)
        #expect(report["falseAudioOnlyContinuity"] as? Int == 1)
        #expect(result.falseAudioOnly == 1)
        #expect(result.correctTrusted == 2)
        #expect(result.trustedMainNarrationTimedUnit == 1)
        #expect(result.trustedMainNarrationContinuity == 1)
        #expect(result.timedUnitGapOverlapSeconds == 0)
        #expect(abs(result.continuityGapOverlapSeconds-0.06)<1e-9)
        #expect(truth.anchors.last?.role == .audioOnly)
    }
    private func map() throws -> AlignmentMap {
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"s1",chapter:"one",words:["one two three four five"]),
                                                 AlignmentSentence(id:"s2",chapter:"two",words:["six seven eight nine ten"])])
        let provenance = try AlignmentProvenance(bookSHA256:String(repeating:"a",count:64),audioSHA256:String(repeating:"b",count:64),sourceIndexSignature:"native-test",transcriptionSignature:"test-provider",transcriptIdentity:String(repeating:"d",count:64),audioDuration:10)
        return try AlignmentMap(provenance:provenance,index:index,sentences:[SentenceTiming(sentenceID:"s1",start:2,matchedWords:5,totalWords:5)],spans:[
            AudioSentenceSpan(sentenceID:"s1",range:AudioTimeRange(start:2,end:3)),AudioSentenceSpan(sentenceID:"s1",range:AudioTimeRange(start:7,end:8))])
    }
    private func labels(_ anchors: [EvaluationAnchor], signature:String = "native-test") throws -> EvaluationLabelSet {
        try EvaluationLabelSet(pairID:"synthetic",bookSHA256:String(repeating:"a",count:64),audioSHA256:String(repeating:"b",count:64),
                               sourceIndexSignature:signature,audioDuration:10,split:.development,method:.synthetic,anchors:anchors)
    }
    @Test("Unmatched main narration remains a miss and a wrong trusted sentence fails timing success")
    func denominator() throws {
        let truth = try labels([
            EvaluationAnchor(id:"correct",role:.mainNarration,stratum:.beginning,sampleTime:2.5,sentenceID:"s1",sentenceStart:1.75),
            EvaluationAnchor(id:"gap",role:.mainNarration,stratum:.middle,sampleTime:4,sentenceID:"s2",sentenceStart:3.5),
            EvaluationAnchor(id:"wrong",role:.mainNarration,stratum:.end,sampleTime:7.5,sentenceID:"s2",sentenceStart:7),
            EvaluationAnchor(id:"extra-audio",role:.audioOnly,stratum:.beginning,sampleTime:2.8,sentenceID:nil,sentenceStart:nil),
            EvaluationAnchor(id:"extra-text",role:.textOnly,stratum:.end,sampleTime:nil,sentenceID:"s1",sentenceStart:nil)])
        let result = try AlignmentEvaluator.evaluate(map:map(),labels:truth)
        #expect(result.mainNarrationAnchors == 3)
        #expect(result.trustedMainNarration == 2)
        #expect(result.correctTrusted == 1)
        #expect(result.unmatched == 1)
        #expect(result.wrongSentence == 1)
        #expect(result.correctSentenceCoverage == 1.0 / 3.0)
        #expect(result.trustedTimingSuccess == 0.5)
        #expect(result.falseAudioOnly == 1)
        #expect(result.falseTextOnly == 1)
        #expect(result.medianCorrectStartError == 0.25)
        #expect(!result.meetsNumericalTargets)
        #expect(!result.eligibleHeldOutLabels)
    }
    @Test("A correct sentence with more than two seconds of start error still fails timing")
    func timingError() throws {
        let truth = try labels([EvaluationAnchor(id:"timing",role:.mainNarration,stratum:.end,sampleTime:7.5,sentenceID:"s1",sentenceStart:5)])
        let result = try AlignmentEvaluator.evaluate(map:map(),labels:truth)
        #expect(result.correctSentenceCoverage == 1)
        #expect(result.trustedTimingSuccess == 0)
        #expect(result.p95CorrectStartError == 3)
    }
    @Test("Trusted output inside a labelled unmatched interval is counted between sampled anchors")
    func gapOverlap() throws {
        let truth = try EvaluationLabelSet(pairID:"synthetic",bookSHA256:String(repeating:"a",count:64),audioSHA256:String(repeating:"b",count:64),
            sourceIndexSignature:"native-test",audioDuration:10,split:.development,method:.synthetic,
            anchors:[EvaluationAnchor(id:"a",role:.mainNarration,stratum:.beginning,sampleTime:2.5,sentenceID:"s1",sentenceStart:2)],
            gaps:[AudioTimeRange(start:6,end:9)])
        let result = try AlignmentEvaluator.evaluate(map:map(),labels:truth)
        #expect(result.trustedGapOverlapSeconds == 1)
    }
    @Test("Mismatched index provenance and unknown labelled source IDs cannot produce a score")
    func incompatible() throws {
        let a = try EvaluationAnchor(id:"a",role:.mainNarration,stratum:.beginning,sampleTime:2.5,sentenceID:"s1",sentenceStart:2)
        #expect(throws:AlignmentError.incompatibleArtifacts) { try AlignmentEvaluator.evaluate(map:map(),labels:labels([a],signature:"different-index")) }
        let missing = try EvaluationAnchor(id:"b",role:.mainNarration,stratum:.beginning,sampleTime:2.5,sentenceID:"unknown",sentenceStart:2)
        #expect(throws:AlignmentError.invalidInput) { try AlignmentEvaluator.evaluate(map:map(),labels:labels([missing])) }
    }
}
