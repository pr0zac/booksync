import BookSyncCore
import Foundation
import Testing
@testable import BookSyncAlignment

struct AlignmentPipelineTests {
    private let text = "amber birds cross quiet fields beneath pale morning skies while sleepy farmers open wooden gates"
    private func index() throws -> BookAnchorIndex {
        try BookAnchorIndex(sentences:[AlignmentSentence(id:"actual-source-id",chapter:"late.xhtml",words:[text])])
    }
    private func provenance(duration:Double = 600) throws -> AlignmentProvenance {
        try AlignmentProvenance(bookSHA256:String(repeating:"a",count:64),audioSHA256:String(repeating:"b",count:64),sourceIndexSignature:"native-test",transcriptionSignature:"provider-test",transcriptIdentity:String(repeating:"d",count:64),audioDuration:duration)
    }
    private func writeFirst(_ store:TranscriptCheckpointStore,untimedCharacters:Int = 0) async throws {
        let window = try #require(TranscriptionWindows.plan(duration:600).first)
        let units = try text.split(separator:" ").enumerated().map { i, word in
            TranscriptUnit(text:String(word),range:try AudioTimeRange(start:100+Double(i),end:100.5+Double(i)))
        }
        let segment = try TranscriptSegment(text:text,range:AudioTimeRange(start:100,end:115),runs:units,untimedCharacters:untimedCharacters)
        try await store.write(WindowTranscript(window:window,inputRange:window.decoded,segments:[segment]))
    }
    @Test("The pipeline consumes durable windows without changing them and publishes explicit silent gaps")
    func completed() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let store = try TranscriptCheckpointStore(root:root,identity:String(repeating:"d",count:64))
        try await writeFirst(store)
        let second = try #require(TranscriptionWindows.plan(duration:600).last)
        try await store.write(WindowTranscript(window:second,inputRange:second.decoded,segments:[]))
        let before = try Data(contentsOf:root.appending(path:"window-0.json"))
        let result = try await AlignmentPipeline.run(index:index(),provenance:provenance(),store:store)
        #expect(result.processedWindows == 2)
        #expect(result.exactTokenPairs == 15)
        #expect(result.ambiguousWindows == 0)
        #expect(result.map.time(for:"actual-source-id") == 100)
        #expect(result.map.sentence(at:110.25) == "actual-source-id")
        #expect(result.map.sentence(at:500) == nil)
        #expect(try Data(contentsOf:root.appending(path:"window-0.json")) == before)
    }
    @Test("Untimed segment text vetoes continuity while retaining independently timed words")
    func untimedContinuity() async throws {
        let root=FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let store=try TranscriptCheckpointStore(root:root,identity:String(repeating:"d",count:64))
        try await writeFirst(store,untimedCharacters:1)
        let second=try #require(TranscriptionWindows.plan(duration:600).last)
        try await store.write(WindowTranscript(window:second,inputRange:second.decoded,segments:[]))
        let result=try await AlignmentPipeline.run(index:index(),provenance:provenance(),store:store)
        #expect(result.map.sentence(at:100.25) == "actual-source-id")
        #expect(result.map.sentence(at:100.75) == nil)
        #expect(result.map.time(for:"actual-source-id") == 100)
        #expect(result.map.spans.filter{$0.kind == .timedUnit}.count == 15)
        #expect(result.map.spans.filter{$0.kind == .sentenceContinuity}.isEmpty)
    }
    @Test("Missing or corrupt final windows cannot publish a partially prepared map")
    func incomplete() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let store = try TranscriptCheckpointStore(root:root,identity:String(repeating:"d",count:64))
        try await writeFirst(store)
        await #expect(throws:AlignmentError.incompleteTranscript) { try await AlignmentPipeline.run(index:index(),provenance:provenance(),store:store) }
        try Data("broken".utf8).write(to:root.appending(path:"window-1.json"))
        await #expect(throws:TranscriptError.corruptCheckpoint) { try await AlignmentPipeline.run(index:index(),provenance:provenance(),store:store) }
    }
    @Test("Subsample decoded EOF rounding cannot extend the admitted original-media timeline")
    func roundedEOF() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let store = try TranscriptCheckpointStore(root:root,identity:String(repeating:"d",count:64))
        try await writeFirst(store)
        let second = try #require(TranscriptionWindows.plan(duration:600).last)
        let rounded = try AudioTimeRange(start:second.decoded.start,end:600 + 1.0/16000)
        try await store.write(WindowTranscript(window:second,inputRange:rounded,segments:[]))
        let result = try await AlignmentPipeline.run(index:index(),provenance:provenance(),store:store)
        #expect(result.processedWindows == 2)
        #expect(result.map.time(for:"actual-source-id") == 100)
        #expect(result.map.gaps.last?.end == 600)
        #expect(result.map.sentence(at:600) == nil)
    }
    @Test("A valid checkpoint store from another transcript cannot acquire the requested provenance")
    func wrongIdentity() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let store = try TranscriptCheckpointStore(root:root,identity:String(repeating:"e",count:64))
        await #expect(throws:AlignmentError.incompatibleArtifacts) { try await AlignmentPipeline.run(index:index(),provenance:provenance(),store:store) }
    }
    @Test("Independent source agreement recovers a boundary sentence using complete original timing units")
    func sourceAlignedBoundary() async throws {
        let fixture=try AlignedBoundaryFixture()
        #expect(try TranscriptStitcher.boundary(fixture.left,fixture.right).reason == "uncertain")
        let root=FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let store=try TranscriptCheckpointStore(root:root,identity:String(repeating:"d",count:64))
        try await store.write(fixture.left);try await store.write(fixture.right)
        let before=try Data(contentsOf:root.appending(path:"window-0.json"))
        let result=try await AlignmentPipeline.run(index:fixture.index,provenance:provenance(),store:store)
        #expect(result.map.sentences.count == 2)
        #expect(result.map.sentence(at:300.42) == "second")
        #expect(result.map.timedSentence(at:300.1) == nil)
        let original=fixture.left.units+fixture.right.units
        #expect(result.map.spans.filter{$0.kind == .timedUnit}.allSatisfy { span in original.contains { $0.range == span.range } })
        #expect(try Data(contentsOf:root.appending(path:"window-0.json")) == before)
    }
    @Test("A later refined seam cannot reclaim an earlier unresolved exclusion expanded across a window")
    func expandedRawExclusion() async throws {
        let f=try AlignedBoundaryFixture(),windows=try TranscriptionWindows.plan(duration:900)
        func shifted(_ units:[TranscriptUnit]) throws -> [TranscriptUnit] {
            try units.map { TranscriptUnit(text:$0.text,range:try AudioTimeRange(start:$0.range.start+300,end:$0.range.end+300)) }
        }
        func transcript(_ window:TranscriptionWindow,_ units:[TranscriptUnit]) throws -> WindowTranscript {
            let segment=try TranscriptSegment(text:units.map(\.text).joined(separator:" "),range:AudioTimeRange(start:units.first!.range.start,end:units.map(\.range.end).max()!),runs:units)
            return WindowTranscript(window:window,inputRange:window.decoded,segments:[segment])
        }
        let first=WindowTranscript(window:windows[0],inputRange:windows[0].decoded,segments:[])
        let noise=TranscriptUnit(text:"noise",range:try AudioTimeRange(start:295,end:605))
        let middle=try transcript(windows[1],[noise]+shifted(f.left.units)),last=try transcript(windows[2],shifted(f.right.units))
        let exclusion=try TranscriptStitcher.boundary(first,middle)
        #expect(exclusion.reason == "uncertain")
        #expect(exclusion.rightStart >= 605)
        let root=FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let store=try TranscriptCheckpointStore(root:root,identity:String(repeating:"d",count:64))
        for window in [first,middle,last] {try await store.write(window)}
        let result=try await AlignmentPipeline.run(index:f.index,provenance:provenance(duration:900),store:store)
        #expect(result.sourceAlignedBoundaries == 1)
        #expect(result.map.sentence(at:600.42) == nil)
        #expect(result.map.spans.allSatisfy { $0.range.end <= exclusion.leftEnd || $0.range.start >= exclusion.rightStart })
    }
    @Test("A later unresolved exclusion also removes evidence collected before a refined boundary")
    func exclusionExpandsBackward() async throws {
        let f=try AlignedBoundaryFixture(),windows=try TranscriptionWindows.plan(duration:900)
        let noise=TranscriptUnit(text:"noise",range:try AudioTimeRange(start:295,end:605))
        let units=[noise]+f.right.units
        let segment=try TranscriptSegment(text:units.map(\.text).joined(separator:" "),range:AudioTimeRange(start:295,end:605),runs:units)
        let middle=WindowTranscript(window:windows[1],inputRange:windows[1].decoded,segments:[segment])
        let last=WindowTranscript(window:windows[2],inputRange:windows[2].decoded,segments:[])
        let exclusion=try TranscriptStitcher.boundary(middle,last)
        #expect(exclusion.leftEnd == 295)
        let root=FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let store=try TranscriptCheckpointStore(root:root,identity:String(repeating:"d",count:64))
        for window in [f.left,middle,last] {try await store.write(window)}
        let result=try await AlignmentPipeline.run(index:f.index,provenance:provenance(duration:900),store:store)
        #expect(result.sourceAlignedBoundaries == 1)
        #expect(result.map.sentence(at:299.9) == nil)
        #expect(result.map.spans.allSatisfy { $0.range.end <= exclusion.leftEnd || $0.range.start >= exclusion.rightStart })
    }
}
