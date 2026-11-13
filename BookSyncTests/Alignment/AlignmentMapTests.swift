import BookSyncCore
import Foundation
import Testing
@testable import BookSyncAlignment

struct AlignmentMapTests {
    private func provenance(audio: String = String(repeating: "b", count: 64)) throws -> AlignmentProvenance {
        try AlignmentProvenance(bookSHA256: String(repeating: "a", count: 64), audioSHA256: audio, sourceIndexSignature: "native-index-v1", transcriptionSignature: "test-provider-v1", transcriptIdentity:String(repeating:"d",count:64), audioDuration: 10)
    }
    private func index() throws -> BookAnchorIndex {
        try BookAnchorIndex(sentences: [AlignmentSentence(id: "s1", chapter: "one", words: ["first sentence has five words"]),
                                       AlignmentSentence(id: "s2", chapter: "two", words: ["another five words appear here"])])
    }
    private func timing(_ id: String = "s1", start: Double = 2) -> SentenceTiming {
        SentenceTiming(sentenceID: id, start: start, matchedWords: 5, totalWords: 5)
    }
    private func span(_ id: String = "s1", _ start: Double = 2, _ end: Double = 4) throws -> AudioSentenceSpan {
        AudioSentenceSpan(sentenceID: id, range: try AudioTimeRange(start: start, end: end))
    }
    @Test("Lookups use half-open original evidence spans and preserve audio/text gaps")
    func lookups() throws {
        let map = try AlignmentMap(provenance: provenance(), index: index(), sentences: [timing()], spans: [span(),span("s1",5,6)])
        #expect(map.time(for: "s1") == 2)
        #expect(map.time(for: "s2") == nil)
        #expect(map.sentence(at: 2) == "s1")
        #expect(map.sentence(at: 3.99) == "s1")
        #expect(map.sentence(at: 4) == nil)
        #expect(map.sentence(at: 5) == "s1")
        #expect(map.sentence(at: .nan) == nil)
        #expect(map.sentence(at: 10) == nil)
        #expect(map.gaps == [try AudioTimeRange(start:0,end:2),try AudioTimeRange(start:4,end:5),try AudioTimeRange(start:6,end:10)])
        #expect(map.unmatchedSentenceIDs == ["s2"])
    }
    @Test("Stored maps are bound to exact files, source index and matching algorithm")
    func roundTrip() throws {
        let p = try provenance(), book = try index()
        let map = try AlignmentMap(provenance:p,index:book,sentences:[timing()],spans:[span()])
        let data = try map.encoded()
        let restored = try AlignmentMap.decode(data,expected:p,index:book)
        #expect(restored.sentences == map.sentences)
        #expect(restored.spans == map.spans)
        #expect(throws:AlignmentError.incompatibleArtifacts) { try AlignmentMap.decode(data,expected:provenance(audio:String(repeating:"c",count:64)),index:book) }
        var json = try #require(JSONSerialization.jsonObject(with:data) as? [String:Any])
        json["algorithm"] = "unsupported-version"
        #expect(throws:AlignmentError.incompatibleArtifacts) { try AlignmentMap.decode(JSONSerialization.data(withJSONObject:json),expected:p,index:book) }
    }
    @Test("Serialized maps preserve typed continuity without creating a new precise seek start")
    func continuityRoundTrip() throws {
        let p=try provenance(),book=try index()
        let map=try AlignmentMap(provenance:p,index:book,sentences:[timing()],spans:[
            span("s1",2,3),AudioSentenceSpan(sentenceID:"s1",range:AudioTimeRange(start:3,end:3.5),kind:.sentenceContinuity),span("s1",3.5,4)])
        #expect(map.sentence(at:3.25) == "s1")
        #expect(map.timedSentence(at:3.25) == nil)
        #expect(map.span(at:3)?.kind == .sentenceContinuity)
        #expect(map.span(at:3.5)?.kind == .timedUnit)
        #expect(map.time(for:"s1") == 2)
        let bytes=try map.encoded(),restored=try AlignmentMap.decode(bytes,expected:p,index:book)
        #expect(restored.spans == map.spans)
        var payload=try #require(JSONSerialization.jsonObject(with:bytes) as? [String:Any])
        #expect(payload["schema"] as? Int == 2)
        #expect(payload["continuity"] as? String == SentenceContinuityPolicy.version)
        payload["schema"]=1
        #expect(throws:AlignmentError.incompatibleArtifacts){try AlignmentMap.decode(JSONSerialization.data(withJSONObject:payload),expected:p,index:book)}
        payload["schema"]=2;payload["continuity"]="unsupported-policy"
        #expect(throws:AlignmentError.incompatibleArtifacts){try AlignmentMap.decode(JSONSerialization.data(withJSONObject:payload),expected:p,index:book)}
    }
    @Test("Malformed continuity cannot survive map validation or decoding")
    func invalidContinuity() throws {
        let p=try provenance(),book=try index()
        func bridge(_ a:Double,_ b:Double)->AudioSentenceSpan {AudioSentenceSpan(sentenceID:"s1",range:try! AudioTimeRange(start:a,end:b),kind:.sentenceContinuity)}
        for spans in [try [bridge(2,2.2),span("s1",2.2,4)],
                      try [span("s1",2,3),bridge(3,3.2)],
                      try [span("s1",2,3),bridge(3,3.500001),span("s1",3.500001,4)],
                      try [span("s1",2,2.9),bridge(3,3.5),span("s1",3.5,4)]] {
            #expect(throws:AlignmentError.invalidInput){try AlignmentMap(provenance:p,index:book,sentences:[timing()],spans:spans)}
        }
        #expect(throws:AlignmentError.invalidInput){try AlignmentMap(provenance:p,index:book,sentences:[timing(),timing("s2",start:3.5)],spans:[span("s1",2,3),bridge(3,3.5),span("s2",3.5,4)])}
        let valid=try AlignmentMap(provenance:p,index:book,sentences:[timing()],spans:[span("s1",2,3),bridge(3,3.5),span("s1",3.5,4)])
        var payload=try #require(JSONSerialization.jsonObject(with:valid.encoded()) as? [String:Any])
        var spans=try #require(payload["spans"] as? [[String:Any]])
        spans.removeLast();payload["spans"]=spans
        #expect(throws:AlignmentError.invalidInput){try AlignmentMap.decode(JSONSerialization.data(withJSONObject:payload),expected:p,index:book)}
    }
    @Test("Map publication rejects output beyond its reopenable byte limit")
    func encodedLimit() throws {
        let map = try AlignmentMap(provenance:provenance(),index:index(),sentences:[timing()],spans:[span()])
        #expect(throws:AlignmentError.resourceLimit) { try map.encoded(maximumBytes:128) }
    }
    @Test("Reversed chapters, overlapping source assignments and fabricated first spans are rejected")
    func invalid() throws {
        let p = try provenance(), book = try index()
        #expect(throws:AlignmentError.invalidInput) { try AlignmentMap(provenance:p,index:book,sentences:[timing("s2",start:2),timing("s1",start:5)],spans:[span("s2",2,4),span("s1",5,6)]) }
        #expect(throws:AlignmentError.invalidInput) { try AlignmentMap(provenance:p,index:book,sentences:[timing(),timing("s2",start:3)],spans:[span(),span("s2",3,5)]) }
        #expect(throws:AlignmentError.invalidInput) { try AlignmentMap(provenance:p,index:book,sentences:[timing(start:1)],spans:[span()]) }
        #expect(throws:AlignmentError.invalidInput) { try AlignmentMap(provenance:p,index:book,sentences:[timing("unknown")],spans:[span("unknown")]) }
    }
    @Test("An unmatched book has no invented duration-ratio matches")
    func empty() throws {
        let map = try AlignmentMap(provenance:provenance(),index:index(),sentences:[],spans:[])
        #expect(map.unmatchedSentenceIDs == ["s1","s2"])
        #expect(map.gaps == [try AudioTimeRange(start:0,end:10)])
        #expect(map.sentence(at:5) == nil)
    }
}
