# One-book synchronized reading/listening implementation plan

> **For agentic workers:** Use subagent-driven-development task by task, with an independent read-only review before each commit. The owner approved execution; do not request another planning handoff.

**Goal:** Open Alice, play its actual audiobook, highlight narration and switch
between reading and listening at corresponding positions.

**Architecture:** Reuse the Swift alignment pipeline and completed Apple
transcription checkpoints. A small DEBUG loader supplies a real PublicationSession,
local audio URL and validated AlignmentMap. A pure coordinator drives a thin
AVPlayer/Readium demo screen. Keep research controllers and production-library
infrastructure outside this path.

**Tech Stack:** Existing Swift6/iOS26+ project, Readium3.11.1, SwiftSoup2.14.4,
AVFoundation and SwiftUI. Xcode27.2 is installed. No dependency changes.

**Spec:** [SPEC.md](../../SPEC.md), approved one-book demonstration and R03–R07.

## Global constraints

- English, unabridged, DRM-free reflowable EPUB plus one local MP3/M4B.
- Full preparation before synchronized use; reuse all saved transcript windows.
- Original source locations and original audio timestamps; no percentage mapping.
- Explicit unmatched results; no gap jumping, false accuracy claims or label edits.
- One progress authority; programmatic reader movement never seeks audio.
- Keep books/transcripts/maps outside Git; keep Readium trace logging disabled.
- Independent exact code/test/config/docs review before each task commit.
- These demo tasks do not accept the full feasibility route or complete T05–T12.

## D01: Prepare and load Alice

**Files:** create `BookSync/Demo/DemoBookLoader.swift`, focused tests under
`BookSyncTests/Demo/`, `docs/reports/d01-demo-pair.md`; update Xcode references,
README, SPEC and TASKS. Root owns planning/tracking documentation; worker owns
loader/tests/project references. Do not touch Python prototype folders.

**Interface:** `@MainActor DemoBookLoader.loadAlice() async throws -> LoadedDemoBook`.
`LoadedDemoBook` contains `session: PublicationSession`, `map: AlignmentMap` and
`audioURL: URL`. It is DEBUG-only and consumes app-owned existing sample files.

- [x] Add focused behavior tests for cancellation/missing input and artifact/index
  mismatch using generated fixtures. Reuse existing map/checkpoint tests instead
  of duplicating their validation. Do not require public media for default tests.
- [x] Implement the loader through `AlignmentBenchmark.run(.publicAlice)` directly;
  never call `TranscriptionLabModel.start` or prepare speech assets. Open the
  publication, build `BookAnchorIndex(sentences: session.sentences.map(AlignmentSentence.init))`,
  verify bounded map bytes and report digest, then `AlignmentMap.decode` with the
  report provenance and actual source index. Verify media/source identity.
- [x] If the running OS no longer resolves the saved checkpoint identity, fail
  explicitly; only adapt manifest-derived identity reuse if that blocker occurs.
  Never rewrite old provider provenance or silently transcribe again.
  The real simulator check reproduced this blocker: saved provider24B119 versus
  current simulator24B8117. Add a minimal optional explicit saved-root path to
  preparation, validating its original manifest/audio/plan/namespace/identity.
  Alice's known root is `TranscriptionBenchmark/db2903f543b34021aaff7f34c5ff591a35b2a48c8572e5391dc576f53711a18c`.
  Retain the old provider in new map provenance; do not search arbitrary folders.
- [x] Generate a fresh Mac map from existing complete inputs with an ignored job:

  ```json
  {"epub":"../T04-PublicSamples/alice.epub","audio":"../T04-PublicSamples/alice.mp3","sourceIndex":"../T02A-SourceIndexV2-Frozen/alice/index-v2.json","checkpoints":"../T04-PublicSamples/alice.transcript","output":"prepared"}
  ```

  Save under `LocalReports/AliceDemo/job.json`, then run
  `swift run --jobs 2 BookSyncAlignmentLab LocalReports/AliceDemo/job.json` with
  the repository cache settings in README. No labels/evaluation arguments. Output
  is create-only; all34 windows must validate before map publication.
- [x] Build the app/hosted test bundle, run focused tests where available, report
  exact commands/results and limitations. Review all changes and commit D01.

## D02: Pure progress authority

**Files:** create `BookSync/Alignment/SyncProgress.swift` and
`BookSyncTests/Alignment/SyncProgressTests.swift`; report `d02-sync-progress.md`.
The existing SwiftPM alignment target includes these directories automatically.

**Interface:** public `SyncProgress`, initialized with an `AlignmentMap`, with
read-only state and `mutating handle(_ event: SyncEvent) -> [SyncEffect]`.
Events represent user selection, Listen/Read, actual audio position, audio seek,
pause, browsing, Return to narration and revisioned async completion. Effects
request pause/play, revisioned seek, display/clear highlight and reader navigation.
The implementation defines concrete event/effect associated values once; D03
consumes that API. Keep AVPlayer/Readium out of this file.

- [x] Use generated two-sentence maps with a genuine gap for transition tests:

  ```swift
  // Reading a different mapped sentence chooses its start, without autoplay.
  // Read during playback retains exact 12.75s; Listen without navigation resumes it.
  // A later explicit read selection supersedes 12.75s with that sentence's start.
  // Audio time in a gap clears highlight and keeps actual time, without seeking.
  // Programmatic follow and stale completions never become read navigation.
  ```

- [x] Implement one authority and revision per superseding user action. Preserve
  backward seeks and raw positions. Suppress audio-position effects while an
  applicable seek is pending; failed/stale completions cannot start playback.
- [x] Manual browsing while listening suspends follow and retains audio authority;
  explicit Read/continue action changes authority. Return to narration resumes
  following the current actual audio position.
- [x] Run focused then complete pure Swift tests from README. Review/commit D02.

## D03: Visible reader and real player

**Files:** `BookSync/Demo/` view/model/player/navigator wrapper; minimal app entry;
targeted `PublicationSession.swift` and `PreciseSentenceScript.swift` changes;
hosted tests and Xcode references; README/report `d03-one-book-demo.md`.

- [x] Verify new AVPlayer/Readium calls against installed SDK/official source.
  Use real player time, bounded periodic updates, zero-tolerance revisioned seeks,
  observer cleanup, item failure/end and interruption/headphone handling without
  automatic resume. No background/remote-control feature work here.
- [x] Embed the existing navigator. Add a separate clear-highlight operation and
  following update that does not reset the resource to progression0 per tick.
  Navigate only on sentence/resource change; keep exact DOM-range verification.
- [x] Resolve explicit settled page position through sentence range geometry;
  do not use rendered offsets, quote search or generic element locators as sentence
  IDs. Unresolved pages remain unsynchronized. Distinguish programmatic/layout
  callbacks from genuine user intent. Preserve gesture browsing/follow suspension.
- [x] Connect D02 effects to real adapters, rejecting stale completion revisions.
  Provide Play/Pause, ±15s, Read/Listen, page navigation and Return to narration.
  Display Experimental alignment, preparation/failure state and gap status.
  Offer an explicit first-mapped-passage action to make the demo easy to start;
  do not silently skip the book's unmapped front matter or audio introduction.
- [x] Add a DEBUG entry from ContentView and optional `--book-demo` launch. Preserve
  the existing transcription-lab entry; no sample download or retranscription.
- [x] Run pure and targeted real-navigator checks; build app/hosted tests. Install
  and exercise on an available simulator/phone, recording exactly what ran.
  Physical listening/latency checks require the actual phone; leave unavailable
  checks pending rather than substituting mocks. Review/commit D03.

Verified simulator evidence and independent review are recorded in the
[D03 report](../reports/d03-one-book-demo.md). The owner confirms basic phone
playback, advancing highlighting and both reading/listening switches. Physical
gesture/route/interruption behavior and measured visible latency remain pending.
This completion does not accept the alignment-accuracy or production-route gates.

## Execution notes

Work in the existing owner-requested directory on `codex/implementation`, preserve
uncommitted T04Q documentation/evidence and keep it marked incomplete/parked.
No worktree move or machine-wide setup. Use normal Swift/Xcode commands; if the
tool sandbox prevents their build processes, request the necessary outer tool
escalation directly. Do not build another supervisor or approval framework.
