# BookSync implementation task list

Status: T00–T03 implemented and verified; T04 next, 2026-11-12.
Product contract: [SPEC.md](SPEC.md).
Contributor instructions: [AGENTS.md](AGENTS.md).

**Goal:** Build a personal-use iPhone reader/player that prepares an EPUB and its
audiobook locally and synchronizes sentence-level progress with live highlighting.

**Architecture:** Native Swift/SwiftUI app; an EPUB adapter and audio adapter;
replaceable local transcription; pure alignment and progress-coordination logic;
durable preparation jobs and local storage. Prove alignment before the main build.

**Candidate stack:** Swift, SwiftUI, Readium Swift Toolkit, AVFoundation,
SpeechAnalyzer/SpeechTranscriber, SwiftData, and versioned local artifact files.
Versions and exact interfaces are established in T01–T04, not assumed tested here.

## Tracking rules

- `[ ]` means incomplete; `[x]` means the stated deliverable was verified.
- Each task has a stable ID, dependencies, requirements, scope, and acceptance.
  Record a short evidence note beneath a completed task: commands/results,
  report path, device/OS, and any relevant limitations. Keep private media out of
  those notes. A blocked task stays unchecked with its blocker recorded.
- Check off implementation subtasks only after their own checks pass; check off
  the parent only after all its acceptance criteria pass.
- Execute tasks in dependency order. Work inline by default and continue to the
  next task when no owner input is needed. The owner requires a separate detailed
  Git commit for each completed task, including the task ID, changes, verification,
  and limitations. Include task tracking in that task's commit. No publishing or
  distribution is authorized or required by this backlog.
- Before each task commit, obtain an independent subagent review of all proposed
  changes, including code, tests, configuration, and documentation. Fix material
  findings, rerun affected checks, and have the reviewer check those fixes. Record
  the review result with task evidence; do not substitute self-review.
- This is an initial milestone/task backlog, not a claim that API-level design is
  finalized. Record concrete interfaces and fixture schemas in the feasibility
  deliverables before implementing their consumers. Refine affected tasks when
  evidence changes the plan; keep SPEC.md consistent.

## Global constraints

- Personal use, iPhone first; primary test device is the owner's reported iPhone
  15 Pro / iOS 27.2. Validate that environment and toolchain in T01.
- Proposed deployment target: iOS 26.0; verify compatibility before adoption.
- English, unabridged, DRM-free reflowable EPUB 2/3 plus one MP3/M4B per pair.
- Sentence-level switching and live highlighting; no word-level scope.
- Full preparation before synchronized use; independent modes may work earlier.
- On-device processing first; no automatic content uploads or initial backend.
- Durable source locations and original audio timestamps; no global percentage
  matching, silent gap jumping, or background-audio preparation workaround.
- File lists describe intended outputs; checked items and linked verification
  records determine current implementation status.

## Milestone 0 — Establish feasibility

- [x] **T00 — Establish the initial planning baseline**
  - Deliverable: root `AGENTS.md`, `SPEC.md`, and `TASKS.md`.
  - Evidence: owner decisions captured through the planning conversation; documents
    reviewed for linked requirements, dependency order, scope, and tracking status.
  - This checks off documentation creation only, not owner approval of every
    proposed default or any app functionality.
  - Commit: `c523d64` — planning baseline.
  - Independent review: T00 staged documents approved after correcting the T03/T04
    no-go dependency; no material findings remain. Local document links and
    `git diff --cached --check` verified before the planning-baseline commit.

- [x] **T01 — Establish a buildable device test harness**
  - Depends on: T00. Covers: platform assumptions; feasibility environment.
  - Planned files: `BookSync.xcodeproj/`, `BookSync/App/BookSyncApp.swift`,
    `BookSyncTests/`, `README.md`, `.gitignore`, `docs/decisions/platform.md`.
  - [x] Confirm the installed Xcode/SDK, phone OS, device connection, Developer Mode,
    and signing route. Record any mismatch with the reported device/OS and resolve
    deployment compatibility before hardcoding it. Do not change global tool
    selection incidentally; document local `DEVELOPER_DIR` usage if needed.
  - [x] Create the smallest native iPhone app and meaningful unit-test target;
    validate a pure test harness and an actual device launch. Keep signing secrets,
    derived data, and personal media out of source control.
  - [x] Pin the candidate EPUB dependency; record its minimum OS/toolchain and
    license. Document exact project/scheme/destination build/test commands in README.
  - Acceptance: reproducible simulator build/test and a physical-phone launch;
    actual SDK/compiler/dependency versions and signing limitations recorded.
  - Progress: core tests, simulator build/tests, final signed-device builds, and
    physical installation pass. Readium 3.11.1 and its transitive revisions are
    locked; notices are bundled; personal signing configuration is ignored.
  - Physical launch: owner trusted the signing account, opened BookSync on the
    iPhone 15 Pro / iOS 27.2, and confirmed the expected “No books yet” screen.
  - Independent review of code/configuration/notices passed with no material
    findings. A minor README status correction was fixed and re-reviewed. Final
    launch-evidence review approved the task commit with no remaining findings.
  - Commit: `8179114`. Evidence: [platform.md](docs/decisions/platform.md).

- [x] **T02 — Prove reversible EPUB sentence locations**
  - Depends on: T01. Covers: R03, R05, R07; locator feasibility.
  - Planned files: `BookSync/Publication/`, `BookSyncTests/Publication/`,
    `BookSyncTests/Fixtures/EPUB/`, `docs/decisions/publication.md`.
  - [x] Create redistributable EPUB fixtures with chapters, inline markup, Unicode,
    paragraph/sentence boundaries, repeated prose, and a text-only passage.
  - [x] Open/render a publication with the candidate navigator; extract reading-order
    prose, segment English sentences, and retain original source ranges while
    normalizing separate matching tokens.
  - [x] Define sentence IDs, serialized locator/source-range schema, and a publication
    adapter contract; prove resolve, navigate, and decorate for a selected sentence.
  - [x] Restore the same sentence after text-size/orientation changes and reopening;
    distinguish genuine page navigation from programmatic/repagination events.
  - Acceptance: fixture assertions recover original text and correct repeated-text
    occurrence; device demonstration highlights and restores a sentence reliably.
  - Verified on Mac, simulator, and physical iPhone 15 Pro / iOS 27.2: EPUB 2/3
    fixtures, reversible DOM
    source records, exact repeated-text highlights, actual scene rotation, font
    reflow, reopening, and user/programmatic event separation. Complete hosted
    suites: 11 tests passed, 0 failures/skips on each iOS destination. Four final
    physical-device native reader captures show the correct visible highlights.
  - Independent review findings were fixed and re-reviewed. The final staged review
    outcome is recorded in the T02 commit message. Evidence, reproduction commands,
    and prototype limits: [publication.md](docs/decisions/publication.md).
  - Commit: `2558d89`.

- [x] **T03 — Benchmark local timed transcription on long audio**
  - Depends on: T01. Covers: R02, R04, R05; transcription feasibility.
  - Planned files: `BookSync/Audio/AudioDecoder.swift`,
    `BookSync/Preparation/Transcription/`, `BookSyncTests/Transcription/`,
    `docs/decisions/transcription.md`, `docs/reports/transcription-benchmark.md`.
  - Verified: local English assets, timed MP3/M4B output, bounded decoding,
    immutable checkpoints, explicit overlap gaps, and native decode/analyzer
    cancellation. The eight-hour source completed 96 windows after a thermal
    pause/resume; a new app process restored all 96 envelopes unchanged. Fresh
    Airplane Mode processing passed, and private/model test flags were disabled.
    Mac: 40 passed. Simulator: 41 passed, 6 intentional physical/private skips.
    Phone: 47 passed, 0 failures/skips; disabled-plan check: 1 passed, 5 skipped.
    Independent findings were fixed and re-reviewed; final exact staged review
    outcome is recorded in the task commit message. Evidence and limitations:
    [transcription.md](docs/decisions/transcription.md),
    [benchmark record](docs/reports/transcription-benchmark.md).
  - [x] Define a provider-neutral timed-segment/window contract. Probe runtime
    device/English support, model install progress, and file-only permission needs.
  - [x] Decode MP3 and M4B into bounded supported audio windows; preserve source
    time through resampling and overlaps. Include silence and window-boundary
    sentences in synthetic tests.
  - [x] Implement Apple's local provider candidate, finalize results, deduplicate
    window overlap, and checkpoint timed results. Show one stop/restart without
    transcript duplication or shifted timing.
  - [x] Run a short sample and an 8+ hour file on the target phone. Record processing
    duration, real-time factor, peak app memory, disk use, thermal behavior, and
    battery/charging conditions. Verify airplane-mode use after model installation.
    If a capability check or reproducible engine failure prevents a run, record
    that failure and the attempted recovery instead of claiming successful output.
  - Acceptance: a reproducible capability/permission and benchmark report covering
    both formats, including timed output and the bounded long-file run when the
    provider supports them, or explicit infeasibility evidence where it does not.
    T03 is an experiment whose documented no-go result may feed T04; it does not
    certify that the local provider works. Report measured limitations instead of
    inventing a speed target.

- [ ] **T04 — Prove alignment and make the local-processing decision**
  - Depends on: T02, T03. Covers: R05; SPEC §7 feasibility gate.
  - Planned files: `BookSync/Alignment/`, `BookSyncTests/Alignment/`,
    `BookSyncTests/Fixtures/Alignment/`, `docs/decisions/alignment.md`,
    `docs/reports/alignment-feasibility.md`.
  - [ ] Establish labeled development/held-out fixture formats with sentence IDs,
    manual audio start times, main-narration denominator, and explicit gaps. Keep
    copyrighted/personal full books outside the repository.
  - [ ] Implement unique-anchor discovery and bounded sequence matching with context,
    monotonicity, confidence classification, and unmatched ranges. Define immutable
    map schema and lookups for sentence-to-time and time-to-sentence.
  - [ ] Test ASR errors, minor wording differences, repeated phrases, audio-only
    introductions, omitted text, wrong books, and final-chapter drift. Calibrate
    thresholds on development data without tuning to the held-out results.
  - [ ] Evaluate at least three matched pairs, both formats, one 8+ hour book, and
    60 held-out anchors per pair. Report correct-sentence coverage, trusted timing
    error, false matches, runtime/memory, and source-locator correctness.
  - [ ] Evaluate SPEC §7 targets: ≥95% correct sampled-main-narration sentence
    coverage (uncertain/unmatched anchors count as misses); ≥95% trusted anchors
    within two seconds; no trusted wrong-book or
    wrong-chapter result in the adversarial suite; successful long and resumed runs.
  - [ ] Record go/no-go and freeze validated adapter/map contracts. If targets fail,
    perform one bounded local improvement and rerun unchanged held-out criteria;
    then propose another local engine or a scoped service pivot if still inadequate.
  - Acceptance: reproducible report and explicit evidence-based decision. Main app
    milestones remain blocked if there is no accepted feasible processing route.

## Milestone 1 — Own the files and persisted state

- [ ] **T05 — Implement durable library and artifact storage**
  - Depends on: T04 with a feasible route. Covers: R01, R02, R08.
  - Planned files: `BookSync/Library/`, `BookSync/Storage/`,
    `BookSyncTests/Storage/`, `docs/decisions/storage.md`.
  - [ ] Define persisted pair/job/session models, versioned artifact manifests,
    relative paths, fingerprints, source/map compatibility checks, and backup policy.
  - [ ] Implement transactional small-record updates and atomic artifact writes with
    incomplete-write recovery; distinguish durable outputs from scratch/cache data.
  - [ ] Add schema-version migration/invalidation behavior and startup reconciliation
    for missing files, interrupted writes, and orphan staging.
  - Acceptance: relaunch/injected-write-failure tests preserve valid state; changed
    source hashes or incompatible versions cannot return a stale alignment map.

- [ ] **T06 — Implement validated two-file import**
  - Depends on: T05. Covers: R01, R09; A01.
  - Planned files: `BookSync/Import/`, `BookSync/Features/Import/`,
    `BookSyncTests/Import/`.
  - [ ] Add system picker/review flow, copy progress, metadata display, display-title
    editing, streaming fingerprints, and identical-pair detection.
  - [ ] Validate container/decodability, encrypted/protected or fixed-layout content,
    available space, safe EPUB extraction, and publication-local resources.
  - [ ] Commit only after both files validate; release security-scoped access and
    clean staged copies on cancellation, provider failure, low space, or relaunch.
  - Acceptance: local Files and a provider-backed file import succeed on device;
    simulated failures leave no usable partial pair. Originals remain byte-identical.

- [ ] **T07 — Implement preparation orchestration and recovery**
  - Depends on: T05, T06. Covers: R02, R05, R08; A02, A11.
  - Planned files: `BookSync/Preparation/PreparationCoordinator.swift`,
    `BookSync/Preparation/PreparationJob.swift`,
    `BookSync/Features/Preparation/`, `BookSyncTests/Preparation/`.
  - [ ] Connect the proven extraction/transcription/alignment components to a serial
    job state machine with stage metrics and full-before-sync publication.
  - [ ] Implement atomic window/stage checkpoints, pause/resume, cancellation,
    retry, stale-version invalidation, and thermal/low-space handling.
  - [ ] Present progress, elapsed time, model requirements, resumable interruptions,
    an explicit keep-awake option, and honest ETA behavior.
  - [ ] Preserve independent progress during jobs and an old valid map during
    reprocessing; publish ready/readyWithGaps/needsAttention atomically.
  - Acceptance: forced termination and injected failures at each stage resume from
    safe outputs; cancelled new jobs clear partial outputs without losing sources.

## Milestone 2 — Read and listen independently

- [ ] **T08 — Build the local library and pair details screens**
  - Depends on: T05, T06, T07. Covers: R01, R02, R09.
  - Planned files: `BookSync/Features/Library/`, `BookSync/Features/PairDetails/`,
    `BookSyncUITests/LibraryTests.swift`.
  - [ ] Show pairs, covers/title fallback, last use/mode, chapter/progress, and
    preparation status. Link import, preparation, reader/player, and details.
  - [ ] Show separate preparation/coverage/completion indicators; expose retry,
    storage usage, and actionable errors without exposing pipeline jargon.
  - Acceptance: library state survives relaunch; empty, preparing, ready, gap,
    and failed entries display the correct actions and independent-use status.

- [ ] **T09 — Build the standalone EPUB reader**
  - Depends on: T02, T05, T06. Covers: R03, R09; part of A08, A12.
  - Planned files: `BookSync/Features/Reader/`, `BookSyncTests/Reader/`,
    `BookSyncUITests/ReaderTests.swift`.
  - [ ] Embed the proven navigator; add page turns, TOC, text size, themes, and
    restoration from a persisted source locator.
  - [ ] Emit user-settled reading anchors and explicit sentence selections with
    event origins. Suppress progress events from layout/restoration/navigation.
  - Acceptance: actual publication content renders; inline/repeated-text locators
    survive font/orientation changes and reopen. Reading works before preparation.

- [ ] **T10 — Build the standalone audio player**
  - Depends on: T03, T05, T06. Covers: R04; part of A07.
  - Planned files: `BookSync/Audio/AudioPlayer.swift`,
    `BookSync/Features/Player/`, `BookSyncTests/Audio/`.
  - [ ] Implement playback state, seek completion ordering, skips, rate presets,
    chapters when present, original-media time reporting, and position persistence.
  - [ ] Provide compact and full player views; handle corrupt/missing media without
    marking the pair's transcription or alignment valid.
  - Acceptance: MP3 without chapters and M4B with chapters play, seek, retain speed,
    and restore independent position; speed changes do not alter source timestamps.

## Milestone 3 — Synchronize and highlight

- [ ] **T11 — Implement the progress authority coordinator**
  - Depends on: T04, T05, T09, T10. Covers: R06, R08; A03, A04, A08.
  - Planned files: `BookSync/Progress/`, `BookSyncTests/Progress/`.
  - [ ] Implement an event reducer with explicit authority/origin/revision, raw
    positions, mapped sentence, retained exact audio time, and pending read target.
  - [ ] Connect read-to-listen seeks and listen-to-read navigation/pause with feedback
    suppression. Ignore stale completions and preserve backward movement.
  - [ ] Persist the session atomically; save periodic playback within five seconds
    and immediately at completed seeks, pauses, mode switches, and lifecycle events.
  - [ ] Reconcile pre-preparation independent positions through an explicit first
    synchronized-position choice after the map becomes available.
  - Acceptance: deterministic event-sequence tests cover every SPEC R06 table row,
    rapid switching, stale events, replay/backtracking, restart, and typography
    changes; device switches reach the expected sentence without autoplay in Read.

- [ ] **T12 — Add live sentence highlighting and following**
  - Depends on: T11. Covers: R07; A05.
  - Planned files: `BookSync/Features/Reader/NarrationFollower.swift`,
    `BookSyncTests/Reader/NarrationFollowerTests.swift`,
    `BookSyncUITests/SynchronizationTests.swift`.
  - [ ] Resolve the current sentence from actual player time, decorate its source
    range, and follow across pages/chapters. Clear highlighting in unmapped spans.
  - [ ] Suspend following when the user browses; add Return to narration and explicit
    Continue from this sentence behavior. Avoid hidden-reader work on each tick.
  - Acceptance: device playback/seek/rate changes highlight the correct sentence;
    manual browsing leaves audio authoritative and never creates a seek loop.

- [ ] **T13 — Implement gap handling and alignment recovery UI**
  - Depends on: T07, T11, T12. Covers: R05, R06, R07; A06.
  - Planned files: `BookSync/Features/AlignmentStatus/`,
    `BookSyncTests/Progress/UnmappedPositionTests.swift`.
  - [ ] Present readyWithGaps and needsAttention with specific next actions and
    separate raw versus last trusted counterpart locations.
  - [ ] At an unmapped switch, offer staying in mode, clearly labeled independent
    position, or an explicitly chosen trusted passage; never silently choose one.
  - [ ] Expose retry preparation and source-file guidance for broadly mismatched
    pairs. Do not add a manual alignment editor or assume every gap is an error.
  - Acceptance: intro, omission, wrong-book, and low-confidence fixtures preserve
    actual progress and cannot trigger a silent distant seek or false highlight.

## Milestone 4 — Device behavior and data lifecycle

- [ ] **T14 — Complete background audio and interruption handling**
  - Depends on: T10, T11, T12. Covers: R04, R07; A07.
  - Planned files: `BookSync/Audio/AudioSessionController.swift`,
    `BookSync/Audio/NowPlayingController.swift`, `docs/reports/device-playback.md`.
  - [ ] Configure audible background playback, Now Playing metadata and remote
    commands; route their events through the same authoritative coordinator.
  - [ ] Handle screen lock, phone/system interruption, route changes, headphone
    removal, foreground restoration, and paused-session behavior.
  - Acceptance: device checks with wired/Bluetooth routes where available preserve
    time/highlight; headphone removal pauses and interruptions do not cause an
    unexpected restart. Report any unavailable route tests.

- [ ] **T15 — Implement safe pair deletion and storage management**
  - Depends on: T07, T08, T11. Covers: R08; A10, A11.
  - Planned files: `BookSync/Library/PairDeletionService.swift`,
    `BookSyncTests/Storage/PairDeletionTests.swift`.
  - [ ] Stop work/playback before deletion, invalidate in-flight commits, remove
    all per-pair originals/derived data inside the app, and reconcile after interruption.
  - [ ] Expose per-pair sizes and remove disposable scratch data. Apply/document
    actual file-protection and backup policies without promising backup erasure.
  - Acceptance: deletion mid-transcription, seek, and map write cannot recreate a
    pair on relaunch; other pairs and source Files documents remain unchanged.

- [ ] **T16 — Validate background preparation and foreground fallback**
  - Depends on: T07, T14. Covers: R02; A02, A11.
  - Planned files: `docs/reports/background-preparation.md`; if justified,
    `BookSync/Preparation/BackgroundPreparationController.swift`.
  - [ ] Test foreground-to-background/lock behavior on the target phone. Evaluate
    supported continued-processing APIs with real transcription, progress reporting,
    expiration, and system cancellation. Do not assume GPU/engine availability.
  - [ ] Integrate only if reliable; otherwise record a foreground-only decision and
    retain the clear interrupted/resume flow. Never simulate background execution
    with silent audio or hide system-expiration failures.
  - Acceptance: documented tested capability/limits; either working supported
    continuation or a verified foreground fallback. Both must recover on return,
    and neither promises execution after force-quit.

- [ ] **T17 — Finish accessibility, privacy, and offline checks**
  - Depends on: T08–T16. Covers: R09, R08; A09, A12.
  - Planned files: relevant feature screens, `BookSyncUITests/AccessibilityTests.swift`,
    `docs/reports/privacy-accessibility.md`.
  - [ ] Check VoiceOver control names/order, native Dynamic Type, EPUB sizing,
    contrast, theme behavior, and non-color status cues; prevent narration-follow
    updates from repeatedly interrupting assistive technology.
  - [ ] Audit permissions, logs, publication scripts/remote loads, scratch/backup
    policies, and dependencies. Confirm no microphone prompt in file-only use.
  - [ ] Test missing-model offline errors, then airplane-mode full preparation and
    normal use after model installation. Verify no app content-upload path exists.
  - Acceptance: device checklist and corrective changes recorded; no private text
    in logs/fixtures and no content upload or remote EPUB fetch during normal use.

## Milestone 5 — Personal-use acceptance

- [ ] **T18 — Run end-to-end acceptance and report preparation cost**
  - Depends on: T17. Covers: all requirements; A01–A12 and SPEC §7.
  - Planned files: `BookSyncUITests/EndToEndTests.swift`,
    `docs/reports/personal-use-acceptance.md`, `README.md`, this task list.
  - [ ] Run the documented build/unit/UI checks and fixture suites. Re-run held-out
    alignment evaluation after any matching change; preserve the original targets.
  - [ ] On the target phone run import -> full preparation -> read -> listen -> read
    -> restart -> backward navigation -> deletion for MP3 and M4B pairs.
  - [ ] Verify all A01–A12 checks, including low space, mismatches, interruption,
    cancellation, storage corruption recovery, lock-screen audio, and layout changes.
  - [ ] Repeat the long-book benchmark in the integrated app. Report total wait,
    stage breakdown, time ratio, memory/disk, battery/thermals, conditions, and
    alignment quality separately. Seek owner feedback on the actual preparation
    wait before scheduling incremental-preparation optimization.
  - [ ] Document personal device install/use, model download, independent-mode/gap
    behavior, resuming preparation, backups/deletion, and known limitations.
  - Acceptance: reproducible evidence report with every criterion marked passed or
    explicitly unresolved. Do not mark this task complete while a required check
    is unresolved. Distribution is not part of this milestone.

## Deferred decisions

- A service pivot, if justified at T04, needs a separately scoped design covering
  uploads, retention/deletion, cost, authentication, and the same accuracy gate.
- Faster initial availability/incremental preparation is considered only after
  measurements and owner feedback at T18.
- Distribution, other languages, abridged editions, and cross-device features are
  outside this backlog. Do not add them as incidental prerequisites.
