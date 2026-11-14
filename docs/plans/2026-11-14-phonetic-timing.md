# T04H phonetic timing assessment implementation plan

> Root executes inline on the existing isolated implementation branch.
> Independent read-only subagents review exact changes and material fixes;
> no execution delegation or intermediate task commits. One detailed T04H
> commit only when its provider assessment/acceptance is complete.

**Goal:** assess one isolated Mac English phonetic timing provider against the
unchanged native source and0.5 wall-clock second synchronization gate.
**Architecture:** pinned tooling/assets, source-qualified actual recognition
context, bounded offline acoustic jobs, native original-unit projection,
immutable predictions, separate closed evaluation.
**Tech stack:** native arm64 MFA3.4.3/Python3.12/Kalpy0.10.5 in one solved environment;
existing frozen native C source-v2 proof and E evaluator; standard-library intake.
**Spec:** TASKS T04H, SPEC R04/R05/R07/§7 and
[runtime-stage contract](../decisions/phonetic-timing.md).

**Early-stop result:** the source-only prerequisite audit reproduces a guaranteed
unavailable target before any acoustic execution. T04H closes as a runtime/source-
policy assessment; all unchecked acoustic execution/evaluation items below are
explicitly unexecuted and carried into T04I. They are not completed acceptance
checks or evidence that MFA failed. The original plans/code remain diagnostic
artifacts; any later acoustic use requires a complete revised freeze/review.

## 1. Verify isolated runtime and assets

Files: ignored `LocalReports/T04H-Phonetic/{metadata,tooling,runtime,Prototype}/`,
tracked contract/plan and eventual report. Reuse the already verified frozen G
bounded asset intake where its exact interface applies; test any new behavior.

- [x] Read dependencies/current no-go and verify host architecture/tools.
  Capture official MFA/micromamba/package metadata. MFA3.4.3 and Kalpy catalog
  list arm64 support; no model, executable or audio compatibility claimed.
- [x] Verify micromamba's exact standalone bytes/digest/license and inspect its
  actual configuration/path controls under an OS write sandbox. No shell init,
  HOME override, global/user Conda config changes or daemon.
- [x] Resolve exactly MFA3.4.3/Python3.12/Kalpy0.10.5 for osx-arm64 in an owned prefix with
  explicit caches/root. Capture the complete package plan/URLs/builds/hashes and
  licenses before installation. Review any unsupported solver/platform failure.
- [x] Verify installed package/executable closure and offline `mfa version`,
  `align --help`, Python/Kalpy imports and SQLite behavior without audio.
  Retain all commands, outputs, failures and any denied global write.
- [x] Select one compatible English acoustic model/dictionary from primary
  metadata; pin exact files/revisions/license/phoneme/normalization schemas.
  Independently review this runtime/asset intake before the acoustic stage.

## 2. Define and review the acoustic protocol before audio

- [x] Inspect installed APIs/schemas and source, then define exact native C
  qualified original units, recognition-only context and original clip clocks.
  Document admitted components/exclusions, group/word/phone mapping, OOV and
  nonlexical handling, source/time confidence, order, bounds and explicit failures.
- [x] Write an executable stage plan with concrete input/output interfaces,
  meaningful generated failing tests and fixed parameters; independently review
  complete contract/plan/config. No audio while this stage is incomplete.
- [ ] Preserve source-first/80% literal proof, unknown/foreign vetoes and whole
  original/canonical units. Phone timing cannot add ownership or missing words.
  Freeze all producer/model/dictionary/executable/input bindings before audio.

## 3. Implement and evaluate one fixed public experiment

The following concrete module plan implements the acoustic proposal only after
its independent design review. First model/fixture audio also requires a later
exact code/config/input freeze review. Everything listed stays ignored until a
provider result exists; no root app integration in this development experiment.

### 3.1 Source/case plan and conversion

Files: `Prototype/source_intake.py`, `source_case.py`, `test_source_case.py`.
Interfaces: `load_sources(job)` returns hash-bound native source exports/current
rows and canonical cases; `plan_case(case, source, dictionary)` returns exact
sample crop/admission, full original-unit context, input-word ordinal mapping,
OOV/edge/nonlexical barriers and group membership. No old score or label intake.
Reuse F's frozen source normalizer; avoid importing F's unrelated CTC assets.

- [x] Write failing generated crop/origin/frame/ordinal/OOV/full-unit/canonical/
  stale-source tests. Example: a source start100 plus160 input frames maps to
 100.010s; a partial unit cannot become a shorter successful source unit.
- [x] Implement strict bounded intake and deterministic inward sample crop with
  terminal160-sample residual trim. Keep all original IDs and barrier reasons.
- [ ] Retain exact pinned FFmpeg WAV command/byte/frame proof. Do not execute
  conversion before the complete pre-audio freeze has been reviewed.

### 3.2 Raw acoustic adapter and phone projection

Files: `Prototype/phonetic_backend.py`, `phonetic_projection.py`,
`test_phonetic_projection.py`, `test_backend_bindings.py`.
Interfaces: backend consumes a SHA-bound job/source script/WAV/config and emits
raw transition/word/phone/frame path or structured unavailable result. Projection
consumes that capture plus the native case plan and emits complete original-unit
proposals, actual phonetic occurrence/frame keys, unknown/opaque exclusions and
diagnostics. It cannot choose or add source ownership.

- [ ] Add failing generated endpoint/word-sequence/unknown/crop/partial-unit/
  duplicate-frame/phone-consumption/config/result identity tests. Run normal/-O.
- [ ] Implement lazy version-bound SDK imports/lexicon/model setup only in the
  frozen child execution path. Use the installed MFA parser/model metadata and
  fixed Kalpy parameters; preserve actual OOV IDs instead of guessing words.
- [ ] Use raw `_align_utterance` transition path and native pronunciation grouping;
  bypass the high-level terminal-end overwrite. Validate complete consumption,
  integer frame support and exact input/output word ordinal correspondence.
- [ ] Implement removal-only unknown hulls and whole-unit/canonical barriers;
  malformed/unlocalizable global geometry is an explicit unavailable job.
  No probability calibration, first-word inference, old-time fallback or padding.

### 3.3 Pure closure and map assembly

Files: `Prototype/retiming_closure.py`, `map_assembly.py`,
`test_retiming_closure.py`, `test_map_assembly.py`.
Interfaces: `finalize_units(proposals, raw, groups, bounds, vetoes)` returns
surviving complete units/audit or explicit resource failure; `build_map` returns
new source-first seeks and physical/typed-continuity spans. The wrappers retain
an empty unavailable evaluation snapshot separately from any diagnostic map.

- [ ] Port the reviewed F removal-only source/time/component semantics with
  actual phonetic word/frame occurrence keys, without fake greedy CTC fields.
  Preserve all unknown/foreign/fixed vetoes and qualified same-owner proof traces.
- [ ] Add focused and independent tiny-interval-oracle tests for symmetric
  new conflicts, no readmission, canonical fixed points, cross-unknown adjacency,
  one joint component, original-source/word order and resource/cancellation.
- [ ] Recompute first-source/80% native literal coverage after exclusions; remove
  a sentence losing either and propagate removals to a stable closure. No
  canonical literal credit, silent source truncation or cross-component proof.
- [ ] Test exact seek==global first support, lost first proof, wrong book,
  insufficient literal coverage and3s typed continuity with every veto kind.

### 3.4 Frozen serial preparation and separate evaluation

Files: `Prototype/run_phonetic.py`, `child_runner.py`, `freeze_candidate.py`,
focused generated runner tests; separate `EvaluationPrototype/` and immutable
candidate/output/evaluator archives. Reuse the unchanged E event and native C
source-v2 closed label validator; bind the actual executing modules.

- [ ] Add failing stale job/model/prefix/dictionary/source/clip/result and atomic
  failure/interruption/bootstrap/resume tests. Reuse verified atomic publication.
- [ ] Bind all prefix regular bytes/raw symlinks, model/dictionary/lexicon metadata,
  source/index/proofs, original CAFs, conversion code/commands and actual child
  commands/config before first model/fixture audio. Use per-job owned state so
  approved base runtime/asset/intake files never mutate. Get independent review.
- [ ] Prepare every original outcome serially under network/prefix/model/external
  write denial, record exact WAV/raw result/metrics/code/input bindings and all
  exclusions/failures. Completed failures are not silently retried.
- [ ] Freeze/review all36 outputs before scoring; restore all maps and source/
  phone/priority/availability identities before opening unchanged annotations.
- [ ] Test evaluation exact/late/pending/wrong/miss/OOV/crop/quiet-unavailable and
  both trusted/expected-seek denominators. Freeze/review the actual scorer;
  repeat the comparison unchanged and independently recompute every result.

- [ ] Implement bounded serial offline jobs and atomic failure/resume records;
  add focused stale/corrupt/group/time/order/negative/recovery tests before code.
  Use generated or existing redistributable fixtures; no new label assistance.
- [ ] After exact pre-audio review, prepare all36 original predictions/failures,
  freeze/review every output and the actual executing evaluator before scoring.
- [ ] Reuse unchanged native closed source-v2 intake and E event; report strict/
  joint all-rate/seek/negative/unavailable denominators and reproduce unchanged
  results. Independently recompute cases/aggregates without scorer imports.

## 4. Decide and commit

- [x] Freeze a separate source-only precondition audit with6 generated guards,
  original36 plans/native fixed-range provenance, full input/prefix pre/post
  validation and two identical offline runs. No model/audio or annotation values.
  Record the prospective policy blocker and dependent T04I before acoustic work.

- [x] On failure/unsupported runtime, record reproducible no-go and next decision.
  On promising development, define/review full-context/equivalent product/phone
  acceptance before more processing; deployment/private transfer remains separate.
- [x] Update SPEC/TASKS/report/plan, run appropriate checks and review exact full
  staged code/tests/config/docs with fix follow-up, then make the separate T04H
  commit with evidence and material limits. Do not unlock T05 without a route.
