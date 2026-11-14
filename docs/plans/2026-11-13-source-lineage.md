# Source lineage implementation plan

> Execute inline using executing-plans and focused red/green tests. Independent
> read-only review covers the protocol and exact final change. One detailed T02B
> commit after acceptance; no implementation delegation or component commits.

**Goal:** Prove complete source lineage without changing the app's sentence index
or any annotated identity, then create eligible explicit source-v2 views.

**Architecture:** Reconstruct v1 from the already collected parallel text-only
projection; compare every old row. Verify current app segmentation, then derive
ordered whole-partition containment in original UTF-16 coordinates. Annotation
eligibility remains a separate fail-closed wrapper check.

**Tech stack:** Existing SwiftSoup2.14.4/Foundation/NaturalLanguage/native source
tool and Python standard library. No dependency or platform changes.

**Spec:** [source-lineage.md](../decisions/source-lineage.md), SPEC R03/R05,
TASKS T02B and AGENTS.md.

## Constraints

- Originals and T02A failed runs remain immutable; no prediction-driven remapping.
- Use actual app semantic segmentation and exact v1 source identity bytes.
- Existing4MiB/128-depth/100000-node limits and bounded ZIP reads stay in force.
- All old/current rows must be accounted for; annotated merges fail.
- Preserve every role/time/count/distinct-source and historical split exclusion.

## 1. Capture fixtures and review the protocol

- [x] Compile the retained a97b43d v1 indexing sources with original markup
  `<p><img alt="M"/>R. BRIGHT held a lantern.</p>` and capture both old rows/IDs.
- [x] Capture a W+HEN fixture with later repeated sentences and source positions.
- [x] Obtain read-only protocol review before implementing the lineage verifier.
  Review approved with complete-input binding, supported-reference enumeration,
  global single-consumption/order and bounded linear-work requirements, now
  incorporated in the protocol.

## 2. Native complete partition proof

Files: `BookSync/Publication/Index/SourceProjection.swift` (move existing private
collection/projection machinery unchanged, exposing module-only helpers),
`HTMLSentenceIndexer.swift`, new `SourceLineageVerifier.swift`, and
`BookSyncTests/PublicationIndex/SourceLineageTests.swift`.

Interfaces:

```swift
public struct LegacySourceSentence: Codable, Equatable, Sendable {
    public let id: String
    public let href: String
    public let text: String
    public let words: [String]
}
public enum SourceLineageVerifier {
    public static func verify(original: [LegacySourceSentence], current: [IndexedSentence],
        html: String, href: String, fingerprint: String) throws -> [SourcePartitionLineage]
}
```

- [x] Write a fixture test requiring two captured R./BRIGHT rows to produce one
  fresh MR. app sentence and an explicit two-to-one relation. Observe RED.
- [x] Add text/id/word/order/duplicate/partial/split tampering checks.
- [x] Extract the existing collection code without changing output; add a
  text-only projection copy and exact original-row comparison.
- [x] Compare current records to fresh semantic indexing. Resolve identity spans
  through real node addresses into original block/UTF-16 coordinates.
- [x] Consume contiguous whole old ranges once per current range; require only
  original whitespace between them and exact outer boundaries. Emit every
  unchanged/merged relation and reject any unconsumed/partial/cross-block input.
- [x] Run all publication tests and the Mac suite after core changes.

## 3. Explicit lineage tool and immutable views

Files: `Tools/SourceIndexLab/SourceIndexLab.swift`, new
`Scripts/prepare_source_lineage_views.py`, new
`Scripts/tests/test_source_lineage_views.py`; reuse T02A's bounded reader and
retained-executable helper without weakening its strict `prove_bijection`.

- [x] Add native `lineage` mode with resource job, original index, current index
  and proof output. Verify full source order, original/new hashes and all native
  per-resource lineage relations. Preserve actual current index bytes.
- [x] RED/GREEN tests: only unchanged annotated identities pass; development or
  history references to any merged old row fail. Duplicate/missing relations,
  changed distinct counts and held-out exclusion collisions fail.
- [x] Require schema2/fixed-moment-v2 originals. Validate all input sets and compare
  every field after reverting only the two metadata changes before writing views.
- [x] Retain/hash-check the native executable and wrapper/shared-wrapper sources;
  freeze a complete manifest with original/new indexes, ledger and view hashes.
- [x] Run all three public pairs using retained v1 indexes and the actual T02A
  semantic-v2 indexes. Preserve the original strict-bijection rejection. Verify
  every original artifact against its historical hash and no changed v2 index.

## 4. Evidence, review and commit

- [x] Update this protocol/report, SPEC, TASKS and README with exact counts,
  commands/results and source-only limitations. No new accuracy/phone claim.
- [x] Run affected tests/build/project/whitespace checks; reuse unchanged platform
  evidence only where exact source hashes support doing so.
- [x] Obtain independent exact review, resolve material findings and re-review
  fixes. Record outcome and make the separate detailed T02B commit.
- [ ] Continue to T04C only after every source compatibility acceptance check passes.

Protocol refinement: the first strict Pride replay reproduced all sentence IDs/
texts but rejected one platform word-granularity difference. Reviewed policy2
adds `LegacyWordProjection.swift` and its real-source tests: one internal literal
apostrophe can subdivide one native word into two declared originals, with raw
piece/quote DOM spans, complete sequence consumption and word-list hashes.
This exception does not change actual app segmentation or original data. Its
first failed run is retained; current proof/verifier policy is version2.
