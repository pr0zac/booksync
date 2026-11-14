# Inline image drop-cap implementation plan

> **For agentic workers:** use executing-plans for inline execution with independent
> read-only review checkpoints. TASKS.md requires one detailed T02A commit after
> completion; do not make component commits or delegate implementation.

**Goal:** Index a semantic image letter without changing its rendering or owner
annotations, and prove stable source identity across the version change.

**Architecture:** Attribute-only qualification of original image nodes; parallel
semantic/text-anchor projections; explicit DOM element boundaries. New source
signatures invalidate old alignments. Evaluation views require bijective proof.

**Tech stack:** pinned SwiftSoup2.14.4, Foundation/NaturalLanguage, CryptoKit,
existing Readium/WebKit bridge. No new dependency.

**Spec:** [drop-cap-indexing.md](../decisions/drop-cap-indexing.md), SPEC R03/R05,
TASKS T02A and AGENTS.md.

## Global constraints

- Original EPUB/audio and owner label bytes remain unchanged.
- Only a single ASCII image letter at a block's first lexical word qualifies;
  direct following letters are required. Do not merge across whitespace/breaks.
- Keep the existing4MiB HTML,128-depth and100000-node budgets.
- Actual text offsets use UTF-16; element boundaries use real parent/child nodes.
- Index schema2; stable text-anchor identity version1; no stale-map reuse.
- Full main/negative/history label counts, roles and times remain unchanged.

## 1. Reproduce and capture the original identity

Files: `BookSyncTests/PublicationIndex/SentenceIndexTests.swift`;
`LocalReports/T02A-DropCaps/` for original-version evidence.

- [x] Capture the v1 index/ID for generated markup before changing the library.
- [x] Capture slash/Unicode/quote escaping fixtures for the exact double-encoded
  Swift v1 identity recipe; migration invokes that native recipe.
- [x] Add this focused semantic regression and observe its expected HEN failure:

```swift
let input = "<p><span><img alt=\"W\" src=\"letter.svg\"/></span>HEN the lamp glowed.</p>"
let sentences = try HTMLSentenceIndexer.index(html:input, href:"one.xhtml", fingerprint:"fixture")
#expect(sentences.first?.words.first?.value == "when")
```

## 2. Define actual source boundaries and identity metadata

Files: `BookSync/Publication/Index/SourceModels.swift`;
`BookSyncTests/PublicationIndex/SentenceIndexTests.swift`.

Interfaces:

```swift
public enum DOMPointKind: String, Codable, Sendable {
    case text, beforeNode, afterNode
}
// DOMTextPoint retains cssSelector/textNodeIndex/utf16Offset; kind defaults to text.
// Node boundaries require utf16Offset == 0 and reference an actual child node.
public struct SentenceIdentityAnchor: Codable, Hashable, Sendable {
    public let version: Int
    public let source: DOMTextSpan
    public let textSHA256: String
}
public struct ImageLetterContribution: Codable, Hashable, Sendable {
    public let character: String
    public let utf16Offset: Int
    public let source: DOMTextSpan
}
```

- [x] Test legacy text-point JSON, new boundary round trips and rejection of
  negative/fabricated boundary offsets before implementing those cases.
- [x] Add identity/letter metadata to indexed sentences; preserve existing callers
  and default decoding where reading legacy data is explicitly required.

## 3. Qualify semantic image letters and collect parallel projections

Files: create `BookSync/Publication/Index/DropCapImagePolicy.swift`; modify
`SafePublicationHTML.swift`, `HTMLSentenceIndexer.swift`; test both index suites.

Interface: `DropCapImagePolicy.prepare(_ document: SwiftSoup.Document) throws`.
It clears untrusted marker attributes and marks only the defined flow pattern.
The block collector consumes that marker and adds a real before/after-node span
for the letter while retaining the old text-only projection.

- [x] Write negative qualification checks for full-word alternatives, whitespace,
  breaks, mid-block images, excluded/hidden content and forged markers.
- [x] Implement bounded traversal sharing the block/exclusion policy.
- [x] Map semantic sentence boundaries into trimmed legacy text-anchor ranges.
  Hash IDs with identity version1; schemaVersion becomes2. Keep text-point JSON
  serialization identical to v1, so the captured original ID remains exact.
- [x] Assert one-to-one source IDs and exact text recovery after deleting recorded
  inserted letters. Run publication-index tests and review this core diff.

## 4. Resolve and verify actual image-inclusive WebKit ranges

Files: `BookSync/Publication/PreciseSentenceScript.swift`;
`Scripts/generate_epub_fixtures.py`; generated EPUB resources;
`BookSyncTests/Publication/PublicationRenderingTests.swift`.

- [x] Add an original local SVG letter fixture and adjacent inline prose.
- [x] Resolve text points with setStart/setEnd and element boundaries with real
  parent/child offsets. Project marked image alternatives in cloned range text.
- [x] Fail closed when actual contributions do not resolve to qualified img/alt
  nodes, or loaded dimensions/computed ancestor visibility/opacity/geometry fail.
- [x] Assert the image remains present and the CSS highlight covers an actual
  image-inclusive range. Verify navigation, size/orientation and reopening using
  the hosted navigator; label simulator/device outcomes precisely.

## 5. Export versioned indexes and prove immutable annotation compatibility

Files: `BookSync/Preparation/AlignmentSourceExporter.swift`;
`Tools/AlignmentLab/AlignmentLab.swift` and tests; evaluation version guards;
create `Scripts/prepare_source_index_views.py` and focused synthetic tests.

- [x] Export schema/version/signature2 and source/identity/letter metadata into
  new versioned filenames. Active jobs reject incompatible v1 source artifacts.
- [x] Keep label schema2/fixed-moment-v2 sourceIndexVersion1 decoding only for
  explicit migration/history; legacy cue-protocol schema1 stays rejected. Require active
  label/index/map signature compatibility. Add rejection regressions.
- [x] Implement the documented bijection proof and separate view manifests.
  Bind each contribution to the actual canonical EPUB resource with a native
  projection verifier, not just a claimed text insertion. Reject forged origin.
  Test ambiguity, altered source text, missing/duplicate IDs, changed times/roles,
  and preservation of historical split exclusions. Never modify input files.
- [x] Rebuild all public indexes into `LocalReports/T02A-SourceIndexV2-Frozen/`.
  Alice/Oz compatibility passes; Pride's strict bijection fails on seven
  unannotated MR. merges. Preserve this failure with no Pride views; T02B must
  separately establish lineage before v2 three-pair evaluation.

## 6. Verify, review and commit T02A

- [x] Run focused red/green checks, the README Mac suite, project/link/whitespace
  checks and affected hosted tests/builds. Review exact source/range diffs.
- [x] Update SPEC/TASKS/report with commands, versioning, migration proof and any
  unresolved checks. No new alignment feasibility claim follows from extraction.
- [x] Obtain independent read-only review of every proposed file. Resolve material
  findings, rerun affected checks and obtain follow-up approval before the single
  detailed T02A commit. Then continue to T04C when no owner input is needed.

Execution note: the original compatibility assumption did not hold for Pride.
T02A implements the promised rejection rather than forcing a bijection; the
separate T02B source-lineage protocol precedes T04C. No source-v2 accuracy claim
or additional owner listening follows from this change.
