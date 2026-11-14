# T04G upgraded local provider implementation plan

> **For agentic workers:** use executing-plans inline. Root owns implementation;
> independent read-only subagents review exact changes and fixes. No execution
> delegation or intermediate task commits; one detailed T04G commit on completion.

**Goal:** measure one different native-capable local provider against the unchanged
source and half-second synchronization gate.
**Architecture:** pinned asset intake, serial offline bounded recognition, fresh
native whole-unit source association, immutable snapshots, separate evaluation.
**Tech stack:** installed Swift6.4.2/Core ML and pinned Argmax CLI; native frozen C
alignment/source-v2 modules; Python standard-library orchestration only.
**Spec:** [contract](../decisions/upgraded-local-provider.md), SPEC R04/R05/R07/§7,
TASKS T04G and its dependencies. No app dependency or phone route accepted yet.

## Constraints

English, unabridged DRM-free EPUB/one MP3 or M4B, original files unchanged;
full preparation; source-first and80% literal proof;0.5 wall-clock second budget
at0.75/1/1.25/1.5/2×; no upload or machine-wide changes. Keep experimental media,
transcripts and artifacts ignored. Reuse current requested directory/isolated
implementation branch because absolute frozen provenance depends on it.

## 1. Verify and acquire fixed assets

Files: ignored `LocalReports/T04G-LargeProvider/Prototype/assets.py`,
`test_assets.py`, `download_assets.py`; pinned metadata/manifests in its parent.
Interface: `validate_tree(entries, prefix)` returns safe unique file records;
`fetch_file(record, destination, opener)` publishes only exact complete bytes.

- [x] Retain SDK revision/CLI/dependency/source hashes, model tree and model card;
  resolve one tokenizer revision and verify exact asset requirements/licenses.
- [x] Write failing path/digest/size/duplicate/partial/existing-file tests first:
  ```python
  with self.assertRaises(AssetError):
      validate_tree([dict(type='file', path='model/../escape', size=1)], 'model')
  ```
- [x] Run `python3 -B -m unittest discover -s LocalReports/T04G-LargeProvider/Prototype -p 'test_assets.py'`;
  retain failing log, then implement explicit guards, bounded hashes and exclusive
  atomic publication. Run normal and `-O` until green.
- [x] Download/verify the fixed public17-file model and required tokenizer/card
  files into owned ignored folders. Verify metadata/output heads/shape support;
  record actual bytes/hashes and failed compatibility explicitly. No audio inference.
  Active asset manifest `ca327193497ea523744d538f01e5439411a6477d5ccdd6b1b0ec7804cfc8db0e`
  binds22 files/629505370 bytes and13 inputs; independently streamed/reviewed.
  These asset-intake checks alone did not measure model loading/inference or
  phone compatibility; later Mac measurements are in the completed report.

## 2. Build native projection and fresh source mapper

Files: `WordReportProjection.swift`, `WordReportChecks.swift`,
`NativeCaseMapper.swift`, `NativeCaseChecks.swift`, `NativeCaseCLI.swift` under
ignored Prototype; compile with C's frozen modules/linked objects and source helpers.
Interfaces: projection returns `GProjectedReport` with original-unit source runs,
untimed `[AudioTimeRange]`, counts and target availability. Mapper consumes current `SourceIndexSnapshot`,
projection/admitted range and `AlignmentProvenance`; returns native source bounds,
fresh C-priority map/seek/evidence. CLI consumes a hash-bound job and recognition
bytes, never annotations, and creates one result/failure atomically.

- [x] Write/run failing generated Swift checks for exact source-clock origin,
  nonlexical handling, zero/out-of-range/missing word timing, exclusion-only hulls,
  target-unavailable quiet protection, malformed order/resource/cancellation.
  Include partial-but-apparently-valid word arrays and top-level lexical mismatch.
  ```swift
  // First model word at1.25s in a clip originating at100s stays101.25s.
  precondition(projected.runs[0].units[0].range.start == 101.25)
  ```
- [x] Implement the projection contract with whole-segment rejection and durable
  explicit exclusions; never clamp a successful word interval or sort source units.
- [x] Write/run generated source tests: complete first-word/literal coverage maps;
  omitted first word, wrong book and ambiguous repeated occurrences remain gaps;
  whole canonical closure/untimed intersections cannot retain invalid proof.
  Preserve original ordinals and distinct connected/run observations; generated
  canonical-across-untimed speech must never close after unit compaction.
- [x] Implement fresh baseline+context association using exact frozen C sources;
  serialize original units/evidence/native bounds and priority-resolved map. Reuse
  F's captured-byte helper and native bounds helper at their frozen hashes.
- [x] Run optimized/unoptimized native checks and independent exact source review
  before proceeding; fix material findings with failing regressions/follow-up.

## 3. Freeze/run one complete offline development pipeline

Files: `run_provider.py`, `test_run_provider.py`, `freeze_candidate.py`,
`provider_policy.py`, `child_runner.py`, `atomic_files.py`,
`runtime_inventory.py` and their generated tests under ignored Prototype.
Interfaces: pin all input/config/executable bytes; completion binds each exact
clip/origin/report and native source map. Identity errors abort; computational or
region unavailability is explicit and never becomes a successful quiet result.

- [x] Add generated stale-model/tokenizer/clip/report, failed-subprocess, consumed-
  output-replacement and incomplete/all36-outcome tests; observe red then green.
- [x] Freeze and independently review all executable/source/model/tokenizer/config/
  input bindings BEFORE first audio inference. No expected text/IDs/starts loaded.
- [x] Run all36 fixed clips serially under OS network denial, preserving failures,
  partial/resume identity and original frame origins. Build each fresh native map.
  Only after every outcome exists, freeze/review outputs before scoring.

## 4. Score and decide

Files: ignored separate `EvaluationFreeze/evaluate_provider.py`,
`evaluation_metrics.py`, `native_snapshot.py`, unchanged E `latency_policy.py` and
focused generated evaluator tests and immutable
result closures; tracked T04G contract/plan/report, SPEC.md and TASKS.md.
Reuse frozen E's pure event implementation; native source-v2 closed intake and
all36 geometry/code/actual-evaluator binding checks precede labels.

- [x] Test exact/late/pending/miss/quiet-unavailable and expected-seek denominators.
  Run normal/-O; freeze/review evaluator before use.
- [x] Compare all36, reproduce unchanged reports, obtain independent per-case/
  aggregate recomputation and report source/context limitations of old controls.
- [x] If insufficient, record no-go and a concrete scoped next decision. If promising,
  prospectively review full-book window/admission/overlap/checkpoint handling before
  complete maps/held comparison and actual phone integration/acceptance checks.
- [x] Update SPEC/TASKS/status/report, run affected checks and link/whitespace checks,
  obtain exact staged and fix-follow-up review, then commit T04G separately with
  behavior, commands/results, review outcome and material limitations.


Outcome: all36 clean-text outcomes and18 scorer checks complete; measured no-go.
Full-book/held/phone conditional branches were not triggered. The
[report](../reports/t04g-upgraded-local-provider.md) records immutable identities,
all denominators, recovery/format fixes, independent review and the next scoped
public-only Mac phonetic assessment. No app/phone route accepted.
