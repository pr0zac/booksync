import BookSyncPublication
import Foundation
import Testing

struct SourceLineageTests {
    private let html = "<p><img alt='M'/>R. BRIGHT held a lantern.</p>"
    private let originalJSON = #"""
    [{"id":"4505bdffa9038998919b0851166571e65caae90d23f9c1b174b0832f489a0c88","href":"one.xhtml","text":"R.","words":["r"]},
    {"id":"f7a7ea32d1e84173b480fd2deb7572dd0344e1d40d10092005fe65feb58681c9","href":"one.xhtml","text":"BRIGHT held a lantern.","words":["bright","held","a","lantern"]}]
    """#

    @Test("Unchanged annotated partitions retain exact identities after a semantic image letter")
    func unchangedPartitions() throws {
        let input = "<p><span><img alt='W'/></span>HEN a lamp glowed. Repeat. Repeat.</p>"
        let json = #"""
        [{"id":"a593ac995ca9c3c93ea052e461dc3838997b56ba48ca9cd2d6945d510342b658","href":"one.xhtml","text":"HEN a lamp glowed.","words":["hen","a","lamp","glowed"]},
        {"id":"fdc37eea58b16fd108f317ddf88da7601a98d1a5f728573fe6ffeba07e4a6fad","href":"one.xhtml","text":"Repeat.","words":["repeat"]},
        {"id":"06c63112a1eb2b3ab059b110eaf920a2f0e1ef0079baae3b879b37118d7a3b92","href":"one.xhtml","text":"Repeat.","words":["repeat"]}]
        """#
        let original = try JSONDecoder().decode([LegacySourceSentence].self, from: Data(json.utf8))
        let current = try HTMLSentenceIndexer.index(html: input, href: "one.xhtml", fingerprint: "fixture")
        let relations = try SourceLineageVerifier.verify(original: original, current: current, html: input, href: "one.xhtml", fingerprint: "fixture")
        #expect(relations.map(\.kind) == [.unchangedPartition, .unchangedPartition, .unchangedPartition])
        #expect(relations.map(\.currentSentenceID) == original.map(\.id))
        #expect(relations.map(\.legacyLower) == [0, 19, 27])
        #expect(relations.map(\.legacyUpper) == [18, 26, 34])
        #expect(relations.first?.currentActualSource.start.kind == .beforeNode)
        #expect(relations.first?.currentIdentitySource.start.kind == .text)
    }

    @Test("Original v1 partitions are completely accounted for by the real semantic merge")
    func completeMerge() throws {
        let original = try JSONDecoder().decode([LegacySourceSentence].self, from: Data(originalJSON.utf8))
        let current = try HTMLSentenceIndexer.index(html: html, href: "one.xhtml", fingerprint: "fixture")
        #expect(current.map(\.originalText) == ["MR. BRIGHT held a lantern."])
        #expect(current.map(\.id) == ["0d6b486fb280e661f2b1d32e0aa8e62804b4f4d7d7ce97192b43e2a9fbdab6c4"])
        let relations = try SourceLineageVerifier.verify(original: original, current: current, html: html, href: "one.xhtml", fingerprint: "fixture")
        let relation = try #require(relations.first)
        #expect(relations.count == 1)
        #expect(relation.kind == .mergedPartition)
        #expect(relation.originalSentenceIDs == original.map(\.id))
        #expect(relation.currentSentenceID == current.first?.id)
        #expect(relation.legacyLower == 0)
        #expect(relation.legacyUpper == 25)
        #expect(relation.originalSources.first?.end.utf16Offset == 2)
        #expect(relation.originalSources.last?.start.utf16Offset == 3)
        #expect(relation.currentIdentitySource.start == relation.originalSources.first?.start)
        #expect(relation.currentIdentitySource.end == relation.originalSources.last?.end)
    }

    @Test("Lineage rejects changed old text, words, IDs, missing rows and source order")
    func alteredOriginal() throws {
        let rows = try #require(JSONSerialization.jsonObject(with: Data(originalJSON.utf8)) as? [[String: Any]])
        let current = try HTMLSentenceIndexer.index(html: html, href: "one.xhtml", fingerprint: "fixture")
        for mutation in 0..<6 {
            var value = rows
            switch mutation {
            case 0: value[0]["text"] = "MR."
            case 1: value[0]["words"] = ["mr"]
            case 2: value[0]["id"] = "invented"
            case 3: value.removeFirst()
            case 4: value.reverse()
            default: value.append(value[0])
            }
            let original = try JSONDecoder().decode([LegacySourceSentence].self, from: JSONSerialization.data(withJSONObject: value))
            #expect(throws: (any Error).self) {
                try SourceLineageVerifier.verify(original: original, current: current, html: html, href: "one.xhtml", fingerprint: "fixture")
            }
        }
    }

    @Test("Lineage requires complete actual app segmentation and provenance")
    func alteredCurrent() throws {
        let original = try JSONDecoder().decode([LegacySourceSentence].self, from: Data(originalJSON.utf8))
        let current = try HTMLSentenceIndexer.index(html: html, href: "one.xhtml", fingerprint: "fixture")
        for values in [[], current + current] {
            #expect(throws: (any Error).self) {
                try SourceLineageVerifier.verify(original: original, current: values, html: html, href: "one.xhtml", fingerprint: "fixture")
            }
        }
        #expect(throws: (any Error).self) {
            try SourceLineageVerifier.verify(original: original, current: current, html: html.replacingOccurrences(of: "alt='M'", with: "alt='W'"), href: "one.xhtml", fingerprint: "fixture")
        }
        let crossBlock = try HTMLSentenceIndexer.index(html: "<p><img alt='M'/>R.</p><p>BRIGHT held a lantern.</p>", href: "one.xhtml", fingerprint: "fixture")
        #expect(throws: (any Error).self) {
            try SourceLineageVerifier.verify(original: original, current: crossBlock, html: html, href: "one.xhtml", fingerprint: "fixture")
        }
    }
}
