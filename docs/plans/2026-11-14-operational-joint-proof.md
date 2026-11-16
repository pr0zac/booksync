# T04N operational joint-proof implementation plan

**Goal:** Test whether the complete original ASR windows and prepared English
lexicon support a noncircular sentence-timing replacement under the unchanged
source, onset, seek and quiet criteria.

**Architecture:** Root coordinates on the existing implementation branch, with
scoped implementation subagents where interfaces and file ownership are distinct. Separate
captured native source facts, complete decoder paths, intrinsic occurrence/boundary
certificates, removal-only retirement closure, and output map assembly. Independent
read-only subagent reviews gate design, exact producers/guards/jobs, results and
the final commit; reviewers do not edit, run native models/audio, delegate or commit.

**Dependencies:** T04M `5b23f9f`, T04L's complete transcript closure and
[joint contract](../decisions/joint-source-physical.md), T04K's source-only inventory,
and the retained I/J evidence. [SPEC](../../SPEC.md) and [TASKS](../../TASKS.md)
remain authoritative. Follow the existing execution/review workflow, with generated
red/green guards before implementation. One detailed T04N commit at acceptance;
no intermediate subcomponent commits.

**Stack:** Pure Python/stdlib proof and orchestration; existing pinned
MFA3.4.3/Kalpy0.10.5/Pynini2.1.7 direct library path for a separately reviewed
physical trial; existing Swift source/index/evaluation semantics. No production
Swift change or new product dependency is assumed.

## Fixed scope and limits

- Keep all36 original development controls and unchanged source-v2/E semantics at
  .75/1/1.25/1.5/2x. The owner's0.5 wall-second budget includes eventual rendering.
- Preserve the exact105 selected original observations from L, their complete
  original input windows and all97347 ASR words, including5 opaque identities.
  No target-centered crops, expected-book text, annotation values, new transcript,
  removed unknown word or successful-variant selection enters production rules.
- Use M's exact prepared82016-record lexicon and original public acoustic assets;
  first verify native lexicon compilation/compatibility under a reviewed job.
  M's backend-planned count is not evidence that this compilation has happened.
- Original windows are bounded by310 seconds. Specify sample/frame conversion,
  edge treatment and absolute10ms grid precisely before physical jobs; do not
  force a fractional final window onto that grid by silently trimming its words.
- One process group at a time,300s wall/2GiB sampled aggregate RSS unless a
  prospective reviewed recipe explicitly replaces a bound before execution.
  Use the retained membership-aware supervisor, cancellation and durable atomic
  checkpoints, clean offline/write-restricted environment, full prefix/raw-link
  verification, and actual imported module identities. Never relax limits mid-run.
- Model/word outcomes, transcripts, media and all experimental code stay ignored
  under`LocalReports/T04N-JointProof/`. Tracked documents contain numeric metadata
  and case IDs only. No private transfer, service or deployment route is selected.

## Files and interfaces

Root owns integration and assigns any implementation files explicitly. Keep each module small and import-pure; archived/frozen
I/K/L/M files remain unchanged. Exact signatures are settled in the reviewed
[constructor contract](../decisions/operational-joint-proof.md) before code.

| Planned module under ignored Prototype | Responsibility |
| --- | --- |
| `source_facts.py` | Capture/hash-check native, normalized, source-index, context, seam and full-projection facts; reconstruct original qualification rather than trust a supplied boolean/type label. |
| `source_plan.py` | Preserve the complete105-job roster, original decoder order and native-run identities; enumerate K-limited claims/context/immediate neighbors before physical execution. |
| `physical_facts.py` | Validate every decoder word, transition/phone/frame path, exact media/window identity and native-run binding; no partial-unit path or invented time. |
| `intrinsic_certificates.py` | Construct validated source/path/context/unique-occurrence/boundary facts with mandatory typed dependencies; reject any transitive output/admission/retirement-conditioned dependency. |
| `retirement_ledger.py` | Account for each original old unit/residual; apply only established whole-unit claims; revoke dependencies permanently and restore old exclusions until a finite fixed point. |
| `joint_map.py` | Apply unchanged whole-unit/canonical/source-first/80-percent coverage/order/continuity semantics to surviving own carriers; evidence-only anchors receive no map credit. |
| `physical_backend.py` | Separately reviewed direct Kalpy native lexicon/features/path producer for complete original windows. |
| `run_physical.py`, `launch_physical.py`, `freeze_physical.py` | Exact manifest, immutable attempts/acceptance/replay, scoped ownership, OS probes and inherited bounded supervision. |
| `test_*.py` | Generated adversarial and orchestration guards; no public/private book text. |

## Phase 1: settle the operational constructors

- [x] Read original Swift UnitSourceEligibility and I/K source/path/map validators.
  Describe precisely which captured facts reconstruct qualification and source
  mapping, including complete canonical groups. Hash closure alone does not prove
  semantics; raw owner/mapping is not a qualified root.
- [x] Define exact constructors/dependency signatures, allowed intrinsic leaves,
  complete path/context binding, ambiguity/occurrence-class rules, immediate
  boundary neighbors, per-unit domains, and closure/exclusion lifecycle.
- [x] Independently review that concrete contract before implementation; resolve
  material findings without changing annotations, carrier rules or targets.
- [x] Write failing generated constructor tests, run/retain red logs, implement
  minimal behavior, then run positive/negative guards in host/pinned normal/-O.
  Include canonical closure, forged qualification labels, wrong source positions,
  opaque/missing middle words, incomplete paths, repeated/context alternatives,
  competing frame claimants, legitimate same-occurrence overlap and both absent
  immediate neighbors. Do not replace real constructors with abstract DAG labels.
- [x] Test cyclic/transitively output-conditioned dependencies even with independent
  source roots, mandatory witness dependencies, wrong own carrier and no fallback,
  unknown residuals, restored vetoes, anchor failure, output-only sentence failure,
  original adjacency, source/time order, simultaneous all-endpoint conflict
  rejection under reversed insertion order and finite monotonic removal. Include
  missing alternatives versus fully measured incompatibility and the exact I
  all-untimed/global-unresolved exclusion union with overlapping refined seams.

## Phase 2: source-only closure and prospective physical execution

- [x] Freeze/review complete source-only job/claim plans, all original observations,
  full lexical/native mappings, exact M outcomes/lexicon and initial full old-unit/
  coarse inventory. Produce/reproduce all source outcomes and independently
  recompute source prerequisites. Snapshot4 passes2 fresh/2 cached audits; exact
  independent result review confirms all units/claims/rosters/lexical joins.
  Actual physical retirement and residual effects remain later obligations.
- [x] Verify installed native APIs/defaults, licenses and actual module/file binding.
  Specify full-window sample/feature/frame accounting and native lexicon graph
  compatibility/intake, with generated orchestration/recovery/resource negatives.
- [x] Freeze/review the exact physical producer, source scope, asset/runtime/input
  closure, environment, diagnostics, bounded conversion, native configuration,
  fresh/replay/cancel/recovery and supervision before any acoustic/audio job.
  A missing or unjustifiable prerequisite produces a precise stopped result.
- [x] First staged prerequisite: exact native-probe freeze/review, both complete
  lexicon graphs with separate internal boundary-label roles, model compatibility
  and15 synthetic feature-clock cases, fresh/cache/cancel/recovery and diagnostics.
  Snapshot2 passes2 fresh/2 cached native jobs and independent full-result/binary
  graph review. Cancellation/recovery evidence here is generated; actual native
  cancellation remains for the later codec fixture. This does not replace the
  decoder/codec/priming probe or authorize audio.
- [x] Second staged prerequisite: unchanged isolated decoder/helper and exact
  generated MP3/M4B codec/count/relative-phase checks, actual successful-checkpoint
  group cancellation, retained full recovery and2 fresh/2 cached executions.
  Corrected codec freeze3 passes all16 cases/six pulses/four relative phases;
  all8 whole CAF/WAV artifact pairs match,69 generated methods pass4 modes, and
  independent complete result/assessor/custody review passes. First two failed
  scopes remain unaccepted. No exact common-delay/phone/player-clock or speech
  alignment inference follows; full-window producer/execution gates remain.
- [x] Third staged prerequisite: exact generated native integer-word API producer,
  bounded binary serialization/intake, actual three-field options and complete
  integer word/frame conservation before native extraction. Generated-only
  guards and exact producer/freeze/execution/result reviews precede any public
  audio. Freeze1 completes2 fresh/2 actual cached recomputations with four byte-
  identical products, exact options/conservation/diagnostics and clean bounded
  supervision. Independent complete result/assessor/custody review passes. This
  small API probe does not exercise model-dependent word alignment or prove
  physical support, cancellation/recovery or a product route.
- [x] If approved, compile/validate the native lexicon and prepare complete physical
  outcomes for all105 original windows. Preserve every failed/unknown outcome;
  do not score a successful subset, choose another carrier or retry another model.
- [ ] Freeze intrinsic certificates, complete retirement/residual ledger, closure
  and resulting predictions before loading expected listening values.
  Blocked by Pride's reviewed initialization stop in scope4; Alice/Oz partial
  artifacts remain preserved. No complete global prediction is accepted.

## Phase 3: reproduce and assess

- [ ] Run unchanged source/onset/seek/quiet evaluation on all36 controls at all
  rates; do not score held/reserve labels or adjust thresholds after predictions.
  Unrun: the complete global prerequisite did not pass.
- [ ] Reproduce complete physical/proof/map bytes in independent namespaces and
  verify exact cached/recovery behavior, all original dependencies and resource
  observations. Independently reconstruct every acceptance/withholding/retirement
  and unchanged evaluation denominator.
  Native reproduction is complete; complete three-book proof reproduction remains
  unrun/void after Pride. Alice cancellation/recovery semantic products match.
- [x] Record the complete measured result or precise reviewed prerequisite no-go
  in`docs/reports/t04n-operational-joint-proof.md`, SPEC and TASKS. Report remaining
  full-context/held/phone/locator/rendering/resource gates and route limits.
  Scope4 records the exact charged-work prerequisite no-go; no local-impossibility
  or acoustic failure claim. T04O follows without changing source/accuracy caps.
- [x] Run appropriate repository checks and inspect the full proposed diff.
- Precommit gate: obtain independent exact code/tests/config/docs/message review
  and any fix follow-up, then make the separate detailed T04N commit. T05 stays
  blocked without an explicitly accepted feasible route, even if this Mac
  experiment is promising. This gate is not a claim that the commit already exists.


Completion follows the reviewed prerequisite-no-go branch, not the unrun full
prediction/scoring branch. Repository checks pass; independent exact staged-patch
and message approval is a mandatory gate before the separate T04N commit.
