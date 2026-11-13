import BookSyncCore
import Testing
@testable import BookSyncAlignment

struct SentenceEvidenceAccumulatorTests {
    let words = "amber birds cross quiet fields beneath pale morning skies while sleepy farmers open wooden gates".split(separator:" ").map(String.init)
    private func provenance() throws -> AlignmentProvenance {
        try AlignmentProvenance(bookSHA256:String(repeating:"a",count:64),audioSHA256:String(repeating:"b",count:64),sourceIndexSignature:"test-native-v1",transcriptionSignature:"test-ASR-v1",transcriptIdentity:String(repeating:"d",count:64),audioDuration:12)
    }
    private func units() throws -> [TranscriptUnit] {
        try words.enumerated().map { i, word in TranscriptUnit(text:word,range:try AudioTimeRange(start:2 + Double(i)*0.4,end:2.3 + Double(i)*0.4)) }
    }
    @Test("Sentence starts and playback spans retain original units and do not bridge their gaps")
    func originalUnits() throws {
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let match = try AnchoredWindowMatcher.match(index:index,units:units())
        var assembly = SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:12))
        let map = try assembly.build()
        #expect(map.time(for:"s") == 2)
        #expect(map.sentence(at:2.1) == "s")
        #expect(map.sentence(at:2.35) == nil)
        #expect(map.sentences.first?.matchedWords == 15)
        #expect(map.spans.count == 15)
    }
    @Test("Missing the first word withholds a precise sentence start despite strong remaining context")
    func missingFirstWord() throws {
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let full = try AnchoredWindowMatcher.match(index:index,units:units())
        let partial = AnchoredWindowMatch(pairs:full.pairs.filter { $0.bookOffset != 0 },audio:full.audio,ambiguous:false)
        var assembly = SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(partial,admitted:AudioTimeRange(start:0,end:12))
        #expect(try assembly.build().time(for:"s") == nil)
    }
    @Test("A multiword timing run crossing a sentence boundary cannot fabricate the second sentence start")
    func crossingUnit() throws {
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"a",chapter:"one",words:Array(words.prefix(7))),
                                                 AlignmentSentence(id:"b",chapter:"one",words:Array(words.suffix(8)))])
        var audio = try units()
        audio.replaceSubrange(6...7,with:[TranscriptUnit(text:"pale morning",range:try AudioTimeRange(start:4.4,end:5.1))])
        let match = try AnchoredWindowMatcher.match(index:index,units:audio)
        var assembly = SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:12))
        let map = try assembly.build()
        #expect(map.time(for:"a") == 2)
        #expect(map.time(for:"b") == nil)
        #expect(map.sentence(at:4.5) == nil)
    }
    @Test("Stitching exclusions and repeated input windows cannot leak into published evidence")
    func admittedBounds() throws {
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let match = try AnchoredWindowMatcher.match(index:index,units:units())
        var assembly = SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:2.4,end:12))
        #expect(try assembly.build().sentences.isEmpty)
        #expect(throws:AlignmentError.invalidInput) { try assembly.add(match,admitted:AudioTimeRange(start:0,end:12)) }
    }
    @Test("A timing run crossing the upper admission bound is withheld whole rather than clipped")
    func upperBound() throws {
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let match = try AnchoredWindowMatcher.match(index:index,units:units())
        var assembly = SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:7.8))
        let map = try assembly.build()
        #expect(map.time(for:"s") == 2)
        #expect(map.spans.count == 14)
        #expect(map.sentence(at:7.7) == nil)
        #expect(map.spans.last?.range.end == 7.5)
    }
    @Test("Unverified token correspondences cannot be assembled into trusted source timings")
    func malformedPairs() throws {
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let full = try AnchoredWindowMatcher.match(index:index,units:units())
        let wrong = AnchoredWindowMatch(pairs:[TokenPair(bookOffset:1,audioOffset:0)],audio:full.audio,ambiguous:false)
        var assembly = SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        #expect(throws:AlignmentError.invalidInput) { try assembly.add(wrong,admitted:AudioTimeRange(start:0,end:12)) }
    }
    @Test("A later exclusion removes complete units and recomputes first-word confidence")
    func laterExclusion() throws {
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let match=try AnchoredWindowMatcher.match(index:index,units:units())
        var assembly=SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:12))
        #expect(try assembly.build().time(for:"s") == 2)
        let map=try assembly.build(excluding:[AudioTimeRange(start:2.1,end:2.2)])
        #expect(map.time(for:"s") == nil)
        #expect(map.spans.isEmpty)
        // The first word survives here, but four removed non-first words reduce
        // 15-word coverage to 11/15, below the original 80% requirement.
        let insufficient=try assembly.build(excluding:[AudioTimeRange(start:4.1,end:5.3)])
        #expect(insufficient.time(for:"s") == nil)
        #expect(insufficient.spans.isEmpty)
    }
}
