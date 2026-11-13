import BookSyncCore
import Testing
@testable import BookSyncAlignment

struct SentenceEvidenceAccumulatorTests {
    let words = "amber birds cross quiet fields beneath pale morning skies while sleepy farmers open wooden gates".split(separator:" ").map(String.init)
    private func provenance(duration:Double = 12) throws -> AlignmentProvenance {
        try AlignmentProvenance(bookSHA256:String(repeating:"a",count:64),audioSHA256:String(repeating:"b",count:64),sourceIndexSignature:"test-native-v1",transcriptionSignature:"test-ASR-v1",transcriptIdentity:String(repeating:"d",count:64),audioDuration:duration)
    }
    private func units() throws -> [TranscriptUnit] {
        try words.enumerated().map { i, word in TranscriptUnit(text:word,range:try AudioTimeRange(start:2 + Double(i)*0.4,end:2.3 + Double(i)*0.4)) }
    }
    @Test("A brief pause between verified words in the same sentence retains its reading location")
    func briefPause() throws {
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let match = try AnchoredWindowMatcher.match(index:index,units:units())
        var assembly = SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:12))
        let map = try assembly.build()
        #expect(map.sentence(at:2.35) == "s")
        #expect(map.time(for:"s") == 2)
        #expect(map.sentences.first?.matchedWords == 15)
    }
    @Test("Original speech units and precise starts remain separate from brief sentence continuity")
    func originalUnits() throws {
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let match = try AnchoredWindowMatcher.match(index:index,units:units())
        var assembly = SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:12))
        let map = try assembly.build()
        #expect(map.time(for:"s") == 2)
        #expect(map.sentence(at:2.1) == "s")
        #expect(map.timedSentence(at:2.35) == nil)
        #expect(map.span(at:2.35)?.kind == .sentenceContinuity)
        #expect(map.sentences.first?.matchedWords == 15)
        #expect(map.spans.filter{$0.kind == .timedUnit}.count == 15)
        #expect(map.spans.filter{$0.kind == .sentenceContinuity}.count == 14)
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
        #expect(map.spans.filter{$0.kind == .timedUnit}.count == 14)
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
    @Test("A final exclusion inside a pause vetoes the entire bridge without changing source coverage")
    func excludedPause() throws {
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let match=try AnchoredWindowMatcher.match(index:index,units:units())
        var assembly=SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:6))
        try assembly.add(match,admitted:AudioTimeRange(start:6,end:12))
        let map=try assembly.build(excluding:[AudioTimeRange(start:2.33,end:2.37)])
        #expect(map.sentence(at:2.31) == nil)
        #expect(map.sentence(at:2.35) == nil)
        #expect(map.sentence(at:2.45) == "s")
        #expect(map.time(for:"s") == 2)
        #expect(map.sentences.first?.matchedWords == 15)
    }
    @Test("Later untimed context vetoes earlier continuity without removing original timed units")
    func laterUntimedPause() throws {
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let match=try AnchoredWindowMatcher.match(index:index,units:units())
        var assembly=SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:6))
        try assembly.add(match,admitted:AudioTimeRange(start:6,end:12),continuityExclusions:[AudioTimeRange(start:2.33,end:2.37)])
        let map=try assembly.build()
        #expect(map.sentence(at:2.31) == nil)
        #expect(map.sentence(at:2.45) == "s")
        #expect(map.sentences.first?.matchedWords == 15)
    }
    @Test("Consecutive source and audio offsets in separate observations cannot create continuity")
    func distinctObservations() throws {
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let match=try AnchoredWindowMatcher.match(index:index,units:units())
        var assembly=SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:6))
        try assembly.add(match,admitted:AudioTimeRange(start:6,end:12))
        let map=try assembly.build()
        #expect(map.sentence(at:5.95) == nil)
        #expect(map.sentence(at:5.85) == "s")
        #expect(map.sentence(at:6.05) == "s")
    }
    @Test("The pause limit is inclusive and longer pauses retain an unmatched interval",arguments:[0.5,0.500001])
    func pauseLimit(_ gap:Double) throws {
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:words)])
        let audio=try words.enumerated().map { i,word in
            let start = i<8 ? 2+Double(i)*0.25 : 3.875+gap+Double(i-8)*0.25
            return TranscriptUnit(text:word,range:try AudioTimeRange(start:start,end:start+0.125))
        }
        let match=try AnchoredWindowMatcher.match(index:index,units:audio)
        var assembly=SentenceEvidenceAccumulator(index:index,provenance:try provenance())
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:12))
        #expect(try assembly.build().sentence(at:4) == (gap == 0.5 ? "s" : nil))
    }
    @Test("An omitted source word cannot be bridged despite consecutive observed audio tokens")
    func omittedSourceWord() throws {
        let text=words+"copper door meadow silver cloud narrow path soft rain lantern orchard velvet paper hill green".split(separator:" ").map(String.init)
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:text)])
        var audio=try text.enumerated().map{i,w in TranscriptUnit(text:w,range:try AudioTimeRange(start:2+Double(i)*0.4,end:2.3+Double(i)*0.4))}
        audio.remove(at:8)
        let match=try AnchoredWindowMatcher.match(index:index,units:audio)
        var assembly=SentenceEvidenceAccumulator(index:index,provenance:try provenance(duration:24))
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:24))
        let map=try assembly.build()
        #expect(map.time(for:"s") == 2)
        #expect(map.sentences.first?.matchedWords == 29)
        #expect(map.sentence(at:5.3) == nil)
    }
    @Test("Extra recognized narration between consecutive source words cannot acquire their sentence")
    func extraAudioWord() throws {
        let text=words+"copper door meadow silver cloud narrow path soft rain lantern orchard velvet paper hill green".split(separator:" ").map(String.init)
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"s",chapter:"one",words:text)])
        var audio=try text.enumerated().map{i,w in TranscriptUnit(text:w,range:try AudioTimeRange(start:2+Double(i)*0.4,end:2.3+Double(i)*0.4))}
        audio.insert(TranscriptUnit(text:"copyright",range:try AudioTimeRange(start:5.11,end:5.19)),at:8)
        let match=try AnchoredWindowMatcher.match(index:index,units:audio)
        var assembly=SentenceEvidenceAccumulator(index:index,provenance:try provenance(duration:24))
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:24))
        let map=try assembly.build()
        #expect(map.time(for:"s") == 2)
        #expect(map.sentences.first?.matchedWords == 30)
        #expect(map.sentence(at:5.15) == nil)
    }
    @Test("A short pause between different trusted sentences has no continuity")
    func sourceBoundary() throws {
        let text=words+"copper door meadow silver cloud narrow path soft rain lantern orchard velvet paper hill green".split(separator:" ").map(String.init)
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"a",chapter:"one",words:Array(text.prefix(15))),AlignmentSentence(id:"b",chapter:"one",words:Array(text.suffix(15)))])
        let audio=try text.enumerated().map{i,w in TranscriptUnit(text:w,range:try AudioTimeRange(start:2+Double(i)*0.4,end:2.3+Double(i)*0.4))}
        var assembly=SentenceEvidenceAccumulator(index:index,provenance:try provenance(duration:24))
        try assembly.add(AnchoredWindowMatcher.match(index:index,units:audio),admitted:AudioTimeRange(start:0,end:24))
        #expect(try assembly.build().sentence(at:7.95) == nil)
    }
}
