# Foreground preparation and recovery implementation plan

> **For agentic workers:** Use subagent-driven-development for T07. Independent exact-change review and one detailed task commit are required. The owner has authorized automatic task progression; do not stop for another planning approval.

**Goal:** Prepare an imported pair with the existing native components, durable
per-window/stage recovery, and honest Start/Pause/Resume/Cancel controls.

**Architecture:** One foreground coordinator per repository owns one active job.
Keep lifecycle decisions platform-neutral, persisted job/artifact identity small,
and native source extraction/Apple speech/resource/lifecycle adapters separate.
Use the current `TranscriptCheckpointStore`, `CheckpointedTranscription`,
`MatchingSourceProjection`, `AlignmentPipeline` and `LibraryRepository` rather
than the DEBUG benchmark runner. Publish the validated map and terminal job
state together. Full accuracy remains explicitly experimental.

**Tech stack:** Swift6/iOS26+, SwiftUI/Observation, current pinned local modules,
Readium3.11.1 and existing Apple speech provider. No new model/dependency/service.
**Spec:** [SPEC.md](../../SPEC.md), R02/R05/R08 and A02/A11; approved experimental
workflow. Dependencies T05/T06/D05 are complete at base23a7bd5.

## Global constraints

- Full preparation precedes synchronized use. No job auto-start on import/relaunch.
- One preparation job runs at a time. Foreground is the baseline; backgrounding
  safely interrupts work. No silent/background audio or continued-task workaround.
- Completed audio windows retain original times, are reused after restart, and
  cannot be duplicated. Resume verifies source hashes, versions and provenance.
- Preserve full source mappings/IDs; compact matching source is a distinct format.
  Keep64MiB source/map input bounds and existing matching/accuracy semantics.
- Keep originals, private text/transcripts/HTML and reading history out of Git,
  logs and screenshots. Errors are fixed codes with useful user-facing messages.
- Preserve independent session fields and any older validated map while preparing.
  Late/cancelled callbacks cannot publish stale progress/maps or restart work.
- Pause/resume preserves completed work; cancel a new job clears partial derived
  artifacts and retains sources/progress. Retrying never silently starts the
  whole audiobook when compatible checkpoints exist.
- Per-stage/window commits are atomic and recoverable. Incomplete/corrupt work is
  discarded/quarantined only within the owned current processing namespace.
- Respect serious/critical thermal pressure, low space and actual write failures.
  Restore keep-awake state on every exit. Model download needs an explicit action.
- Phone is away as of2026-11-17. Finish Mac/simulator implementation/review, then
  leave required physical checks pending and proceed to T06A if still unavailable.
  Do not start the owner's full47-hour job as a test or claim phone/full-job fit.

## Workspace and ownership

Reuse the existing clean managed worktree
`/Users/zac/.codex/worktrees/02b9/booksync`, now `codex/preparation-recovery` from
23a7bd5. The original c48e656 branch remains preserved. Main implementation is
clean at23a7bd5; after a reviewed task commit it can fast-forward to this branch.
Shared cached dependencies/ignored public/private media remain in the main
checkout. Baseline at the identical base passes203 native tests and signed iOS
build. Do not repeat unchanged baselines or alter machine-wide tools.

Worker owns production code/tests/project/package references for this task:
`BookSync/Preparation/PreparationCoordinator.swift`, small job/artifact/native
adapter files under `BookSync/Preparation/`, optional pure lifecycle under
`BookSync/Core/Preparation/`, `BookSync/Features/Preparation/`, integration in
`Features/Library/LibraryView.swift`, narrow required `Storage/` APIs/tests,
and focused preparation/core/hosted tests. Root owns spec/tasks/README/plan/report,
phone setup, acceptance and review/commit. No edits to PublicationLoader/archive
compatibility or matcher algorithms; T06A is separate. Do not undo others' edits.

### Task 1 (T07): Serial preparation, durable recovery and controls

**Existing interfaces**

```swift
let record = try await repository.load(id)
let sources = try await repository.sourceURLs(id)
let session = try await PublicationSession.open(file: sources.book)
let source = try MatchingSourceProjection(bookSHA256: record.book.sha256,
    indexingSeconds: seconds, sentences: session.sentences)
let windows = try TranscriptionWindows.plan(duration: record.duration) //300s/5s
let store = try TranscriptCheckpointStore(root: checkpointRoot, identity: identity)
try await provider.prepareAssets(allowDownload: false)
let counts = try await CheckpointedTranscription.run(source: sources.audio,
    windows: windows, store: store, provider: provider, scratchRoot: scratchRoot,
    progress: progress)
let result = try await AlignmentPipeline.run(index: index,
    provenance: provenance, store: store)
```

`JobSnapshot` already stores status/stage/version/provider/checkpoint identity,
completed/total windows, elapsed and error code. `SessionSnapshot` must survive
job updates unchanged. Repository `update` uses expected revision; map publication
already validates hashes/provenance/index and atomically swaps an immutable map
reference. Add the smallest compatible storage boundary needed for durable
processing paths, job-only updates and atomic map+terminal-state publication.
Keep current callers source-compatible. Processing outputs belong in Application
Support, not disposable Caches/Scratch that startup can discard. Regenerable
transcripts/scratch may be backup-excluded; published maps retain T05 policy.

**Required behavior**

- [x] Write focused lifecycle/recovery tests first. Demonstrate behavioral failures
  for incomplete-stage recovery, checkpoint reuse, cancel/late callback guards,
  old-map/session preservation, and atomic final publication where practical.
  A missing-type compile error is not reported as behavioral RED.
- [x] Implement a small typed lifecycle/identity representation. Persist source
  fingerprints, duration, current provider/window/source-index/pipeline versions
  and stage artifact fingerprints; reject stale/incompatible data. Recovery of
  active persisted jobs becomes interrupted and never silently starts work.
- [x] Expose explicit Start/Resume/Pause/Cancel actions. A second job cannot run
  alongside the first. Await cancelled child work before releasing ownership or
  deleting its artifacts; guard async work by run generation. Load fresh record
  state/CAS or use an actor-owned job update so independent progress is preserved.
- [x] Extract with native publication policy; write a compact source checkpoint
  atomically and verify it before reuse. Build `BookAnchorIndex` away from UI.
  Preserve the original full rendering/source mapping path. Hash source files
  with bounded reads and bind every derived artifact to the actual source pair.
- [x] Preflight installed English assets without automatic download. If missing,
  show a clear explicit download action; no microphone permission. Use existing
  Apple provider for serial bounded windows and its in-flight thermal/cancel
  handling. Preserve finalized envelopes, recover only corrupt/incomplete output,
  clean stale scratch on reopen and checkpoint per completed window/stage.
- [x] Align only after every expected window is complete. Reuse the unchanged
  bounded pipeline and validate the complete map against index/provenance. Use
  `ready`, `readyWithGaps` or `needsAttention` honestly; label results Experimental
  alignment and preserve gaps. Commit map+terminal job state atomically. If crash
  precedes publication, resume from safe outputs; keep any previous valid map.
- [x] Add minimal native preparation/status UI from book details and truthful
  library statuses. Show stage, completed/total original audio, elapsed, progress,
  errors and actions. No fake reader/player buttons. ETA may be omitted; if shown,
  derive from measured fresh work and label its stage/uncertainty. Explicit
  keep-awake control restores prior idle-timer state. Background/serious heat/low
  space safely pause or interrupt with an actionable reason, never success.
- [x] Test the real orchestrator/persistence/alignment with generated sources and
  narrow fake speech/fault/resource boundaries. Cover failures at extracting,
  audio setup, transcription, alignment and validation/publication; reopen with a
  new coordinator, verify completed envelopes unchanged and no duplicate spans.
  Include cancellation after checkpoint, incompatible source/provider/version,
  resource pause, preserved older map/session, one-job ownership, and stale events.
  Simulated/model/provider checks remain distinct from physical ASR/thermals.
- [x] Run focused and full affected native tests, hosted simulator integration,
  and iOS build. Inspect generated-only preparation UI where available. Use
  ordinary developer tools and fixed result/log paths; no controller/receipt/proof
  framework or private ASR runs. Record exact selected tests/counts and warnings.
- [x] Freeze code and write implementation report under this plan's ignored SDD
  workspace, including APIs, artifact policies/identity, recovery checks, test
  commands/counts and limitations. Independent read-only review covers exact
  code/tests/config/docs; material fixes require affected checks and re-review.
- [x] Root runs required physical short public-sample preparation/interruption/
  reopen checks once the phone returns. Keep T07 unchecked if those are pending;
  don't replace physical evidence with mocks. If absent, park only device
  acceptance and progress to the owner-requested T06A investigation separately.
- [x] Confirm deliverable/acceptance checks pass, update T07, and prepare the
  detailed task commit for final exact review. The commit and fast-forward of
  main implementation are the next actions after approval.

## Execution rulings

The owner-approved SPEC already defines this subsystem and authorizes advancing
without another input gate. This plan implements that scope, using the existing
pipeline rather than adding accuracy research or a new processing system. API
and file-layout decisions may be refined with evidence, recorded in the ledger;
material scope changes require root review. No commit by the worker and no
subagent delegation by the worker. Root retains required independent review.
