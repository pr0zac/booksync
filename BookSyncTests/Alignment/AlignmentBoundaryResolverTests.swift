import BookSyncCore
import Foundation
import Testing
@testable import BookSyncAlignment

struct AlignedBoundaryFixture {
    let index: BookAnchorIndex
    let left: WindowTranscript
    let right: WindowTranscript
    init(jitter:Double = 0.12, offset:Double = 0) throws {
        let words=(0..<40).map { "word\($0)" }
        index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"first",chapter:"one",words:Array(words[..<20])),
                                            AlignmentSentence(id:"second",chapter:"one",words:Array(words[20...]))])
        let windows=try TranscriptionWindows.plan(duration:600)
        func transcript(_ window:TranscriptionWindow,_ positions:Range<Int>,_ shift:Double) throws -> WindowTranscript {
            let units=try positions.map { i in TranscriptUnit(text:words[i],range:try AudioTimeRange(start:290.2+Double(i)*0.5+shift+offset,end:290.5+Double(i)*0.5+shift+offset)) }
                .filter { $0.range.start >= window.decoded.start && $0.range.end <= window.decoded.end }
            let segment=try TranscriptSegment(text:units.map(\.text).joined(separator:" "),range:AudioTimeRange(start:units.first!.range.start,end:units.last!.range.end),runs:units)
            return WindowTranscript(window:window,inputRange:window.decoded,segments:[segment])
        }
        left=try transcript(windows[0],0..<30,0)
        right=try transcript(windows[1],10..<40,jitter)
    }
}

struct AlignmentBoundaryResolverTests {
    private func resolve(_ f:AlignedBoundaryFixture,left:WindowTranscript? = nil,right:WindowTranscript? = nil,
                         leftMatch:AnchoredWindowMatch? = nil,rightMatch:AnchoredWindowMatch? = nil,index:BookAnchorIndex? = nil) throws -> AlignmentBoundary {
        let a=left ?? f.left,b=right ?? f.right,book=index ?? f.index
        let x=try leftMatch ?? AnchoredWindowMatcher.match(index:book,units:a.units)
        let y=try rightMatch ?? AnchoredWindowMatcher.match(index:book,units:b.units)
        return try AlignmentBoundaryResolver.resolve(index:book,left:a,right:b,leftMatch:x,rightMatch:y,raw:TranscriptStitcher.boundary(a,b))
    }
    private func replacing(_ value:WindowTranscript,units:[TranscriptUnit],untimed:TranscriptSegment? = nil) throws -> WindowTranscript {
        var segments=[try TranscriptSegment(text:units.map(\.text).joined(separator:" "),range:AudioTimeRange(start:units.first!.range.start,end:units.map(\.range.end).max()!),runs:units)]
        if let untimed {segments.append(untimed)}
        return WindowTranscript(window:value.window,inputRange:value.inputRange,segments:segments)
    }
    @Test("A unique source-consensus cut uses original end/start edges and leaves their gap")
    func originalEdges() throws {
        let f=try AlignedBoundaryFixture(),result=try resolve(f)
        #expect(result.sourceAligned)
        #expect(abs(result.leftEnd-300)<1e-9)
        #expect(abs(result.rightStart-300.32)<1e-9)
        #expect(f.left.units.contains { $0.range.end == result.leftEnd })
        #expect(f.right.units.contains { $0.range.start == result.rightStart })
    }
    @Test("Timing disagreement above the fixed development bound preserves the raw exclusion")
    func timeDisagreement() throws {
        let f=try AlignedBoundaryFixture(jitter:0.126)
        #expect(try resolve(f) == AlignmentBoundary(TranscriptStitcher.boundary(f.left,f.right)))
    }
    @Test("A remote context timing outlier cannot erase stable exact source evidence around the cut")
    func remoteContextOutlier() throws {
        let f=try AlignedBoundaryFixture()
        var units=f.right.units
        let unit=units[6]
        units[6]=TranscriptUnit(text:unit.text,range:try AudioTimeRange(start:unit.range.start+0.2,end:unit.range.end+0.2))
        let right=try replacing(f.right,units:units)
        let result=try resolve(f,right:right)
        #expect(result.sourceAligned)
        #expect(abs(result.leftEnd-300)<1e-9)
        #expect(abs(result.rightStart-300.32)<1e-9)
        #expect(f.left.units.contains { $0.range.end == result.leftEnd })
        #expect(right.units.contains { $0.range.start == result.rightStart })
    }
    @Test("Context disagreement beyond the experimental two-second bound cannot support a cut")
    func excessiveRemoteContextOutlier() throws {
        let f=try AlignedBoundaryFixture()
        var units=f.right.units
        let unit=units[6]
        units[6]=TranscriptUnit(text:unit.text,range:try AudioTimeRange(start:unit.range.start,end:unit.range.end+2.01))
        let right=try replacing(f.right,units:units)
        #expect(try resolve(f,right:right) == AlignmentBoundary(TranscriptStitcher.boundary(f.left,right)))
    }
    @Test("A disagreeing immediate source neighbor cannot be skipped to keep the nominal cut")
    func immediateSourceNeighbor() throws {
        let f=try AlignedBoundaryFixture()
        var units=f.right.units
        let unit=units[8]
        units[8]=TranscriptUnit(text:unit.text,range:try AudioTimeRange(start:unit.range.start+0.2,end:unit.range.end+0.2))
        let result=try resolve(f,right:replacing(f.right,units:units))
        #expect(result.sourceAligned)
        #expect(abs(result.leftEnd-300.5)<1e-9)
    }
    @Test("The source-supported cut may lie entirely after the nominal clock boundary")
    func contextAfterNominal() throws {
        let f=try AlignedBoundaryFixture(),words=(0..<20).map { "after\($0)" }
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"after",chapter:"one",words:words)])
        func units(_ shift:Double) throws -> [TranscriptUnit] {
            try words.enumerated().map { i,w in TranscriptUnit(text:w,range:try AudioTimeRange(start:300.1+Double(i)*0.2+shift,end:300.22+Double(i)*0.2+shift)) }
        }
        let a=try replacing(f.left,units:units(0)),b=try replacing(f.right,units:units(0.12))
        let result=try resolve(f,left:a,right:b,index:index)
        #expect(result.sourceAligned)
        #expect(result.leftEnd > 300 && result.rightStart > result.leftEnd)
        #expect(a.units.contains { $0.range.end == result.leftEnd })
        #expect(b.units.contains { $0.range.start == result.rightStart })
    }
    @Test("Staggered whole-unit partitions close over transitively touching timing evidence",arguments:[false,true])
    func staggeredUnitClosure(remoteDisagreement:Bool) throws {
        let f=try AlignedBoundaryFixture(),words=(0..<20).map { "partition\($0)" }
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"partitioned",chapter:"one",words:words)])
        func unit(_ positions:Range<Int>,start:Double,end:Double) throws -> TranscriptUnit {
            TranscriptUnit(text:positions.map { words[$0] }.joined(separator:" "),range:try AudioTimeRange(start:start,end:end))
        }
        var a:[TranscriptUnit]=[],b:[TranscriptUnit]=[]
        for group in 0..<10 {
            let start=group < 2 ? 297.0 : 298.7+Double(group)*0.5
            a.append(try unit(group*2..<group*2+2,start:start,end:start+0.3))
            if group >= 2 {b.append(try unit(group*2..<group*2+2,start:start+0.12,end:start+0.42))}
        }
        // A[0,1]--B[1,2]--A[2,3]--B[3] is a connected unit component.
        // At the nearest cut, A[2,3] and B[3] are local; B[0] is only
        // reachable transitively through the other complete units.
        let head=try [unit(0..<1,start:297.12,end:297.42+(remoteDisagreement ? 0.126 : 0)),
                      unit(1..<3,start:297.12,end:297.42),unit(3..<4,start:297.12,end:297.42)]
        b=head+b
        let result=try resolve(f,left:replacing(f.left,units:a),right:replacing(f.right,units:b),index:index)
        #expect(result.sourceAligned)
        #expect(abs(result.leftEnd-(remoteDisagreement ? 300.5 : 300))<1e-9)
        #expect(abs(result.rightStart-(remoteDisagreement ? 300.82 : 300.32))<1e-9)
    }
    @Test("An ambiguous upstream window cannot establish source-consensus ownership")
    func ambiguousMatch() throws {
        let f=try AlignedBoundaryFixture(),full=try AnchoredWindowMatcher.match(index:f.index,units:f.left.units)
        let uncertain=AnchoredWindowMatch(pairs:[],audio:full.audio,ambiguous:true,reason:.competingContext)
        #expect(try !resolve(f,leftMatch:uncertain).sourceAligned)
    }
    @Test("Repeated text mapped to different source regions cannot establish a shared boundary")
    func wrongSourceRegion() throws {
        let f=try AlignedBoundaryFixture(),words=(0..<40).map { "word\($0)" }
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"a",chapter:"one",words:words),AlignmentSentence(id:"b",chapter:"two",words:words)])
        let x=try AnchoredWindowMatcher.match(index:f.index,units:f.left.units)
        let original=try AnchoredWindowMatcher.match(index:f.index,units:f.right.units)
        let other=AnchoredWindowMatch(pairs:original.pairs.map { TokenPair(bookOffset:$0.bookOffset+40,audioOffset:$0.audioOffset) },audio:original.audio,ambiguous:false)
        #expect(try !resolve(f,leftMatch:x,rightMatch:other,index:index).sourceAligned)
    }
    @Test("Complete multiword units can support a seam while partial units cannot")
    func wholeMultiwordUnits() throws {
        let f=try AlignedBoundaryFixture()
        func grouped(_ original:WindowTranscript) throws -> WindowTranscript {
            let source=original.units
            let groups=try stride(from:0,to:source.count,by:2).map { i in
                TranscriptUnit(text:source[i].text+" "+source[i+1].text,range:try AudioTimeRange(start:source[i].range.start,end:source[i+1].range.end))
            }
            return try replacing(original,units:groups)
        }
        let left=try grouped(f.left),right=try grouped(f.right)
        #expect(try resolve(f,left:left,right:right).sourceAligned)
        let full=try AnchoredWindowMatcher.match(index:f.index,units:right.units)
        let partial=AnchoredWindowMatch(pairs:full.pairs.filter { $0.bookOffset % 2 == 0 },audio:full.audio,ambiguous:false)
        #expect(try !resolve(f,left:left,right:right,rightMatch:partial).sourceAligned)
    }
    @Test("An unmatched inserted token at the seam breaks contiguous shared context")
    func unmatchedInsertion() throws {
        let f=try AlignedBoundaryFixture()
        var units=f.left.units
        units.insert(TranscriptUnit(text:"extra",range:try AudioTimeRange(start:300.05,end:300.1)),at:20)
        let left=try replacing(f.left,units:units)
        #expect(try !resolve(f,left:left).sourceAligned)
    }
    @Test("Untimed material in an expanded exclusion vetoes refinement even outside the original overlap")
    func expandedUntimed() throws {
        let f=try AlignedBoundaryFixture()
        var units=f.left.units
        units[9]=TranscriptUnit(text:units[9].text,range:try AudioTimeRange(start:units[9].range.start,end:295.05))
        let untimed=try TranscriptSegment(text:"unknown",range:AudioTimeRange(start:294.75,end:294.8),runs:[],untimedCharacters:7)
        let left=try replacing(f.left,units:units,untimed:untimed)
        let raw=try TranscriptStitcher.boundary(left,f.right)
        #expect(raw.leftEnd < f.right.inputRange.start)
        #expect(untimed.range.end < f.right.inputRange.start)
        #expect(try resolve(f,left:left) == AlignmentBoundary(raw))
    }
    @Test("Equally close valid source cuts preserve the raw ambiguous exclusion")
    func tiedCuts() throws {
        let f=try AlignedBoundaryFixture(offset:0.09)
        #expect(try resolve(f) == AlignmentBoundary(TranscriptStitcher.boundary(f.left,f.right)))
    }
    @Test("Overlapping timing units cannot give the same book word to both windows")
    func noDuplicateOwnership() throws {
        let f=try AlignedBoundaryFixture()
        var a=f.left.units,b=f.right.units
        a[20]=TranscriptUnit(text:a[20].text,range:try AudioTimeRange(start:299.95,end:299.99))
        b[10]=TranscriptUnit(text:b[10].text,range:try AudioTimeRange(start:300.03,end:300.11))
        let left=try replacing(f.left,units:a),right=try replacing(f.right,units:b)
        let result=try resolve(f,left:left,right:right)
        #expect(result.sourceAligned)
        let x=try AnchoredWindowMatcher.match(index:f.index,units:a),y=try AnchoredWindowMatcher.match(index:f.index,units:b)
        let last=try #require(x.pairs.filter { x.audio[$0.audioOffset].range.end <= result.leftEnd }.map(\.bookOffset).max())
        let first=try #require(y.pairs.filter { y.audio[$0.audioOffset].range.start >= result.rightStart }.map(\.bookOffset).min())
        #expect(last < first)
    }
    @Test("Dense overlap work is capped independently of book length")
    func denseContext() throws {
        let f=try AlignedBoundaryFixture(),words=(0..<600).map { "dense\($0)" }
        let index=try BookAnchorIndex(sentences:[AlignmentSentence(id:"dense",chapter:"one",words:["edge"]+words)])
        let shared=try words.enumerated().map { i,w in TranscriptUnit(text:w,range:try AudioTimeRange(start:297+Double(i)*0.01,end:297.009+Double(i)*0.01)) }
        let edge=TranscriptUnit(text:"edge",range:try AudioTimeRange(start:294.9,end:295.1))
        let left=try replacing(f.left,units:[edge]+shared),right=try replacing(f.right,units:shared)
        #expect(try TranscriptStitcher.boundary(left,right).reason == "uncertain")
        #expect(try !resolve(f,left:left,right:right,index:index).sourceAligned)
    }
    @Test("A pre-cancelled boundary operation exits before gathering evidence")
    func cancellation() async throws {
        let f=try AlignedBoundaryFixture()
        let job=Task { withUnsafeCurrentTask { $0?.cancel() };return try resolve(f) }
        await #expect(throws:CancellationError.self) {try await job.value}
    }
}
