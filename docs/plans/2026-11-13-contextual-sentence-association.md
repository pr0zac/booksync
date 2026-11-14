# Contextual sentence-association execution plan

> Execute inline with focused red/green checks and independent read-only reviews.
> One separate T04C commit covers its completed experiment and route decision;
> prototypes remain ignored until native integration is justified.

**Goal:** Test one bounded separation of sentence ownership from exact word
correspondence, retaining original timing and unchanged annotation criteria.

**Architecture:** Immutable v4 control; qualified1/2-token gaps between original
exact pairs; complete original-unit ownership; separate contextual/continuity
lookup layers with control priority. No additional model or backend.

**Spec:** [contextual-sentence-association.md](../decisions/contextual-sentence-association.md),
SPEC R05/R07, TASKS T04C and AGENTS.md.

## 1. Control and protocol

- [x] Read dependencies/criteria, preserve all source/label versions and freeze
  current executable/source/input closure before changing matching code.
- [x] Run current-source v4 development and diagnostic held controls. Preserve
  all six job outputs and disclosure of prior label use.
- [x] Independently review/freeze the qualification, unit, continuity and failure
  contracts before implementation; make any clarification explicit in the spec.

## 2. Native development prototype

Files: ignored `LocalReports/T04C-Context/Prototype/` with small Swift files for
source spelling hints, bounded relation qualification, original-unit assembly,
lookup/evaluation and generated regression cases. Do not mutate the old pipeline.

Interfaces (prototype only):

```swift
enum ContextRelationKind { case spellingVariant, canonicalExpansion, literalHyphen }
struct ContextRelation { let book: Range<Int>; let audio: Range<Int>; let kind: ContextRelationKind }
// Qualifier consumes current BookAnchorIndex, full SourceIndexSnapshot and the
// original AnchoredWindowMatch; emits only bounded nonliteral relations.
// Assembly consumes whole original TranscriptUnit groups/admitted bounds,
// preserves original map lookups and exposes typed additional unit/bridge spans.
```

- [x] RED/GREEN generated cases for isolated one-character spelling changes,
  definite/reversed contractions, and a source-proven hyphen join. Define spelling
  edits over normalized ASCII letters only (length5…128) and test that `she's`
  versus `she'd` stays unknown despite valid exact flanks. Test ambiguous
  forms, whitespace joins, arbitrary insertions/deletions, short/distant words,
  competing context and cross-sentence/unsupported-edge rejection.
- [x] Derive literal hyphen hints from native word spelling or a shared actual
  text-node coordinate path relative to original sentence text; reject uncertain
  inline/image cases without source evidence rather than guessing positions.
- [x] Rebuild control admission/matches/map and assert semantic identity before
  adding contextual ownership. All exact pairs/times and control starts/spans stay.
- [x] Test complete original-unit/canonical-group admission, coverage/first-word
  gates, foreign/unknown/late vetoes, source ordering and cancellation.
- [x] Test3-second typed internal continuity across ASR segments with original
  unit/audio/source adjacency. Reject missing words, unknown units, incompatible
  owners, larger gaps and any override of a control lookup.
- [x] Score all36 unchanged development cases; preserve the original26 successes,
  every miss and all8 quiet checks, reporting each evidence kind separately.

## 3. Frozen full-context comparison

- [x] Independently review the actual prototype, then freeze executable/source/
  policy/229+ input hashes (including raw windows and original/current label sets).
- [x] Process every original observation for all three books before reading
  reused held/reserve selections. Preserve complete maps/failures; no favorable
  observation selection or threshold sweeps.
- [x] Evaluate every unchanged main/negative/history case and compare old/new
  starts, original timed spans, literal coverage, qualified evidence and counts.
  Require every prior trusted control lookup to remain identical.
- [x] Verify adversarial/failure behavior and independently recompute results.

## 4. Route integration or explicit no-go

- Not selected after numerical no-go: native interface/map integration and its
  Mac/simulator checks.
- Not selected after numerical no-go: phone artifact and actual device source/
  offline/long/cancel/resume/resource/locator checks.
  Reuse completed raw transcripts; do not silently reprocess long audio.
- [x] Otherwise document a reproducible no-go and a concrete next local/service
  proposal, retaining all failures and privacy boundaries.
- [x] Update SPEC/TASKS/report, obtain independent exact final review and commit
  T04C with delivered behavior, commands/results and remaining limitations.

Outcome2026-11-14: frozen58/62 Alice,59/62 Oz/Pride; Alice fails95%.
Conditional integration/phone stages are not selected; no new app/device proof is
claimed. The completed no-go branch proposes T04D, one fixed ownership/acoustic composition.
Independent source/result and exact staged-document reviews passed. Final status/
timer wording receives follow-up review before the separate task commit.
