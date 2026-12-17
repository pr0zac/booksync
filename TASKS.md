# BookSync implementation task list

Status: T00–T04, T04A/T04B/T04C/T04D/T04E/T04F/T04G/T04H/T04I/T04J/T04K/T04L/T04M/T04N/T04O/T04P, T02A and T02B deliverables complete.
Feasibility still has no accepted route. The owner accepts 0.5s highlight-transition
delay; T04E records a numerical no-go, 2026-11-14.
T04F and T04G record further measured no-go results. T04H records a prospective
source-policy no-go before acoustic execution. T04I resolves that prerequisite and
records a reproduced phonetic no-go. T04J completes the support audit and proves
a fixed-recipe source-policy blocker. T04K completes correspondence preflight;
T04L reproduces a complete-transcript/lexical prerequisite stop before model work.
T04M completes and reproduces the bounded public-source pronunciation lexicon.
T04N completes a reviewed prerequisite no-go: Alice/Oz partial construction passes,
but Pride exhausts the bounded preparation recipe before any round. No global
result or accuracy/route acceptance follows.
T04O's measured optimizations preserve semantics but Pride still exceeds2GiB;
the reviewed diagnostic reaches plan inventory construction. T04P completes the
reviewed representation assessment; its transient-lifetime candidate remains
unaccepted after incomplete generated verification. T04Q and its controller work
are parked. **D01–D03 deliver the owner-approved experimental one-book demo.**
Measured phone latency and gesture/route checks remain pending.
**D04 native long-book check, T05 durable storage and T06 validated Files import
pass.** The owner confirms iCloud/local import and relaunch; a native persistent
library/review shell is implemented. T07 recoverable foreground preparation now
passes short-public-sample device checks, including termination/resume and live
progress. T08 library/details and basic independent Read/Listen now pass native,
simulator, physical-device and owner checks. T09 reader controls now pass exact
source/layout, native-menu, physical-device and owner checks, including visible
confirmation after explicit sentence selection. T10 standalone foreground playback
now passes native/simulator, physical-device and owner checks. T11–T17 deliver
and verify synchronized switching, narration following, preparation recovery,
player and deletion behavior, accessibility, and offline operation. T18 is
in progress for end-to-end personal use and the integrated long-book run.
T06A current-file compatibility
passes native/simulator checks and source-matched phone Files import.
This changes development ordering,
not the full feasibility or accuracy acceptance targets.
The full feasibility route remains unaccepted. See Git history
for separate detailed task commits.
Product contract: [SPEC.md](SPEC.md).
Contributor instructions: [AGENTS.md](AGENTS.md).

**Goal:** Build a personal-use iPhone reader/player that prepares an EPUB and its
audiobook locally and synchronizes sentence-level progress with live highlighting.

**Architecture:** Native Swift/SwiftUI app; an EPUB adapter and audio adapter;
replaceable local transcription; pure alignment and progress-coordination logic;
durable preparation jobs and local storage. The approved experimental demo below
connects existing components before the full feasibility gate; the main production
milestones retain that gate.

**Candidate stack:** Swift, SwiftUI, Readium Swift Toolkit, AVFoundation,
SpeechAnalyzer/SpeechTranscriber, atomic Codable library records, and versioned
local artifact files (T05's implementation choice replaces the initial SwiftData
candidate).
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

## Immediate milestone — One-book synchronized reading/listening demonstration

Owner-approved 2026-11-16. Execute D01–D03 in order, with focused checks,
independent review and one detailed commit per completed task. These tasks are an
explicit exception to waiting for T04Q/full route acceptance. They do not complete
T05–T12 or waive their remaining requirements. Keep the unfinished research parked.
Implementation plan: [one-book demo](docs/plans/2026-11-16-one-book-demo.md).

- [x] **D01 — Load one fully prepared experimental pair**
  - Depends on: existing T02/T03/T04 Swift components; owner-approved demo scope.
  - Files: `BookSync/Demo/DemoBookLoader.swift`, focused hosted loader tests,
    project references, README and `docs/reports/d01-demo-pair.md`.
  - Reuse Alice's EPUB/audio and complete saved checkpoints. Assemble/reopen a
    fresh map without transcription, using current on-device source IDs. Verify
    source/audio/index/map provenance and bounded reads; missing or incompatible
    input fails clearly. Keep media/transcripts/derived maps out of Git.
  - Acceptance: app/hosted tests compile; focused failure checks pass; a fresh
    Swift-only Mac run validates all34 Alice windows and publishes a reopenable
    current map. Record Mac versus phone evidence separately. Opening/quality are
    distinct: no accepted accuracy or phone result is implied.
  - Verification: fresh Mac Swift-only preparation validates all 34 windows and
    reopens a current map (1,636/1,890 timed sentences, 254 unmatched; not accuracy).
    The iOS 27.2 simulator hosted suite passes 5/5, zero skips, including the actual
    prepared pair. Saved-manifest reuse fixes the reproduced OS-signature mismatch
    while retaining original provider/identity. Project plist and whitespace checks
    pass. Independent exact code/test/config/docs review approves without material
    findings; final tracking-only changes require scoped follow-up before commit.
    Physical-phone behavior remains unverified. [Report](docs/reports/d01-demo-pair.md).

- [x] **D02 — Coordinate reading and listening positions**
  - Depends on: D01 and existing validated `AlignmentMap` lookups. Covers R06/R07.
  - Files: pure progress code under `BookSync/Alignment/` and focused tests.
  - One authority, revisioned effects, actual audio time, explicit read navigation,
    exact paused-time resume, backward movement, follow suspension and clear gaps.
    Programmatic navigation never causes playback seeks; stale completions lose.
  - Acceptance: focused tests cover these transitions using generated map fixtures;
    all existing pure tests pass. No player/UI/framework code in the reducer.
  - Verification: 12 focused and 183 full pure Swift tests pass; the iOS 27.2
    simulator hosted suite passes 12/12 with no skips. Independent review found a
    same-sentence pending Return bug and an incomplete navigation cancellation
    contract; both are corrected, regression-tested and approved in follow-up.
    Verification confirms test summaries, project plist and whitespace checks.
    Player/reader behavior remains D03 work. [Report](docs/reports/d02-sync-progress.md).

- [x] **D03 — Read, listen and highlight in the app**
  - Depends on: D01/D02. Covers demonstration portions of R03/R04/R06/R07.
  - Files: small local AVPlayer adapter, DEBUG demo view/model, SwiftUI navigator
    wrapper, targeted `PublicationSession`/sentence-script additions and tests.
  - Expose the demo from the Debug app. Play/pause/seek actual audio; follow
    mapped sentence changes, clear highlights in gaps, support Read/Listen and
    explicit reading/page actions plus Return to narration. Resolve viewport
    anchors from original DOM ranges, never repeated-text search or page ratios.
  - Keep Readium logging disabled; release player observers and audio resources.
    Label experimental alignment and failures clearly. No library, import flow,
    new transcription or background/remote-control expansion in this task.
  - Acceptance: pure tests and app/hosted build pass; real navigator tests verify
    highlight/clear and user/programmatic event separation. Record a simulator or
    phone end-to-end demonstration, and explicitly leave any unavailable physical
    listening/visible-latency checks pending. Full acceptance remains separate.
  - Verification: the real Alice/AVPlayer/Readium simulator demonstration covers
    natural sentence-boundary highlighting against exact DOM ranges, Read/Listen,
    exact paused-time resume, explicit page selection and newer-action ordering.
    Final Alice/audio suite: 9 passed, 0 failed/skipped. Corrected reader suite:
    5 passing cases, 1 public-sample skip, 7 passing parameter executions;
    cached-view clear and cancelled-highlight regressions also pass. All 183
    pure tests pass with unchanged pure source. Independent review resolved and
    approved pending-choice ordering, stale display and audio-session findings;
    follow-up also approved Choose→Pause/interruption supersession. Simulator
    iOS 27.2 results do not establish phone playback, accuracy or display latency.
    The final audio suite records 18 main-thread audio-session runtime warnings,
    retained as a disclosed experimental limitation. Signed generic-iOS Debug
    build and signature verification pass; deployment minimum remains iOS 26.0.
    Installed/launched on iPhone 15 Pro, iOS 27.2.1: restoring missing public
    cached media lets all34 saved windows prepare a fresh current map in 1.742s
    before publishing, without retranscription. The owner confirms audible
    narration, advancing highlighting, paused-point resume and listening from a
    newly selected reading page in a short phone trial. Full accuracy,
    gestures/routes/interruptions and measured latency remain unverified.
    [Report](docs/reports/d03-one-book-demo.md).

## Next milestone — Native large-book check and experimental app workflow

Owner-approved 2026-11-16. Check the supplied long private pair before building
the full UI. After D04, T05–T08 may proceed experimentally before full route
acceptance; complete long-book preparation follows the recoverable workflow.
Existing task IDs and full acceptance targets remain unchanged. No return to
the parked Python controller investigation is required by this sequence.

- [x] **D04 — Check native large-book reading and audio capacity**
  - Depends on: D03, the existing native reader/player and supplied private pair.
  - Files: focused hosted compatibility test, project reference,
    `docs/reports/d04-large-book-compatibility.md`, README and this status record.
  - Open/index the full EPUB and build its native matching index. Exercise exact
    source navigation across beginning/middle/end resources, and actual audio
    playback/seeking at beginning/middle/end. Record per-stage wall time and
    app-process peak resident memory with device/OS and measurement limits.
  - Private input is explicitly opt-in and remains outside Git/logs; ordinary
    generated-fixture coverage is enabled without private files. No full
    transcription, map generation or new processing framework in this check.
  - Acceptance: generated hosted check passes; record actual physical-phone
    results or a precise capacity stop and next action, keeping simulator,
    preparation, playback, correspondence and accuracy evidence distinct.
    Independent review and separate detailed task commit required.
  - Plan: [native large-book check](docs/plans/2026-11-16-large-book-check.md).
  - Verification: iPhone15Pro/iOS27.2.1 build24B156 hosted suite2 passed,0
    failed/skipped, including generated and actual private inputs. Complete source
    open/index9.2073s, matching-index construction1.6452s;35,197 sentences,
    418,276 tokens,230 indexed resources. Exact navigation3/3 and actual
    seek/play advancement3/3 pass. Main app/test-host lifetime peak423,837,696B
    (404.20MiB), excluding WebKit subprocesses. Twelve existing synchronous
    audio-session runtime warnings remain disclosed; compiler warnings/errors0.
    Independent exact review and cleanup follow-up approve the probe/privacy;
    temporary opt-in is removed and prior absence verified. Full transcription,
    alignment, accuracy and long-run capacity remain untested by this check.
    [Report](docs/reports/d04-large-book-compatibility.md).

- [x] **D05 — Assess native long-book preparation capacity on the Mac**
  - Depends on: D04/native components and owner’s explicit phone-away priority.
    The assessment ran while T06 Files-picker checks were pending; T06 now passes.
  - Measure actual source snapshot/index encoding, size/decode limits, memory and
    bounded original-audio decoding on the supplied private pair. Use current
    native Swift code; keep private artifacts ignored and numeric diagnostics.
  - Implement only a reproduced, bounded compatibility-preserving fix, with
    generated regression tests and before/after component measurements. Do not
    restart the old controller/proof work, fabricate speech, or run a full job
    before its recovery prerequisites exist.
  - Acceptance: reviewed measured Mac assessment or precise stop/next prerequisite,
    separate simulator/phone/full-transcription/accuracy limits, tests appropriate
    to any fix, and a separate detailed commit. Full product gate is unchanged.
  - Plan: [native preparation capacity](docs/plans/2026-11-16-native-preparation-capacity.md).
  - Verification: actual full source input reproduces the 64 MiB
    guard failure (99,772,475 bytes). Separate compact matching input retains
    every ordered ID/href/word and provenance field in 7,992,458 bytes. Mac
    isolated decode/index peak falls from 646,660,096 to 108,625,920 bytes;
    35,197 sentences/418,276 normalized tokens remain. Full native suite 202
    tests pass; unsigned generic-iOS Debug build succeeds. Three bounded
    original-audio samples pass. Actual compact CLI reaches missing real speech
    manifest, not full alignment. Independent exact review passes spec and code
    quality with no material findings. Phone/full-job/accuracy checks remain
    separate. [Report](docs/reports/d05-native-preparation-capacity.md).
  - Integration after T06: nine D05 code/test blobs equal reviewed c48e656.
    Combined native suite203 passes; signed generic-iOS build/signature pass,
    with no compiler warnings/errors. Physical compact-input/full-preparation
    acceptance remains unverified; exact integration review precedes its commit.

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
  - Commit: `a521100`.

- [x] **T04 — Prove alignment and make the local-processing decision**
  - Depends on: T02, T03. Covers: R05; SPEC §7 feasibility gate.
  - Outcome: **completed feasibility experiment; no-go for the tested Apple
    transcription-timing route**. This check does not mean the accuracy gate passed.
    Execution plan: [alignment.md](docs/decisions/alignment.md).
    Alternative experiment: [local-timing-alternative.md](docs/decisions/local-timing-alternative.md).
    Reproducible results: [alignment-feasibility.md](docs/reports/alignment-feasibility.md).
  - All owner labels are complete. Combined held-out sets retain82/93/77 samples,
    62/62/61 distinct main sentences, and two main boundary sentences per pair.
    Every consumed positive/negative remains; independent intake/minimality review
    passed. Original exports and both separately frozen candidates stay preserved.
  - First frozen candidate:53/62Alice,57/62Oz,56/62Pride correct. Its single bounded
    seam improvement:56/62Alice,58/62Oz,57/62Pride. Every pair still fails95%coverage;
    trusted-start timing passes separately. The bounded change adds two Oz quiet
    false positives; no synchronized product default is accepted.
  - Alternative local assessment: pinned WhisperKit `small.en` completed36 public
    development excerpts on the Mac with network denied. It scores23/28 main,
    zero wrong,23/23 trusted starts within two seconds and1/8 quiet false maps;
    the descriptive Apple raw control is26/28 with0/8 quiet false maps. Independent
    recomputation found no adapter offset bug. This configuration is not selected
    for phone/full-book integration. It has no new physical-device proof.
  - Physical evidence: all205 public raw windows completed; long/interrupted/
    resumed and map-driven source highlighting/restoration checks passed. Native
    v2 maps are identical to the first evaluated maps. The bounded v3 rerun is a
    Mac result, with no fresh phone claim. Full current Mac suite123passed; iOS
    Release build passed. Prior full phone suite55tests/91passing executions with
    five intentional skips; simulator reader five executions passed.
  - Independent exact source/test review and score recomputation found no material
    findings. Final read-only review covered all 63 proposed code/test/configuration/
    documentation files; no material findings or unreviewed scope remained.
    Documentation status/restart corrections were checked in follow-up review.
    No further owner listening is currently requested. The task commit records
    the full verification commands/results and experimental limitations.
  - Planned files: `BookSync/Alignment/`, `BookSyncTests/Alignment/`,
    `BookSyncTests/Fixtures/Alignment/`, `docs/decisions/alignment.md`,
    `docs/reports/alignment-feasibility.md`.
  - [x] Establish labeled development/held-out fixture formats with sentence IDs,
    manual audio start times, main-narration denominator, and explicit gaps. Keep
    copyrighted/personal full books outside the repository.
  - [x] Implement unique-anchor discovery and bounded sequence matching with context,
    monotonicity, confidence classification, and unmatched ranges. Define immutable
    map schema and lookups for sentence-to-time and time-to-sentence.
  - [x] Test ASR errors, minor wording differences, repeated phrases, audio-only
    introductions, omitted text, wrong books, and final-chapter drift. Calibrate
    thresholds on development data without tuning to the held-out results.
  - [x] Evaluate at least three matched pairs, both formats, one 8+ hour book, and
    60 held-out anchors per pair. Report correct-sentence coverage, trusted timing
    error, false matches, runtime/memory, and source-locator correctness.
  - [x] Evaluate SPEC §7 targets: ≥95% correct sampled-main-narration sentence
    coverage (uncertain/unmatched anchors count as misses); ≥95% trusted anchors
    within two seconds; no trusted wrong-book or
    wrong-chapter result in the adversarial suite; successful long and resumed runs.
    **Coverage failed for every pair; the feasible-route gate is not achieved.**
  - [x] Record go/no-go and freeze validated adapter/map contracts. If targets fail,
    perform one bounded local improvement and rerun unchanged held-out criteria;
    then propose another local engine or a scoped service pivot if still inadequate.
    Schema1/map validation and versioned adapter contracts are retained as
    experimental contracts, without certifying synchronization accuracy.
  - Acceptance: reproducible report and explicit evidence-based decision. Main app
    milestones remain blocked if there is no accepted feasible processing route.

- [x] **T04A — Evaluate local timing and verified sentence continuity**
  - Depends on: completed T04 no-go. Covers: R05 and the unchanged SPEC §7 gate.
  - Owner clarification: keep the current sentence highlighted during brief pauses
    within it. Saved labels and previous scores remain unchanged. A0.5-second
    continuity limit is an experimental development default, not an owner choice.
  - Pinned CTC Core ML development baseline:6/28 main,0 wrong,6/6 start timing;
    14 ambiguous and11 unsupported-character whole-case failures. Its0/8 quiet
    false-map count includes six unavailable cases. Independent recomputation
    passed; this configuration is not selected for app integration. Full frozen
    source/object snapshots are preserved before further core changes.
  - Deliverable: bounded development experiment, provider/timing contract updates
    where justified, and a report in `docs/decisions/local-timing-alternative.md`.
  - Continuity development:26/28 correct,0 wrong,26/26 starts within two seconds,
    0/8 quiet lookups;665 typed bridges preserve all original timed spans, starts
    and source coverage. The frozen unchanged-label comparison remains56/62,
    58/62,57/62 main. Voice-absence lookups are separated as timed3/7/6 and
    continuity1/0/0 for Alice/Oz/Pride; label bytes/formulas are unchanged.
    **No accepted route; every pair still fails95% coverage.**
  - Verification:135 Mac tests passed after six deliberate guard mutations each
    failed its intended assertion and exact source restoration. Fresh final Mac
    suite135 passed. Unsigned iOS Release build and simulator app/hosted-test
    compilation passed; no new v4 simulator/physical-phone execution is claimed.
    Independent source/protocol review, score/probe recomputation and exact
    full16-file review found no material issue. A report wording correction
    clarifies failed CTC cases retain empty maps; completion/documentation edits
    receive follow-up review before this task's separate commit.
  - [x] Verify and pin a local acoustic alignment candidate and its license/assets;
    assess fixed-input Core ML English CTC alignment before adding an app SDK.
  - [x] Preserve original media time and native source IDs; only attempt source-text
    alignment after independent unique book correspondence. Bound model buffers,
    text/context sizes, alignment work and checkpoints. Silence, omitted words and
    mismatched books must retain explicit unsupported/uncertain output.
  - [x] Evaluate a separately versioned, typed continuity span between consecutive
    source/audio words in the same observation and trusted sentence. Final untimed/
    unresolved exclusions veto the whole bridge. Continuity contributes no word
    coverage or first-word/seek-start evidence. Report original timed-unit results
    separately, including unchanged voice-absence labels and continuity lookups.
  - [x] Freeze one development protocol/configuration and evaluate every existing
    main/negative sample; retain failed configurations and exact provenance. No
    label edits, hidden time padding or threshold search on held-out results.
  - [x] Decide whether development supports phone integration. **It does not:**
    no new model/phone stage is integrated or claimed. The frozen full-book
    continuity policy was compared diagnostically to all unchanged labels, with
    prior use disclosed. Physical offline/resume/resource verification remains
    required for any future candidate that supports integration.
  - [x] Record an accepted route under the unchanged three-pair/long-phone gate,
    or a reproducible no-go and scoped next proposal. Update SPEC/TASKS together
    for changed design assumptions. Obtain independent review before its own commit.
  - Acceptance: explicit evidence-based route decision. T05 and synchronized product
    work remain blocked until a route actually meets the feasibility gate.

- [x] **T04B — Evaluate bounded acoustic sentence-boundary refinement**
  - Depends on: T04A no-go. Covers: R05, R07 and unchanged SPEC §7.
  - Completed bounded source-edge proposal experiment. Reconstructed
    v4 matches/admission exactly reproduce all three baseline maps. Pre-scoring
    review caught repeated-suffix ambiguity; actual source-token offsets now
    gate complete original units (12 focused checks passed after a failing
    regression). Canonical provenance/map pins replace self-declared identity.
    First frozen development run:28/28 correct,0 wrong,28/28 original seek starts
    within two seconds,0/8 quiet lookups. It recovers Alice009/012 while preserving
    the original26 successes. Independent review reproduced all577 proposals.
    Full-book native Mac features completed205 windows with checkpoint reuse;
    a reviewed cleanup variant preserves every feature byte and reduces observed
    Mac memory. Full-book replay remains56/62 Alice, improves Oz to59/62 and
    Pride to58/62; only Oz meets95% coverage. No new sampled quiet lookup or
    failed/unavailable book is hidden. **No accepted route; T05 stays blocked.**
  - Evidence: [acoustic-boundaries.md](docs/decisions/acoustic-boundaries.md).
    The205 native Mac windows have byte-identical features before/after cleanup;
    fresh run peak RSS42237952 bytes, final footprint31818400 bytes,68.47-second
    resumed command plus0.54-second first-window command. These are not phone
    measurements. All34 Python proposal/finalization checks and12 native source
    checks pass after their authored failing regressions. App source/dependencies
    remain unchanged; no new physical/runtime build claim is needed for this
    documentation-only task commit. Independent source/protocol/result reviews
    and exact four-document review found no material findings; final status/
    reproduction-wording/source-diagnosis edits receive follow-up review before
    the separate task commit.
  - [x] Freeze/review one bounded development policy using first/last matched source
    words, original PCM clocks and explicit typed acoustic evidence. Preserve
    original ASR timing, source-first/coverage evidence and internal-pause behavior.
    Veto competing narration, untimed/unresolved regions and ambiguous support;
    impose work/storage/cancellation limits. No label edits or blind padding.
  - [x] Evaluate all36 existing development cases, negatives and prior successes;
    retain every failed case and exact assets/configuration/output provenance.
    Do not select thresholds by sweeping the reused held-out labels.
  - [x] Decide whether app integration is supported. **It is not:** the separately
    frozen full-book native Mac policy fails two pairs before app integration.
    Physical offline/cancellation/resume/resource checks remain required for any
    future promising route; no device work is claimed for this candidate.
  - [x] Record either an accepted route meeting every unchanged gate or a measured
    no-go with a concrete next local/service proposal. Independently review the
    exact change and make this task's separate detailed commit.
  - Acceptance: reproducible route decision; T05 stays blocked without a feasible
    route, regardless of probe scores or synthetic test success.

- [x] **T02A — Preserve inline image drop caps in indexed prose**
  - Depends on: T02 and T04B's measured source discrepancy. Covers: R03, R05.
  - Evidence: Pride reserve002 begins with image `alt="W"` followed by `HEN`;
    the native index loses the initial letter, causing an avoidable source-first
    mismatch. Ordinary illustration alt text must not be injected into prose.
  - [x] Reproduce with a generated EPUB regression; define a conservative semantic
    drop-cap rule, retain actual canonical DOM/source provenance, and preserve
    rendering/navigation/highlight behavior. Reject unsupported/ambiguous cases
    rather than inventing source characters or text-node offsets.
  - [x] Version the index/normalization change and invalidate incompatible maps.
    Keep owner label bytes unchanged. If sentence IDs/signatures change, derive
    a separately recorded evaluation view only through proven source-locator
    identity; preserve all times, roles, counts and historical split exclusions.
    Fail non-bijective/ambiguous migrations explicitly.
  - [x] Verify extraction/mapping and generated-publication rendering/restoration;
    distinguish simulator/device results, rebuild public indexes, independently
    review the exact change and make this task's own detailed commit.
  - Implemented: single-letter qualification, actual node boundaries, unchanged
    image/Text layout, source schema2 and byte-exact v1 identity anchors. Native
    proof checks contribution origin, full lexical coverage and source order.
    Current jobs reject v1 source artifacts; old label decoding requires an
    explicit historical context. Original files/exports stay unchanged.
  - Strict compatibility: Alice/Oz complete bijections and separate development/
    held/history views pass. Pride native origin proof passes but its7 MR. merges
    fail the full-index bijection (6695→6688); no Pride view/success manifest is
    published. This is an explicit failed migration, deferred to T02B.
  - Verification:143 Mac tests;7 Python compatibility tests;101 simulator
    executions passed (57 methods,10 planned skips,0 failures); unsigned generic
    iPhone Release build passed. No new phone run/accuracy claim. Independent
    29-file exact review approved after complexity, lexical-proof and executable
    provenance findings were fixed and re-reviewed. A deliberate unsafe-tool
    mutation fails both new regressions; exact source restoration passes7 tests.
    Final completion-document review is recorded with the task commit. Evidence:
    [drop-cap-indexing.md](docs/decisions/drop-cap-indexing.md).
  - Acceptance: correct semantic first word with reversible source mapping;
    no stale-map reuse or hidden annotation edits. Phone route proof remains
    required before unlocking T05.

- [x] **T02B — Prove source lineage across unannotated sentence merges**
  - Depends on: T02A. Covers: R03, R05; source-only evaluation compatibility.
  - Measured blocker: Pride v2 restores56 image-letter sentences. Seven MR.
    abbreviations merge14 old sentence entries into7 new entries (6695→6688).
    Every development/held-out/history referenced sentence ID remains present,
    but the complete T02A bijection fails. No Pride view is published.
  - [x] Freeze/review an explicit source-lineage protocol; preserve the failed
    strict-bijection run and every original label/index byte. Do not force IDs,
    change segmentation to fit old labels, or relax alignment accuracy targets.
  - [x] Reconstruct the complete v1 text-node partition from actual canonical
    resources and verify all old IDs/text/words before deriving lineage. A
    separately versioned literal apostrophe-subdivision witness may prove the
    measured iPhone/Mac one-word→two-word source granularity difference, with
    actual piece/quote DOM ranges and complete word-list hashes. No arbitrary
    split, substitution, join or source/annotation change is allowed. Account
    for every old/new sentence and prove ordered source-range union/containment
    for changed unannotated partitions; reject ambiguous or unexplained changes.
  - [x] Require each referenced development/main/negative/history sentence to
    retain its exact original source anchor and ID; fail any affected annotated
    partition, split-exclusion collision or distinct-sentence-count change.
    Keep every role, time, count and exclusion unchanged in separate
    source-v2 views. Use the actual app semantic index for evaluation.
  - [x] Rebuild/freeze the proof and all views with bound original/new hashes;
    test changed/ambiguous/annotated merges and immutable originals. Obtain
    independent exact review and this task's separate detailed commit.
  - Results: all11113 original rows map to11106 actual current rows: Alice1890,
    Oz2528 and Pride6695→6688 with seven unannotated merges. All9 development/
    held/history views preserve roles/times/counts and full exclusions. Main
    counts62/62/62 and distinct-main62/62/61 remain unchanged. One explicit Pride
    apostrophe witness proves original `[james,s]` against native `[james's]`;
    no source or annotation bytes are changed. T02A strict failures stay retained.
  - Verification:155 Mac tests;13 Python tests;122 simulator executions passed
    (66 methods,10 planned skips,0 failures); unsigned generic iPhone Release
    build passed. All226 original artifact hashes and all3 current v2 index
    hashes remain identical. The final22-file source/tool freeze and native
    ledgers bind the actual proofs. No phone/ASR/accuracy claim. Independent
    exact18-file review approved with no material findings, including independent
    verification of all rows, the actual EPUB apostrophe witness, nine views,
    complete expected inputs, all226 original pins and22 frozen source hashes.
    Final completion-document review is recorded in the task commit. Evidence:
    [source-lineage.md](docs/decisions/source-lineage.md).
  - Acceptance: explicit complete source lineage and unchanged annotated anchors;
    no silent non-bijective migration. This proposed engineering protocol is not
    an owner decision or new alignment/physical-device proof.

- [x] **T04C — Evaluate contextual sentence association and intervals**
  - Depends on: T04B no-go, T02A and T02B. Covers: R05, R07 and unchanged SPEC §7.
  - Control freeze:747d125 source/executable and229 inputs under ignored
    `LocalReports/T04C-Context/BaselineFreeze/`; source-v2 development26/28,
    held56/62 Alice,58/62 Oz,58/62 Pride. No new matcher claim; Pride differs
    from the old source-v1 control, including one extra quiet timed lookup.
    Protocol: [contextual-sentence-association.md](docs/decisions/contextual-sentence-association.md).
  - Native development prototype reconstructs all205 control observations exactly;
    unchanged36-case development result26/28 main,0 wrong and0/8 quiet. Generated
    checks19+7+7+18 native and10 Python pass (also optimized Python). Candidate
    source/ownership/intake review passed before candidate freeze. Full frozen
    comparison:58/62 Alice,59/62 Oz,59/62 Pride; starts58/59,59/59,59/59 within2s.
    Alice remains below95%: **no-go; T05 stays blocked.** Existing wrong Alice
    lookup remains; no new wrong main lookup. Quiet timed3/7/7 and continuity2/1/0
    remain separately reported, including two extra quiet continuity lookups.
    All112 retained artifacts and476 input/control/development hash bindings
    are unchanged.
    No production matcher change or new physical-device result is claimed.
  - Independent source/protocol/result reviews and exact four-document staged
    review passed with no material findings after evaluator fixes/review. Fresh
    frozen51 native and10 Python checks pass (normal/optimized); local links and
    diff checks pass. Final status/timer wording receives follow-up review before
    the separate task commit. This task completes a no-go experiment, not the gate.
  - Tested direction: separate contextual ownership from literal correspondence,
    qualify bounded spelling/contraction/hyphen relations, and preserve unknown
    insertions as gaps. The reviewed protocol implements the owner's pause
    preference without treating inferred continuity as measured voice timing.
    All ten remaining failures are leading/trailing timing edges; Alice063's
    canonical ownership/6-of7 coverage succeeds but its target precedes the
    first original unit by129.796ms.
  - [x] Diagnose remaining misses by actual source positions, ASR segment/observation
    and original timing. Distinguish internal gaps, uncertain source material,
    unsupported edges and fully unmatched sentences without relabeling samples.
  - [x] Freeze/review one bounded sentence-interval policy using independently
    matched source evidence. Preserve first-word/coverage/seek times and separate
    typed inferred continuity. Untimed/uncertain/extra/foreign content must veto
    unsupported bridges; no ratios, blind padding or threshold sweep on old labels.
  - [x] Evaluate every unchanged development main/negative case and preserve prior
    successes, failures, labels and provenance. If justified, freeze/review the
    full-book context/ownership policy before the reused three-pair comparison.
  - [x] Integrate and validate a promising route on the physical phone with offline,
    long-input, cancellation/resume, source-locator and resource evidence; otherwise
    document a reproducible no-go and concrete next local/service proposal.
  - [x] Independently review the exact change, update SPEC/TASKS/report and make
    this task's separate detailed commit. T05 remains blocked without a route
    satisfying every unchanged feasibility criterion.

- [x] **T04D — Evaluate one staged ownership/acoustic-boundary composition**
  - Depends on: T04B and T04C no-go results, T02A/T02B. Covers: R05, R07; SPEC §7.
  - Protocol: [staged-boundary-composition.md](docs/decisions/staged-boundary-composition.md).
    Execution: [plan](docs/plans/2026-11-14-staged-boundary-composition.md).
  - Evidence: all205 source observations exactly reproduce C maps/owned units;
    33 native and28 Python checks pass (normal/optimized). Development28/28 main,
    0 wrong,0/8 quiet. Reviewed frozen held results58/62 Alice,60/62 Oz/Pride;
    starts58/59,60/60,60/60 within2s. **Strict no-go:** Alice remains below95%.
    Quiet counts remain timed3/7/7,continuity2/1/0,acoustic0; all books/negatives
    available. Independent verification reproduces all7868 proposals and scores.
    Exact22-artifact/1009-input freeze and631 consumed bindings/stamps pass.
    No new product dependency, app integration or physical-phone result is claimed.
  - Independent source/protocol/development, exact freeze, full result/provenance
    and exact five-document staged reviews pass. Final33 native and28 Python
    checks (normal/optimized), frozen hashes, links and diff checks pass. Final
    completion/review wording receives follow-up review before the task commit.
    Completion records a strict no-go experiment, not an accepted route.
  - Direction: one fixed pipeline using T04C's qualified source ownership and
    T04B's unchanged acoustic edge rule. No per-case best-of selection or new
    timing/model threshold. This proposal is not an accepted app route.
  - [x] Freeze/review the complete source-v2 witness and composition contract.
    Leading/final edges need actual complete literal source positions or an
    entire admitted definite canonical group at the actual first/final source
    positions; spelling variants/unproven joins cannot establish an edge.
  - [x] Preserve source-v2 control timing/lookup priority and literal coverage.
    Keep typed contextual/continuity/acoustic evidence separate, with actual
    observation-local features/admission and all original lexical/untimed/raw-gap
    and competing-proposal vetoes. No global ratios or source-offset migration
    by word value, no label edits or seek retiming.
  - [x] Run all 36 unchanged development cases plus generated partial-canonical,
    repeated-source, foreign/unknown/late-veto, source-order and boundary tests.
    Freeze/review one executable/configuration/input closure before the complete
    reused three-book held/reserve comparison; retain every failure/denominator.
  - [x] If promising, integrate separately versioned native contracts and verify
    actual phone offline/long-input/cancellation/resume/source/resource behavior.
    Otherwise document no-go with a concrete next requirement/local-provider/
    service proposal before any authorized content upload. Retain prior failed
    provider results rather than treating them as untested alternatives.
  - [x] Update SPEC/TASKS/report, obtain independent exact review and make this
    task's separate detailed commit. T05 remains blocked until the unchanged
    three-pair/physical-device feasibility gate passes.
  - Acceptance: evidence-based route decision; no claim that Mac/API support
    proves phone feasibility. No new backend/service/content upload is authorized.

- [x] **T04E — Clarify transition latency and assess the next route**
  - Depends on: T04D's measured strict no-go and the owner's explicit choice.
    Covers: R05, R07 and SPEC §7.
  - Owner confirmed up to 0.5s highlight-transition delay, 2026-11-14. This budget
    does not alter old strict scores/labels or establish a phone result.
    [Contract](docs/decisions/highlight-transition-latency.md),
    [plan](docs/plans/2026-11-14-highlight-transition-latency.md).
  - Evidence: 28 Python checks pass normal/optimized; three development runs are
    byte-identical. Original strict main results remain 28/28 development and
    58/62,60/62,60/62 held. Reviewed frozen joint source/onset results at 1× are
    56/62,61/62,61/62; at 0.75× 50/62,58/62,61/62. All joint-success seeks meet 2s;
    negative/typed-gap/old-strict metrics and labels remain unchanged.
    **No-go at required supported rates**, before any new phone integration.
    Exact freeze: 13 artifacts / 1060 distinct bindings; 1042 consumed inputs and native
    current-source/eligible/split/history label validation. No failed books.
  - Source/protocol/development and exact freeze reviews pass; loaded-module
    identity finding fixed with an isolated failing regression and follow-up.
    Independent full result/provenance recomputation and exact four-document
    staged review pass without material findings. Final completion/review wording
    receives follow-up review before this task's separate commit. Completion
    records a measured no-go, not an accepted app/phone route.
  - [x] Record the owner-confirmed choice in SPEC/TASKS. If a latency budget is
    chosen, define/review how transition latency and stable source coverage are
    measured separately without timestamp padding, relabeling, hidden misses or
    relaxing wrong-book/chapter rejection. Preserve every old strict result.
  - [x] Implement/freeze one resulting presentation/evaluation or genuinely new
    temporal-provider contract and compare all original development/held cases
    with prior use disclosed. Do not repeat unchanged failed small.en/CTC routes.
  - [x] If promising, validate native versioned artifacts and the actual phone
    source/offline/long-input/cancellation/resume/resource/locator behavior before
    accepting a route. Otherwise record no-go and an explicit next proposal.
  - [x] Obtain independent exact review, update evidence/status and create this
    task's separate detailed commit. No service/content upload is authorized.
  - Acceptance: an explicit requirement choice and evidence-based route decision;
    Mac scores alone do not unlock T05 or establish phone feasibility.

- [x] **T04F — Evaluate localized source-owned acoustic-onset estimation**
  - Depends on: T04E's measured delay-budget no-go and retained T04A/C/D evidence.
    Covers: R05, R07 and SPEC §7.
  - Proposed direction: [next local proposal](docs/decisions/highlight-transition-latency.md#concrete-next-local-proposal).
    This is a new temporal policy, not acceptance of the failed 6/28 CTC route.
    No new dependency, model or content upload is selected.
    [Prospective contract](docs/decisions/localized-acoustic-onsets.md),
    [plan](docs/plans/2026-11-14-localized-acoustic-onsets.md).
  - Progress: pure bounded posterior core passes 200 exhaustive tiny-path oracle
    cases plus 12 focused groups in optimized/unoptimized Swift 6.4.2 Mac builds.
    Independent core review found a cancellation-scan issue; the new late-NaN
    regression fails before the fix and passes afterward, with follow-up approval.
    Complete prospective island/alphabet/clock/greedy/continuity contract reviewed;
    native schema2 source export preserves all205 observations' C/D identities.
    Adapter, removal closure and generated native end-to-end map checks pass;
    130 preparation and11 separate scorer tests pass normal/optimized. Exact
    preparation and scorer/output reviews passed before their use. All36 cases/
    218 islands/726 output bindings are complete and available; two score runs
    are byte-identical. Strict results9/11,5/6,8/11; joint1×7/11,3/6,8/11;
    at0.75×4/11,3/6,5/11. All8 quiet checks unmatched, no wrong sentences,
    all joint-success seeks within2s. **No-go at every required rate/pair.**
    Independent recomputation of every case/metric and all2000 evaluation bindings
    passes; annotations/C/D/E controls remain unchanged. Exact five-document
    staged review and follow-up of baseline-number/status corrections pass.
    Completion records reproducible no-go in this task's separate commit.
    No new held/full-book/phone claim.
    [Evidence](docs/reports/t04f-localized-acoustic-onsets.md).
  - [x] Prospectively define/review deterministic ASR-derived source-owned islands,
    text/whole-unit/canonical handling, unsupported-symbol exclusions, source-frame
    clocks, repeated-word ambiguity, acoustic confidence/blank treatment, bounded
    work and cancellation. Retain independent source-first/coverage evidence.
  - [x] Add meaningful generated posterior/onset/infeasibility/resource tests
    with a small independent exhaustive oracle. Implement bounded uncertainty
    estimation without treating a conditional forced-text path as voice proof.
  - [x] Verify every original model/asset/clip/origin/emission/completion binding;
    compare all 36 unchanged development cases with all failures/negatives. Do not
    use expected label text, guess unsupported words or select favorable onsets.
  - [x] If development supports it, freeze/review one complete full-book policy,
    then evaluate the reused three-pair labels at the fixed rates with all source,
    seek, negative, adversarial and prior-result comparisons. Otherwise record no-go.
  - [x] If promising, integrate native versioned artifacts and verify actual phone
    source/offline/long/resume/resource/locator/visible-latency behavior; otherwise
    provide a concrete next route decision without an unauthorized upload.
  - [x] Obtain independent exact review, update evidence/status and make this
    task's separate detailed commit. T05 requires an accepted complete route.
  - Acceptance: a measured local route or reproducible no-go, with original labels
    and prior failures preserved; no phone claims from target-centered Mac excerpts.

- [x] **T04G — Evaluate an upgraded independent local timing provider**
  - Depends on: T04F's development no-go and preserved T04/alternative-provider
    evidence. Covers: R04, R05, R07 and SPEC §7.
  - Evaluated provider: WhisperKit compressed large-v3 Turbo with native word timestamps,
    as scoped in [T04F's next proposal](docs/reports/t04f-localized-acoustic-onsets.md#concrete-next-local-proposal).
    This is a different model/tokenizer/timing provider, not an unchanged rerun
    of failed `small.en` or CTC. No model route or new app dependency is accepted.
    [Prospective contract](docs/decisions/upgraded-local-provider.md),
    [plan](docs/plans/2026-11-14-upgraded-local-provider.md).
  - Evidence: [completed report](docs/reports/t04g-upgraded-local-provider.md).
    Exact reviewed clean-text freeze `1651e031…` binds50 files/212 external inputs;
    all36 offline Mac recognizer/native processes completed. Preparation `89204212…`
    binds469 outputs/263 inputs; prediction and8-file evaluator were independently
    reviewed before scoring. Two complete score runs are byte-identical. Strict
    A9/11,O6/6,P10/11 (25/28;2 wrong,1 unmatched);1× joint A8/11,O6/6,P9/11.
    At0.75× joint is8/11,5/6,9/11; every pair/rate is in the report. All8 quiet
    checks unmatched;0 unavailable cases. **No-go; T05 remains blocked.**
    No new held/full-book/phone branch after failed development. The report scopes
    the next public Mac phonetic experiment; no deployment/private transfer selected.
    Generated checks:59 Python tests normal/-O,15 projection assertions/rejection
    groups and12 native source/map assertions in optimized/debug builds,18 separate
    scorer checks normal/-O. Independent recomputation without scorer imports
    matched all36 cases/aggregates;752 consumed input hashes/4 result hashes and
    all199 original C/D/E/F archive files match. Independent exact staged-change/
    commit-message and fix follow-up review passed with no unresolved material
    findings. Scope includes code/tests/configuration and these documents.
    No root app code/dependency changed.
  - [x] Verify installed pinned SDK/model/English word-timestamp compatibility,
    exact revisions/files/bytes/licenses, bounded inputs and offline loading.
    Define/review one deterministic prospective configuration and native source-
    association policy; freeze/review executable/model/config/input closure before
    the first audio inference. No EPUB/gold-text timing prompt or
    original-unit ownership migration by equal words.
  - [x] Prepare every original development prediction/failure, retain and
    independently review all outputs before scoring. Compare all36
    unchanged cases with native source-v2/label validation, strict and joint onset
    metrics at every rate, expected seeks, quiet checks and previous controls.
    No implicit fallback, favorable time choice, hidden failure or threshold sweep.
  - [x] If promising, define/review full-context/window/admission/overlap handling,
    prepare all full-book maps before reused held scoring, and test source-first,
    literal coverage, unmatched/negative/adversarial behavior with original labels.
    Otherwise record reproducible no-go and a separately scoped off-device option.
    Development failed; full-book/held branch was not triggered.
  - [x] If promising, integrate versioned native artifacts and pass the actual
    phone source/offline/long/resume/resource/locator/visible-latency gate before
    accepting a route. Model documentation and Mac scores are not phone evidence.
    Conditional phone branch not triggered; no phone compatibility/latency claim.
  - [x] Obtain independent exact/fix follow-up review, update SPEC/TASKS/evidence
    and make this task's separate detailed commit. No service/private upload is
    authorized; scope any off-device transfer/privacy/retention/cost choice first.
  - Acceptance: accepted complete local route or reproducible measured no-go with
    a concrete next decision; no partial prototype unlocks T05.

- [x] **T04H — Assess isolated off-phone phonetic timing**
  - Depends on: T04G's no-go and preserved native C source qualification/E event.
    Covers: R04, R05, R07 and SPEC §7; public feasibility assessment only.
  - Deliverable: runtime/assets and prospective source-policy assessment, with an
    evidence-based early stop if its fixed inputs cannot meet the declared gate.
    The original acoustic experiment remains explicitly unexecuted and is carried
    into T04I; no phonetic accuracy/compatibility conclusion follows from this stop.
  - Result: the correct intended fixed-opaque policy guarantees unavailable
    Pride development-003 at7202.281778s, inside native raw-uncertain
    [7194.58,7205.5]. All36 original plans were assessed; exactly1 is necessarily
    unavailable before decoding. The experiment's zero-unavailable precondition
    therefore cannot pass. This is a prospective protocol no-go, not a failed
    model run or a product requirement that all uncertain passages disappear.
    Source/audio/annotations and the owner's0.5s budget remain unchanged.
  - [x] Verify isolated arm64 MFA3.4.3/Python3.12.16/Kalpy0.10.5 runtime,
   226 exact packages,27727 regular files/1818 raw internal symlinks,14 pinned
    public acoustic/dictionary/license assets, version/help/import/schema and
    generated26-table SQLite behavior. Independent exact intake review passed.
    No machine-wide change, server, backend, private transfer or deployment choice.
  - [x] Define/review the source/clock/OOV/phone/closure/process protocol and freeze
    the original36 source-only case plans. The first adapter freeze has material
    implementation findings and is unexecuted; its availability bug is distinct
    from the correctly implemented policy's prospective blocker. Later ignored
    fixes/snapshot are unapproved for acoustic execution.71 generated adapter
    checks pass normal/-O on host and pinned sandboxed Python; they prove no
    acoustic compatibility, physical timing or phone behavior.
  - [x] Reproduce the prerequisite no-go with a separate source-only audit:
   6 focused tests normal/-O, all36 original cases, exact native fixed-range
    provenance, two identical runs,1421 bound inputs and full-prefix pre/post
    checks. No model/audio jobs or annotation-value reads. Independent exact
    audit/hash/fix review and all36 original-export recomputation passed with no
    material remaining findings for this bounded assessment. Acoustic code is
    unapproved. Final tracked changes receive exact staged review before commit.
  - Deferred to T04I: complete/review the acoustic adapter/input closure; prepare
    and freeze all36 predictions/failures before unchanged native source-v2/E
    scoring, reproduction, independent numerical review and any conditional
    full-context/product/phone gates. None of those checks ran or passed in H.
  - [x] Update SPEC/TASKS/report, complete independent exact review and make
    this task's separate detailed commit. No complete route; T05 remains blocked.
  - Evidence: [contract](docs/decisions/phonetic-timing.md),
    [plan](docs/plans/2026-11-14-phonetic-timing.md),
    [report](docs/reports/t04h-phonetic-timing.md). Acceptance for this bounded
    assessment is reproducible runtime/source-policy evidence and a concrete next
    task; acoustic provider acceptance remains outstanding.

- [x] **T04I — Resolve source-uncertainty provenance and resume phonetic feasibility**
  - Depends on: T04H's prospective no-go. Covers: R04, R05, R07; public-only.
  - Deliverable: a reviewed, executable source-uncertainty contract with no known
    impossible prerequisite, then the still-unassessed fixed phonetic provider
    experiment; or a reproducible evidence-based route no-go and next decision.
  - Result: **measured no-go**, reproduced and independently recalculated.
    Source-only replay covers205 observations/202 joins (179 source-refined,
   23 unresolved), preserving F/D bytes. Derived source policy clears the known
    prerequisite without changing qualification/admissions. Corrected phonetic
    runs complete every original36 case:32 available/4 opaque targets unavailable.
    Strict Alice10/11, Oz5/6, Pride5/11; joint at1x6/11,5/6,4/11. Every pair fails
   95% joint coverage at every rate. No wrong lookup among20 trusted hits;8 misses.
    Quiet0/8 lookups includes2 unavailable negatives (only6 successful checks).
    Text-only/nonempty gaps/full-context/held/app/phone are not measured here.
  - Verification:35 source guards/four native suites,101 acoustic guards and
   16 scorer guards; pinned restricted normal/optimized acoustic checks pass.
    Independent exact producer/fix/output/evaluator and stdlib-only numeric/repeat
    reviews pass.72 process jobs per acoustic run complete; actual cached reuse
    revalidates all36 without restarting jobs and preserves its completion receipt.
    Earlier invalid attempts remain preserved; no label/threshold/model/crop sweep.
  - Evidence: [contract](docs/decisions/source-uncertainty-provenance.md),
    [plan](docs/plans/2026-11-14-source-uncertainty.md),
    [result/proof boundaries](docs/reports/t04i-source-uncertainty.md).
    No accepted app/phone route. Next: T04J support-fate audit.
  - Trace all205 existing native observations and their202 adjacent joins, distinguishing raw stitching
    uncertainty, later source-boundary reconciliation and genuinely untimed or
    unqualified material. Preserve original artifacts and exact lineage; use
    source evidence only for this policy work, without annotation values or
    expected text/onsets. Reuse completed transcripts; no new phone preparation.
  - Define/review a general rule prospectively. Never suppress an exclusion,
    change an annotation, remove a test case or relax source/onset/seek thresholds
    to make the known checkpoint pass. Unknown/untimed support stays explicit;
    any replacement needs original-unit/canonical source proof, actual phonetic
    support and complete bounded exclusion/order/connected-admission checks.
  - If justified, revise/freeze the complete adapter and config/input closure,
    resolve/follow up all material review findings and pass meaningful generated
    guards before any model/fixture audio. Runtime installation alone is not
    acoustic compatibility or a selected Mac/cloud product route.
  - Prepare all36 original outcomes before unchanged native source-v2/E scoring
    at every supported rate. Keep strict/trusted/expected-seek/quiet/text-only/
    gap/unavailable denominators and all failures; reproduce and independently
    recompute results. No old timestamp fallback or favorable crop/path/model sweep.
  - A promising development result still requires reviewed full-context/held-out
    and equivalent app/phone/locator/visible-latency gates. Make any Mac-companion/
    service data flow and costs concrete before a private-transfer decision.
  - Update SPEC/TASKS/report; obtain independent exact/fix review and make its
    separate detailed commit only when the bounded assessment is complete.

- [x] **T04J — Audit missing and late support before another timing change**
  - Depends on: T04I's reproduced no-go. Covers: R04, R05, R07; existing public
    artifacts only. No new inference or phone preparation is needed for this audit.
  - Completed 2026-11-14: exact reviewed AuditFreeze3 `008adca5…` (32 files/
    30123 bindings),32 generated guards in four modes, two fresh36-case pure
    closure/work replays and full cached recomputation. All36 row/trace bytes
    and summary match (`e0e1f103…`); old source/model/results remain unchanged.
    Independent stdlib recomputation verifies all36 fields,115 removal rounds/
    33221 events,30156 run-input bindings and complete reproduction closure.
    Review/fix follow-ups resolved output-finalization, mixed-format sorting and
    report byte-maximum findings; earlier attempts remain preserved.
  - Result: all28 main anchors have planned qualified first/literal representation,
    but Pride003's inherited unqualified old-observation union blocks every
    permitted source-only component beyond every supported-rate deadline.
    Other missing/late paths and unchanged quiet/unavailable/seek denominators
    are in the [report](docs/reports/t04j-support-fates.md). This fixed-recipe
    impossibility is not acoustic failure or authority to replace old material.
    No candidate/route accepted; T05 blocked. Next: bounded T04K certificate
    preflight. Exact final staged-change review is recorded in this task's commit.
  - Deliverable: an independently reviewed all36-case fate table separating
    original native source qualification/first-word occurrence, crop/admission,
    raw physical support, opaque/context veto, removal/connected-component closure,
    first-and80% coverage and final lookup/seek/onset. Trace every missing and late
    main anchor, retain quiet/unavailable cases and exact original denominators.
  - Preserve existing source, labels, models, plans, thresholds and result bytes.
    Distinguish a source-only impossibility from measured acoustic error and an
    unresolved hypothesis. Do not retime, promote source, move a cut, suppress a
    veto, change a label or select another provider during diagnosis.
  - Review a concrete next protocol only after causes are established; any new
    candidate still needs complete prospective code/input/config/guard review and
    closed prediction/scoring/reproduction gates. No private transfer/deployment
    or on-device route is selected by this task.
  - Acceptance: complete lineage for all36 cases, independent calculation/fix
    review, source/model/result identity unchanged, spec/task/report updated and
    a separate detailed commit. T05 remains blocked without an accepted route.

- [x] **T04K — Preflight source-verified replacement of overlapping observations**
  - Completed 2026-11-14: [contract](docs/decisions/source-replacement-preflight.md),
    [plan](docs/plans/2026-11-14-source-replacement.md), exact reviewed final
    PreflightFreeze3 `4d90a9b9…` (28 files/30332 bindings),27 generated guards
    in four modes, two complete three-book/36-control runs and cached recomputation.
    All44 result artifacts reproduce without normalization; inventory freeze
    `64582e28…`, summary `1fe95647…`. Independent stdlib source/context/event/
    provenance review verifies all196694 units,30361 run-input bindings and
    complete output closure. Schema/completeness fixes were independently reviewed;
    earlier unapproved/partial attempts remain preserved.
  - Result:5470 one-to-one literal counterparts,4476 source-corroborated candidates
    (715/956/2805),994 incomplete evidence,0 ambiguous. All708 original material
    events retained across1038 case-material occurrences. Pride003's20 source
    pairs corroborate, but first fixed physical support starts110ms before native
    admission. No operational certificate, retirement, changed map or route accepted;
    T05 blocked. [Report/proof boundaries](docs/reports/t04k-source-replacement.md).
    Next: joint source/physical protocol T04L. Exact final review is recorded in
    this task's separate detailed commit.
  - Depends on: T04J's fixed-recipe impossibility. Covers: R05, R07; existing
    public artifacts first. No provider-only repeat, new inference or phone work
    follows automatically.
  - Deliverable: a general prospective protocol and complete inventory/certificate
    preflight for replacing stale overlapping material using qualified whole
    source units. Preserve original raw/owned/proof distinctions; shared raw owner,
    mapping or favorable coarse overlap alone is insufficient. Account for every
    replaced unit, canonical closure, contextual occurrence, admission/boundary
    lineage and uncovered residuals; unknown material remains explicit.
  - Separate source-only proof from physical evidence and annotation values. If
    metadata cannot certify replacement, report the missing evidence/no-go rather
    than suppressing a veto or promoting unqualified source. Do not change labels,
    source thresholds, admission cuts or models to rescue a known anchor.
  - Freeze/review exact producer/input/config and meaningful generated guards
    before any complete preflight. Retain all36 original cases/deadlines and
    negative/source-bound controls. Reproduce, independently recompute, review
    fixes and record the result before selecting a changed candidate.
  - OOV/opaque support and late-estimate causes remain separate unresolved work;
    no book-specific lexicon patches, candidate scoring, held labels or service/
    private-transfer choice are included. A candidate needs its own prospective
    inference/prediction/scoring/reproduction gates.
  - Acceptance: complete preserved lineage, supported certificate or explicit
    impossibility/missing-evidence result, reviewed next step, SPEC/TASKS/report
    updates and separate detailed commit. T05 remains blocked without a route.

- [x] **T04L — Assess a complete joint source and physical replacement recipe**
  - Outcome: complete source export and lexical preflight
    reproduce, but the frozen256-alternative pronunciation cap blocks4 numeric
    words/10 incidences (795/795/1590/2383 complete alternatives). Zero G2P/acoustic
    model or audio jobs run. This is a precise preparation-policy no-go, not a
    local-engine or phone result. Existing labels/denominators remain unchanged.
    Complete ASR projection/export has16 generated Swift tests debug/release;
    SwiftPM171 reported tests, iPhone Release compile and simulator132 leaf executions pass.
    All105 source observations reproduce211 content artifacts;97347 words include
    5 opaque words. Pinned6-file public G2P intake/cache completes. Operational
    source/physical constructors remain unimplemented. Next: T04M capacity policy,
    then T04N operational assessment. [Report](docs/reports/t04l-joint-source-physical.md),
    [contract](docs/decisions/joint-source-physical.md),
    [plan](docs/plans/2026-11-14-joint-source-physical.md).
  - Independent read-only result review rehashes the complete source/asset/lexical
    closures and independently rebuilds all6303 outcomes/97347 incidences and all44
    number branches. No material result finding; the frozen capacity stop meets
    this task's explicit no-go acceptance. Exact13-file code/test/config/docs and
    commit-message review records no unresolved material findings; its final
    evidence-entry follow-up precedes this task's separate detailed commit.
  - Depends on: T04K's correspondence inventory and remaining physical/admission
    gap. Covers: R05, R07. Reuse completed transcripts; public-only Mac assessment
    precedes any app/phone/private-transfer route decision.
  - Deliverable: a prospectively reviewed derived relation with separate qualified
    native source origin, whole physical support origin and every old unit claimed
    as replaced. Preserve native records/classes. Source-correspondence candidates
    alone are insufficient; require same-occurrence/context evidence and explicit
    uncovered residuals, canonical closure, source order and frame uniqueness.
  - Define two-sided source/physical boundary evidence instead of clipping/padding
    timestamps or choosing an annotation-based cut. Require bounded terminating
    closure: removed replacements cannot erase their old vetoes or bootstrap their
    own source proof. Add meaningful negative/adversarial and recovery guards.
  - Before new inference, resolve known OOV/opaque input blockers using a general
    English pronunciation protocol; pin/verify any asset, license, runtime and
    complete vocabulary closure. No book-specific patch list or expected EPUB
    word insertion. Keep late-estimate causes explicit.
  - Freeze/review complete code, assets, config and all original36 input/preflight
    controls before any conversion/model/native jobs. Use a general context/crop
    rule fixed prospectively, not favorable checkpoint windows or parameter sweeps.
    If prerequisite proof cannot be established, report missing evidence/no-go.
  - Only if justified, prepare all36 outcomes before unchanged prediction/scoring/
    reproduction gates, retaining source/onset/seek/quiet/unavailable denominators
    at every supported rate. A promising result still needs held/full-context,
    equivalent app/phone/locator/visible-latency checks and an explicit route choice.
  - Acceptance: reviewed complete protocol or precise stopped/measured no-go,
    preserved lineage/negative controls, reproducible independent verification,
    SPEC/TASKS/report updates and a separate detailed commit. No private upload or
    service/companion deployment follows automatically; T05 remains blocked.

- [x] **T04M — Resolve complete-pronunciation capacity and prepare the English lexicon**
  - Evidence: reviewed4096/global100000 policy clears the complete105-source
    lexical scope:6303 words/97347 incidences, all5 opaque identities retained.
    Two fresh G2P jobs and two explicit checkpoint replays produce all238 word
    outcomes and an exact82016-record lexicon:75422 original records unchanged,
    5880 numeric and714 generated records,0 unresolved. Independent reconstruction
    verifies every word/variant/prior/record, all240 semantic artifacts,4 complete
    markers,32863 inputs, runtime/raw links, graph/tables and resource diagnostics.
    Capacity25/model40 generated methods pass host/pinned normal/optimized modes.
    Mac worker36.28–36.87s/maximum sampled992.16MiB,300s/2GiB limits; this excludes
    parent/launcher verification time. Backend-planned pronunciation counts are
    not native acoustic lexicon compilation. No audio/acoustic, production Swift,
    new phone result, spoken-pronunciation-quality or accepted product route.
    Independent exact code/fix and full-result reviews pass; final patch/message
    review is recorded in the report. [Policy](docs/decisions/pronunciation-capacity-v2.md),
    [plan](docs/plans/2026-11-14-pronunciation-capacity.md),
    [report](docs/reports/t04m-pronunciation-capacity.md).
  - Depends on: T04L's reproduced lexical stop. Covers: R04, R05, R07.
  - Define and independently review a general bounded pronunciation-capacity or
    graph-representation policy before another complete lexical plan. Preserve L's
    frozen result. No numeric/book-specific whitelist, subset truncation, expected
    EPUB insertion or annotation-driven choice of pronunciations.
  - Preserve every existing dictionary probability/phone entry and all complete
    ASR/opaque incidences. Check global/per-word graph or record budgets, phone
    inventory, strict grapheme preservation, unsupported forms and cancellation/
    recovery with generated guards. Capacity arithmetic alone is not resource proof.
  - If the complete lexical preflight clears, freeze/review exact G2P producer,
    source vocabulary, assets/licenses, runtime/raw links, priors, limits and IO
    recovery before any pronunciation model loads. Use no database or user-wide
    configuration; scratch config must be owned, precreated and byte-checked.
  - Produce every vocabulary outcome, reproduce exact pronunciation/lexicon bytes
    and independently verify complete provenance, old-entry identity, unsupported
    cases and resource results. A known unresolved word stops the route explicitly.
  - Acceptance: complete reviewed pronunciation closure or precise bounded stop,
    report/SPEC/TASKS evidence and separate detailed reviewed commit. No acoustic
    audio job, private upload or product-route acceptance follows automatically.

- [x] **T04N — Construct and assess the joint source/physical replacement proof**
  - Assessment: **complete as a reviewed prerequisite no-go for the exact bounded
    recipe**. This is not a claim that local processing is impossible. T05 remains
    blocked. Final repository verification passes. Independent exact code/tests/
    config/docs/message review verifies the evidence; its sole plan tracking-
    wording correction is included in the final patch. Exact follow-up approval
    gates the separate task commit.
  - Delivered: complete source audit, native/pronunciation/codec prerequisites,
    all49 native jobs with two105-window passes and24 caches, source/physical
    constructors and complete removal-ledger/map/archive producer. Original97347
    words/196694 old units/4476 claims and all47 unavailable outcomes remain.
  - Verification: exact independent design/component/producer/config/execution/
    result reviews; incremental-state/query component89 methods4 strict modes,
    integrated producer128 methods4 strict modes. Full evidence and earlier failed
    scopes are retained in the report.
  - Partial actual result: planned Alice checkpoint cancellation and fresh
    recovery pass; Oz1 fresh passes. Alice has1152 timings/26 rounds with49183609
    map/42609986 archive charges; Oz has806 timings/24 rounds with41441196 map/
    39402048 archive charges. These are construction results, not accuracy results.
  - Stop: Pride1 fresh exhausts outer50M in the first coarse-union seed before
    rounds,95.044s/1815429120B, clean exit2/empty stderr/no checkpoint. Independent
    review verifies40081 bindings/all18 frames/all Alice/Oz saved rounds. Remaining
    nine jobs/global bundle/labels/scoring are void and unrun. No complete three-
    book reproduction, acoustic/device result or feasible route is accepted.
  - Next: T04O profiles Pride before choosing another correctness-preserving
    optimization. Generated diagnostic design is approved; actual execution still
    needs separate producer/metadata/immutable-execution/result gates.
    [Plan](docs/plans/2026-11-14-operational-joint-proof.md),
    [contract](docs/decisions/operational-joint-proof.md),
    [report](docs/reports/t04n-operational-joint-proof.md).
  - Depends on: T04M's complete pronunciation closure and retained T04L design.
  - Finish exact source/path/context/occurrence/boundary constructors and retirement
    ledger before operational implementation. Abstract type/acyclicity checks do
    not validate native facts. Preserve old unqualified records, whole units,
    original adjacency, opaque barriers, canonical closure and own carriers.
  - Prove intrinsic-only dependencies, independent boundary witnesses, occurrence-
    class frame uniqueness, complete per-old-unit/residual accounting and monotonic
    removal/restoration using meaningful adversarial generated tests. Evidence-only
    anchors cannot grant map/seek/coverage credit or depend on output admission.
  - Freeze/review complete original-window scope, bounded conversion/decoder APIs,
    full-context model/backend config, all inputs and fresh/cache/cancel/resource
    orchestration before any fixture audio/model job. Keep all36 original controls.
  - Prepare complete outcomes before unchanged prediction/onset/seek/quiet scoring
    at all supported rates; reproduce and independently recompute all closures.
    Record a precise prerequisite stop if the recipe cannot be justified.
  - Acceptance: complete measured result or precise reviewed no-go, preserved
    lineage/denominators, documentation and separate detailed reviewed commit.
    A promising Mac result still needs held/full-context/physical-device/resource/
    visible-latency evidence and an explicit route choice. T05 stays blocked.


- [x] **T04O — Profile Pride and assess bounded capacity optimizations**
  - Assessment: complete as a reviewed precise further capacity stop. Fresh scoped
    repository verification passes. Exact independent code/tests/config/docs/message
    review finds no material issue; its review-record follow-up gates the task commit.
    Preparation is not resolved;
    the remaining investigation/reproduction/evaluation continues in T04P below.
  - Depends on: T04N's reviewed prerequisite stop. Covers: R02, R05, R08.
  - Planned files: new versioned ignored experiment kits retaining T04N lineage;
    `docs/reports/t04o-pride-preparation-capacity.md`; any reviewed design amendment.
  - [x] Finish exact generated Pride-only fixed-field diagnostic, preserving the
    complete partial scope and all accepted Alice/Oz artifacts; independently
    review producer, metadata, one-shot execution and complete result.
  - [x] Measure preparation/intrinsic/map/ledger work and counts before choosing
    an optimization. Reviewed counters and the original source audit establish
    32237275 repeated plan-validation charges within43505251 preparation work.
    Constructor-owned reuse is implemented and verified below; real-book capacity
    remains unresolved after scope5.
  - [x] If justified, design and verify constructor-owned reuse or another
    measured optimization with full original validation, alternatives, old-unit
    and residual accounting, charged work, cancellation and forgery checks.
    Exact component review approves the three-file implementation;40 focused
    methods and128 integrated methods each pass four strict modes/zero skips.
    Initial ownership overhead is explicit. The reviewed new scope5 passes
    Alice cancellation/recovery and Oz fresh, then stops at Pride's unchanged
    2GiB sampled RSS limit. Complete independent partial-result review passes;
    the remaining9 jobs/global are void. No exact failing stage or memory cause
    is known.
  - [x] Measure memory growth under scope5's recipe with a separately reviewed,
    one-shot fixed-stage diagnostic and bounded RSS/cancellation-frame evidence.
    Preserve original work/resource limits, source predicates and prior scopes;
    stage association alone does not establish allocation ownership.
    The updated kit passes43 methods in four strict modes. Exact producer,
    immutable execution and complete result reviews pass. The one diagnostic
    stops after source capture, comparing two equal94791209-byte catalogs before
    plan entry. All497 samples/eight markers/ten safe frames are verified. This
    supports a duplicate-buffer retention hypothesis, without proving exclusive
    allocation ownership or the earlier scope5 stop location.
  - [x] Verify bounded paired-catalog capture: retain the first verified catalog,
    stream/hash/compare the complete second original file, and preserve exact
    equality, both bindings, EOF/size, cancellation and all source predicates.
    Independent design/path-fix reviews pass. The new component passes29 methods
    in four strict modes with complete source/map/ledger/archive/work equality.
    Exact component review passes; only two source files/two origin rows are
    integrated. All128 existing integrated methods pass in four strict modes,
    with90 modules/72 origins/91 pre/post hashes verified. Saving one buffer does
    not establish later planning/map capacity. Exact producer/freeze/execution
    reviews precede scope6: Alice cancellation/recovery and Oz fresh pass with
    all semantic bytes/work counters equal to scope5; Pride again exceeds2GiB
    (2171731968B/63.875s), exit-15/empty streams, no stage/checkpoint/products.
    Complete independent result review passes; remaining9/global are void.
  - [x] Locate memory growth under the scope6 paired-capture recipe using the
    separately reviewed existing bounded diagnostic, with new custody and exact
    SourceBook paired call. All50 current methods pass four strict modes; exact
    producer/immutable execution/complete result reviews pass. Diagnostic2 records
    source capture returning, then plan inventory construction before RSS stops
    at2153512960B/59.456s. All545 samples/nine markers/11 safe frames are verified;
    the43 samples after plan entry remain open/unmatched. No completed plan,
    exclusive allocation owner or earlier scope6 location is established.
  - Not reached: complete three-book reproduction/global closure and unchanged
    evaluation. These remain explicit unchecked T04P deliverables. Scopes5/6
    cannot be resumed. No capacity, accuracy, phone or route acceptance follows.
  - Final verification:69 local links/37 unique task IDs,125 AST modules compiled
    normal/-O on host/pinned, current148/original363 bindings, all retained strict
    method logs and immutable numeric/receipt joins pass. No app/build/device
    check is claimed; the four tracked changes are documentation only.
    Independent final read-only subagent review verifies this exact change,
    relevant ignored code/tests/config/evidence and detailed commit message.
  - Acceptance: complete measured assessment or a precise reviewed further stop;
    unchanged50M/resource/source/accuracy limits, preserved original denominators,
    no repair/retry of failed scopes, documentation and separate reviewed commit.
    T05 remains blocked until an explicit feasible route and required device/
    held/full-context/resource/visible-latency evidence exist. No upload follows.
    [Report](docs/reports/t04o-pride-preparation-capacity.md).

- [x] **T04P — Measure retained plan storage and reassess preparation capacity**
  - Depends on: T04O's reviewed further stop. Covers: R02, R05, R08.
  - Planned files: new versioned ignored generated investigation/optimization
    kits; `docs/reports/t04p-retained-plan-capacity.md`; any prospectively reviewed
    design amendment.
  - [x] Audit simultaneous original/private snapshot, decoded source-view and
    inventory/output lifetimes. Measure retained representation costs on coherent
    generated fixtures against exact F6 semantics before selecting a change.
    Stage/signal evidence alone does not establish exclusive allocation ownership.
    The corrected34-method producer passes four strict modes, zero skips, with
    exact byte/origin/prepost checks; complete independent review approves the
    fixed schedule. All28 workers finish once in order, cleanly, under the
    stricter60s/512MiB generated limits. Independent complete result review accepts
    all252 endpoint rows,285 original expected bindings,282 scope files and31
    source bindings, with no material findings. At16384 generated units, two
    descriptor trees add about31–32MiB; releasing the probe reduces current group
    RSS by10–13.5MiB. Current RSS and self high-water remain separate, with allocator
    effects explicit. The separate genuine SourceBook control preserves complete
    facts, five audits and source2180/plan2560/view58/copy768 work. Measurement
    establishes representation behavior, not original-book or phone capacity.
    Earlier probe release passes independent design/early code review and focused
    genuine RED/GREEN; complete generated verification stops at its declared
    wall limit and the candidate remains unaccepted. The change targets
    overlap during seal construction; neither probe is live at the observed
    Pride inventory stop. Earlier allocator effects on later RSS are possible;
    the evidence does not establish a capacity remedy or justify a scope alone.
  - Candidate investigation: the two-file probe release preserves baseline
    snapshot/plan/five-audit digests,51 callbacks and exact2180/2560/58/768 work in
    11 focused host checks. Full host verification and the unchanged80-unit/
    41-round method alone each exceed60s; both terminate/reap cleanly below512MiB.
    Host -O and pinned modes are not run. No data/cap changes, integration, fully
    verified optimization or new book attempt is accepted. The complete measured
    assessment branch of this task is complete; candidate verification is not.
  - Continuation: complete three-book reproduction and unchanged evaluation are
    not executed here. The measured transient overlap is absent at the observed
    inventory stop, so it cannot justify a new book scope. Retained-storage work
    and those still-pending gates continue in T04Q; failed scopes remain void.
  - Verification: representation producer34 methods/four strict modes,28 fixed
    generated workers and252 independently accepted endpoint rows; genuine probe
    RED/focused GREEN and bounded stopped-scope receipts. Exact code/tests/config/
    documentation review verifies109 proposed bindings and353 post-stop bindings/
    350 ASTs. Its sole material finding is an overstated causal claim, corrected
    to distinguish the absent probe from unestablished later allocator/RSS effects.
    Scoped approval of the final correction is required before commit and recorded
    with task evidence. Original50M/300s/2GiB/5s-cleanup limits remain unchanged.
  - Acceptance: complete measured assessment or a precise reviewed further stop;
    unchanged source/accuracy/resource limits and original denominators, independent
    exact code/tests/config/docs review, verification and a separate detailed commit.
    T05 remains blocked without an explicit feasible route and required held/
    full-context/device/resource/visible-latency evidence. No upload is authorized.
    [Report](docs/reports/t04p-retained-plan-capacity.md).

- [ ] **T04Q — Reduce retained preparation storage during inventory construction**
  - Depends on: T04P's accepted representation assessment and the unchanged T04O
    inventory-stage stop. Covers: R02, R05, R08.
  - Planned files: new versioned ignored generated descriptor/storage prototypes;
    `docs/reports/t04q-retained-descriptors.md`; any reviewed design amendment.
  - [x] Independently design a change to storage that remains live during the
    observed inventory stage: issued snapshot/final descriptor, private clone,
    decoded view, catalog or growing inventory/output indices. Use the accepted
    container/payload/fact comparisons; do not infer an exclusive allocation owner.
    Declare the appropriate bounded verification scope before implementation. Use
    the accepted F6 baseline; do not incorporate P's unaccepted probe candidate
    without finishing its verification. Keep every P setup/timeout record.
    Read-only caller inspection finds no external dependency on private scalar
    node layout. Independent design review approves compact leaves with a private
    None marker for one-file candidate implementation/generated guards only.
    Explicit semantic cycle/lifetime tests may collect GC; memory workers may not.
    Genuine scalar-wrapper/None-sharing RED and30 focused host GREEN methods
    pass, with exact SourceBook work2180/2560/58/768 and51 callbacks. Independent
    early code review finds no material issue across55 bindings,24 F6 origins and
    110 support bindings. Expanded20-method guards cover all seven source shapes
    and remaining focused boundaries. After reviewed runtime/audit corrections
    and exact three-file cache recovery, all eight fresh V3 jobs pass:200 methods
    across host/pinned normal/-O, zero failures/errors/skips, matching204 project
    and1693 stdlib pre/post bindings per job. Complete independent component/result
    review accepts that generated scope; production bytes are unchanged and no
    numerical memory improvement or actual-book capacity is accepted yet.
  - [x] Verify complete first validation, immutable ownership, callback/mutation
    safety, exact memberships/rows/alternatives, weak expiry and honest current
    work. Keep original50M/300s/2GiB/5s-cleanup limits. No cuts, caller flags,
    cap raises, hidden retries or output-conditioned qualification. Preserve all
    original sources and every failed scope; review exact code/tests/config/docs.
    Keep all105 full selected windows,97347 ASR-word incidences, five opaque
    identities,196694 old units,4476 claims and all47 native unavailable outcomes.
    Every currently unavailable native outcome remains `None`.
    Complete independent review accepts the compact-leaf component's semantic/
    accounting equivalence and200 generated checks within the declared scope;
    memory gain, integration, actual books and phone capacity remain unestablished.
  - [ ] Demonstrate retained-storage behavior and complete semantic equivalence
    with generated fixtures and strict host/pinned normal/-O guards before any
    prospectively reviewed actual-book attempt. P's probe evidence alone does not
    justify that attempt.
    Generated equivalence is accepted. A fresh paired56-worker memory design is
    independently approved for producer/guard implementation only. The new
    producer passes focused host guards, tiny supervised workers for both variants,
    and matching genuine generated SourceBook controls. Its exact checkpoint is
    independently reviewed. A parent runtime-lifetime custody gap is reproduced,
    corrected and approved in scoped follow-up with clean and late-mutation
    controls. Broad four-mode/history/failure verification is now in progress;
    complete producer/execution reviews remain and no measurement ran.
    Controller/exec-gate work is now parked after the owner's concern about
    over-engineering. The owner approved D01–D03's experimental reader/player
    demonstration on2026-11-16; it does not establish a feasible production route
    or change the full acceptance criteria.
  - [ ] Reproduce all three books in a NEW complete fixed proof scope, with
    planned cancellation/recovery, two fresh passes, caches and global closure;
    independently review complete results before expected values. A further stop
    keeps the remaining jobs void and requires a measured next decision.
  - [ ] Finish/review the unchanged evaluator's bounded outer wrapper, then run
    unchanged36-control/five-rate development checks only after the global gate.
    Its pure approval-schema component has49 generated methods/four strict modes
    and independent follow-up approval. The metadata-gate slice has19 host methods
    and independent fixes review. Complete wrapper/four-mode/freezer/launcher and
    actual evaluation remain pending; accepted components stay unchanged.
  - Acceptance: complete measured assessment or a precise reviewed further stop,
    unchanged original denominators/accuracy/resource limits, independent exact
    review, verification and a separate detailed commit. No route, upload or phone
    feasibility follows from a generated memory result. T05 remains blocked until
    an explicit feasible route and required held/full-context/device/resource/
    visible-latency evidence exist.
    [Investigation report](docs/reports/t04q-retained-descriptors.md).

## Milestone 1 — Own the files and persisted state

- [x] **T05 — Implement durable library and artifact storage**
  - Depends on: D04 for owner-approved experimental development; an accepted
    feasible route is still required for full product acceptance. Historical
    T04–T04Q route prerequisites are not waived as acceptance evidence.
    Covers: R01, R02, R08.
  - Planned files: `BookSync/Library/`, `BookSync/Storage/`,
    `BookSyncTests/Storage/`, `docs/decisions/storage.md`.
  - [x] Define persisted pair/job/session models, versioned artifact manifests,
    relative paths, fingerprints, source/map compatibility checks, and backup policy.
  - [x] Implement transactional small-record updates and atomic artifact writes with
    incomplete-write recovery; distinguish durable outputs from scratch/cache data.
  - [x] Add schema-version migration/invalidation behavior and startup reconciliation
    for missing files, interrupted writes, and orphan staging.
  - Acceptance: relaunch/injected-write-failure tests preserve valid state; changed
    source hashes or incompatible versions cannot return a stale alignment map.
  - Implementation plan: [durable local library](docs/plans/2026-11-16-durable-library.md).
  - Verification:13 focused/196 full SwiftPM tests pass. Final signed physical
    iPhone15Pro/iOS27.2.1 hosted storage suite14 passed,0 failures/skips and0
    compiler/runtime warnings. Actual file-protection and backup attributes pass;
    locked playback/OS backup contents are not established. Reopen, stale writes,
    failed map replacement, same-length source fingerprint changes, corrupted/
    incompatible artifacts, orphan recovery and symlink rejection are covered.
    Version1 is supported; unknown versions are preserved/rejected. Independent
    exact review approves with no material findings; the recommended additional
    fingerprint regression and evidence/status changes receive final follow-up.
    Atomicity covers process relaunch, not an explicit power-loss guarantee.
    No picker/UI/job runner/private-media processing in this task.
    [Report](docs/reports/t05-durable-library.md).

- [x] **T06 — Implement validated two-file import**
  - Depends on: T05. Covers: R01, R09; A01.
  - Planned files: `BookSync/Import/`, `BookSync/Features/Import/`,
    `BookSyncTests/Import/`.
  - [x] Add system picker/review flow, copy progress, metadata display, display-title
    editing, streaming fingerprints, and identical-pair detection.
  - [x] Validate container/decodability, encrypted/protected or fixed-layout content,
    available space, safe EPUB extraction, and publication-local resources.
  - [x] Commit only after both files validate; release security-scoped access and
    clean staged copies on cancellation, provider failure, low space, or relaunch.
  - Acceptance: local Files and a provider-backed file import succeed on device;
    simulated failures leave no usable partial pair. Originals remain byte-identical.
  - Plan: [file import and initial library UI](docs/plans/2026-11-16-import-ui.md).
    The minimal imported-book list/review shell belongs to this task so imports
    are visible; T08 retains full preparation/status/details acceptance.
  - Verification: reviewed code/fixes pass9 hosted tests/11 parameter runs on
    simulator and iPhone15Pro/iOS27.2.1, with zero failures/skips/runtime/compiler
    warnings. Focused storage14/full SwiftPM197 pass. Owner confirms iCloud Drive
    Review/Add, persistence after forced relaunch, and On My iPhone selection/
    validation/Open Existing. Stored fingerprints match both supplied originals;
    final device listings show1 pair and0 staging entries. Independent code/fix
    review approves; final acceptance/status is included in pre-commit review.
    Full preparation/accessibility/locked operation remain later tasks. The
    separately supplied Apple Books-readable EPUB rejection is deferred to T06A.
    [Report](docs/reports/t06-file-import.md).

- [x] **T06A — Assess Genefather compatibility and support generic MPEG-4 M4B**
  - Depends on: T06. Owner-requested2026-11-17; prioritized during phone absence.
    Covers: R01; A01 native file compatibility, without changing full acceptance.
  - Assessment: first observed EPUB copy lacked ZIP directory/end data; a later
    larger current copy has73 valid entries and opens natively. Current native
    source indexing/range verification passes9,216 sentences/97,251 raw words.
    Earlier phone bytes/replacement cause remain unestablished; no archive repair
    or DRM conclusion follows from the initial rejection.
  - Fix: native generic MPEG-4 audio is accepted as M4B while retaining `.m4b`
    selection, protection, playability and decode checks. A generated native
    regression reproduces the rejection before the one-case fix; `.m4a`/`.mp4`
    negative selections still reject. Full affected import suite10 tests/14
    parameter runs passes, plus1 actual supplied-current-pair simulator import.
    Stored source fingerprints match originals. Signed iOS build/signature pass;
    independent exact review approves code/tests/docs without material findings.
    No private fixtures/log text.
  - Scope: current-file assessment/fix passes simulator and later integrated
    iPhone15Pro/iOS27.2.1 Files import. Owner confirms Not prepared; both stored
    fingerprints match supplied Mac originals, and no map/ASR exists for the pair.
    Any persistent byte-identical EPUB-reader difference needs separate bounded
    investigation.
    [Report](docs/reports/t06a-genefather-compatibility.md).

- [x] **T07 — Implement preparation orchestration and recovery**
  - Depends on: T05, T06. Covers: R02, R05, R08; A02, A11.
  - Planned files: `BookSync/Preparation/PreparationCoordinator.swift`,
    `BookSync/Preparation/PreparationJob.swift`,
    `BookSync/Features/Preparation/`, `BookSyncTests/Preparation/`.
  - [x] Connect the proven extraction/transcription/alignment components to a serial
    job state machine with stage metrics and full-before-sync publication.
  - [x] Implement atomic window/stage checkpoints, pause/resume, cancellation,
    retry, stale-version invalidation, and thermal/low-space handling.
  - [x] Present progress, elapsed time, model requirements, resumable interruptions,
    an explicit keep-awake option, and honest ETA behavior.
  - [x] Preserve independent progress during jobs and an old valid map during
    reprocessing; publish ready/readyWithGaps/needsAttention atomically.
  - Acceptance: forced termination and injected failures at each stage resume from
    safe outputs; cancelled new jobs clear partial outputs without losing sources.
  - Plan: [foreground preparation and recovery](docs/plans/2026-11-17-preparation-recovery.md).
  - Verification: full native225 tests; combined simulator/device48 functions/57
    parameter executions; signed build/signature pass. Review fixes address three
    lifecycle races. Actual iPhone15Pro/iOS27.2.1 public720-second ASR completes3
    production windows, SIGKILL/relaunch preserves a finalized checkpoint byte
    for byte, Resume publishes readyWithGaps, and foreground loss pauses without
    replacing the old map. Owner-found stale progress has a rendered regression
    and verified normal-route fix. Follow-up18 coordinator tests and2 hosted
    tests pass; final affected phone20 tests pass with zero failures/skips/build
    or runtime warnings. Owner confirms advancing progress, fresh elapsed near
    zero and terminal Completed label. Independent exact code/fix reviews pass;
    final evidence/status review precedes the task commit. No full long-book job
    or accuracy acceptance is claimed. The T06A phone import also passes without
    starting private ASR. [Report](docs/reports/t07-preparation-recovery.md).

## Milestone 2 — Read and listen independently

- [x] **T08 — Build the local library and pair details screens**
  - Depends on: T05, T06, T07. Covers: R01, R02, R09.
  - Planned files: `BookSync/Features/Library/`, `BookSync/Features/PairDetails/`,
    `BookSyncUITests/LibraryTests.swift`.
  - [x] Show pairs, covers/title fallback, last use/mode, chapter/progress, and
    preparation status. Link import, preparation, reader/player, and details.
  - [x] Show separate preparation/coverage/completion indicators; expose retry,
    storage usage, and actionable errors without exposing pipeline jargon.
  - Acceptance: library state survives relaunch; empty, preparing, ready, gap,
    and failed entries display the correct actions and independent-use status.
  - Verified: [native library/details plan](docs/plans/2026-11-17-library-details.md)
    adds ID-driven details, bounded local covers, real storage/delete controls,
    separate preparation/timing/independent progress, and basic production Read/
    Listen entry points. Full T09/T10 controls and T11/T12 synchronization remain
    separate. Full native229 functions, combined simulator48/54 runs and selected
    phone45 functions pass; signed build/signature and independent code/fix review
    pass. Generated light/dark/large-type and full empty/populated library checked.
    Owner audible Listen/paused-time restoration and generated-book deletion
    pass. The swipe fix joins pending settlement/capture on close and preserves
    the confirmed passage across canceled/no-op input. Independent exact review
    passes; final simulator20 functions/27 invocations pass (one unrelated opt-in
    skip), two complete forward/backward swipe UI runs pass, and final physical
    iPhone15 functions/20 invocations pass without failures/skips/warnings.
    The owner confirms both forward and backward swipes reopen at the correct
    passage on the installed fix; listening restoration and confirmed deletion
    also pass. The same3 phone entries remain. T08 acceptance is complete; the
    task commit follows exact final status review. Full T09/T10 controls and
    T11/T12 synchronization remain open.
    [Verification report](docs/reports/t08-library-details.md).

- [x] **T09 — Build the standalone EPUB reader**
  - Depends on: T02, T05, T06. Covers: R03, R09; part of A08, A12.
  - Planned files: `BookSync/Features/Reader/`, `BookSyncTests/Reader/`,
    `BookSyncUITests/ReaderTests.swift`.
  - [x] Embed the proven navigator; add page turns, TOC, text size, themes, and
    restoration from a persisted source locator.
  - [x] Emit user-settled reading anchors and explicit sentence selections with
    event origins. Suppress progress events from layout/restoration/navigation.
  - Acceptance: actual publication content renders; inline/repeated-text locators
    survive font/orientation changes and reopen. Reading works before preparation.
  - Verified: [reader-controls plan](docs/plans/2026-11-17-reader-controls.md)
    adds native nested Contents, app-wide text size/System/Light/Dark and exact
    native sentence selection. Source anchors survive layout/rotation/reopen;
    invalid or excluded selections leave progress unchanged. Verified raw-only
    pages remain readable. Confirmed work joins the existing bounded close and
    single writer; stationary drags during repagination do not mint progress.
    Successful explicit selection briefly marks its exact sentence and shows
    “Reading position saved.” only after the durable write succeeds, with no
    scroll, extra reading event or audio operation. Exact independent code/fix
    reviews pass. Final simulator31 functions/43 invocations pass (1 unrelated
    optional legacy skip), both real UI flows pass, and physical iPhone26
    functions/36 invocations pass with0 failures/skips/warnings. Signed build/
    signature pass; same3 phone entries remain. Owner confirms Contents,
    appearance/rotation/reopen, selected-passage reopening and the installed
    sentence highlight/confirmation. Only the2 owned generated simulator pairs
    and3 verified test inputs are removed; its library returns to0 entries.
    T09 acceptance passes; the single detailed task commit follows final evidence
    review. T10/T11/T12 and full alignment-accuracy acceptance remain separate.
    [Verification report](docs/reports/t09-reader.md).

- [x] **T10 — Build the standalone audio player**
  - Depends on: T03, T05, T06. Covers: R04; part of A07.
  - Planned files: `BookSync/Audio/AudioPlayer.swift`,
    `BookSync/Features/Player/`, `BookSyncTests/Audio/`.
  - [x] Implement playback state, seek completion ordering, skips, rate presets,
    chapters when present, original-media time reporting, and position persistence.
  - [x] Provide compact and full player views; handle corrupt/missing media without
    marking the pair's transcription or alignment valid.
  - Acceptance: MP3 without chapters and M4B with chapters play, seek, retain speed,
    and restore independent position; speed changes do not alter source timestamps.
  - Verification: [standalone-player plan](docs/plans/2026-11-17-audio-player.md)
    delivers timeline/±15s, exact rate presets, native metadata chapters and
    compact/full Listen with one progress writer. App-wide speed preference and
    monotonic four-second saves retain original-media time. T11 composes compact
    in Reader under shared authority. Independent full/fix reviews pass, including
    ordered asynchronous audio-session transitions, superseded seeks, terminal
    failure and bounded close with retained write drains. Native16 functions/22
    invocations, simulator hosted52/72 (one optional legacy skip),3 real UI flows
    and signing pass. A device-only handoff-test setup omitted real reader
    restoration; generated diagnostics reproduce stale-page rejection. Its
    test-only correction preserves the guard and all original assertions, passes
    independent review, and passes simulator14/20 plus iPhone14/20 and8/8 focused
    repetitions. Phone player/reader24/31 also pass:38 distinct functions/51
    invocations across the final focused device suites,0 failures/skips/warnings.
    Device is iPhone15 Pro/iOS27.2.1 build24B156. Owner confirms Genefather audible
    transport, rate, compact/full and paused-time/speed reopening. Same3 phone
    entries remain; only3 owned simulator pairs and4 verified inputs are removed.
    Startup taps, background/remote/headphone behavior and alignment accuracy are
    not established by these checks. Final exact evidence/status review gates the
    single T10 commit; integration details are retained with local verification.
    [Report](docs/reports/t10-player.md).

## Milestone 3 — Synchronize and highlight

- [x] **T11 — Implement the progress authority coordinator**
  - Verified one shared reader, player, and writer with explicit first-position
    adoption, exact resume, chapter and page switching, and independent gap choices.
    Mac progress and storage checks pass 53 functions across 63 cases. The signed
    iPhone 15 Pro on iOS 27.2.1 passes 15 functions across 18 invocations, and the
    final generated switching UI case passes on the simulator. The owner confirms
    the Alice matched-time switch and resume around 0:33. Generated device and UI
    tests cover new reading navigation and reopening. The same three phone entries
    remain by folder fingerprint. Four generated simulator books and six owned
    fixture copies were verified and removed. Scoped independent reviews resolved
    material findings. Final exact review gates the commit. Live following and
    alignment accuracy remain separate.
    [Plan](docs/plans/2026-11-17-progress-coordinator.md) ·
    [Report](docs/reports/t11-progress-coordinator.md).
  - Depends on: T04, T05, T09, T10. Covers: R06, R08; A03, A04, A08.
  - Planned files: `BookSync/Progress/`, `BookSyncTests/Progress/`.
  - [x] Implement an event reducer with explicit authority/origin/revision, raw
    positions, mapped sentence, retained exact audio time, and pending read target.
  - [x] Connect read-to-listen seeks and listen-to-read navigation/pause with feedback
    suppression. Ignore stale completions and preserve backward movement.
  - [x] Compose T10's compact transport alongside Reader using the same active
    book session/player/writer, without creating a competing independent owner.
  - [x] Persist the session atomically; save periodic playback within five seconds
    and immediately at completed seeks, pauses, mode switches, and lifecycle events.
  - [x] Reconcile pre-preparation independent positions through an explicit first
    synchronized-position choice after the map becomes available.
  - Acceptance: deterministic event-sequence tests cover every SPEC R06 table row,
    rapid switching, stale events, replay/backtracking, restart, and typography
    changes; device switches reach the expected sentence without autoplay in Read.

- [x] **T12 — Add live sentence highlighting and following**
  - Plan: [narration following](docs/plans/2026-11-18-narration-following.md).
  - Depends on: T11. Covers: R07; A05.
  - Implementation: `BookSync/Features/Reader/NarrationFollower.swift` and the
    shared Reader, progress, and publication session paths. Regression tests extend
    `ProgressCoordinatorTests` and `ProgressSwitchingUITests`.
  - Evidence: [T12 narration-following report](docs/reports/t12-narration-following.md).
    The signed iPhone 15 Pro and simulator checks passed. The owner confirmed
    live highlighting and Return to narration during playback of prepared Alice.
    The independent code reviews verified the native navigation and selection fixes.
  - [x] Resolve the current sentence from actual player time, decorate its source
    range, and follow across pages/chapters. Clear highlighting in unmapped spans.
  - [x] Suspend following when the user browses; add Return to narration and explicit
    Continue from this sentence behavior. Avoid hidden-reader work on each tick.
  - Acceptance: device playback/seek/rate changes highlight the correct sentence;
    manual browsing leaves audio authoritative and never creates a seek loop.

- [x] **T13 — Implement gap handling and alignment recovery UI**
  - Depends on: T07, T11, T12. Covers: R05, R06, R07; A06.
  - Implementation: existing Book Details, Preparation, and shared Reader/Player
    controls. Hosted and SwiftUI tests extend the existing progress suites.
  - Evidence: [T13 alignment recovery](docs/reports/t13-alignment-recovery.md). The
    simulator covered explicit gap actions in both directions, edition guidance,
    raw position preservation, and rejected stale navigation. The final correction
    passed four targeted native cases and a fresh SwiftUI switching pass. Independent
    review verified the exact code and tests. The iPhone build signed successfully.
  - [x] Present readyWithGaps and needsAttention with specific next actions and
    separate raw versus last trusted counterpart locations.
  - [x] At an unmapped switch, offer staying in mode, clearly labeled independent
    position, or an explicitly chosen trusted passage; never silently choose one.
  - [x] Expose retry preparation and source-file guidance for broadly mismatched
    pairs. Do not add a manual alignment editor or assume every gap is an error.
  - Acceptance: intro, omission, wrong-book, and low-confidence fixtures preserve
    actual progress and cannot trigger a silent distant seek or false highlight.

## Milestone 4 — Device behavior and data lifecycle

- [x] **T14 — Complete background audio and interruption handling**
  - Verification. The reviewed signed build passed five focused simulator
    interruption and command checks. On iPhone 15 Pro (iOS 27.2.1), the owner
    confirmed that narration continued while locked, Lock Screen controls worked,
    and the Reader caught up after unlock. Headphone removal and a system
    interruption both left playback paused until explicit Play. The owner did
    not identify the headphone route. See [device playback](docs/reports/device-playback.md)
    for physical results, scope limits, and the baseline accessibility finding.
  - Depends on: T10, T11, T12. Covers: R04, R07; A07.
  - Implementation: existing player and shared session, app-only audio mode, and
    `BookSync/Features/Player/NowPlayingController.swift`.
  - [x] Configure audible background playback, Now Playing metadata and remote
    commands; route their events through the same authoritative coordinator.
  - [x] Handle screen lock, phone/system interruption, route changes, headphone
    removal, foreground restoration, and paused-session behavior.
  - Acceptance: device checks with wired/Bluetooth routes where available preserve
    time/highlight; headphone removal pauses and interruptions do not cause an
    unexpected restart. Report any unavailable route tests.

- [x] **T15 — Implement safe pair deletion and storage management**
  - Depends on: T07, T08, T11. Covers: R08; A10, A11.
  - Implementation: the existing Book Details, Reader/Player, preparation coordinator,
    and library repository paths, with regression tests in their existing suites.
  - Evidence: [T15 pair deletion and storage](docs/reports/pair-deletion.md).
    SwiftPM passed 261 test functions. The final focused iOS 27.2 simulator run
    passed all 66 invocations, including the held seeks and same-pair reopen.
    The checks used disposable pairs and generated media.
  - [x] Stop work/playback before deletion, invalidate in-flight commits, remove
    all per-pair originals/derived data inside the app, and reconcile after interruption.
  - [x] Expose per-pair sizes and remove disposable scratch data. Apply/document
    actual file-protection and backup policies without promising backup erasure.
  - Acceptance: deletion mid-transcription, seek, and map write cannot recreate a
    pair on relaunch; other pairs and source Files documents remain unchanged.

- [x] **T16 — Validate background preparation and foreground fallback**
  - Depends on: T07, T14. Covers: R02; A02, A11.
  - Evidence: [T16 background preparation](docs/reports/background-preparation.md).
    The iPhone 15 Pro saved a foreground checkpoint across lock and reused it
    on resume. A separate probe completed the short Alice excerpt while locked,
    received early expiration on another run, and recovered after the owner
    stopped it from the Lock Screen. The normal signed build was restored.
  - [x] Test foreground-to-background/lock behavior on the target phone. Evaluate
    supported continued-processing APIs with real transcription, progress reporting,
    expiration, and system cancellation. Do not assume GPU/engine availability.
  - [x] Integrate only if reliable; otherwise record a foreground-only decision and
    retain the clear interrupted/resume flow. Never simulate background execution
    with silent audio or hide system-expiration failures.
  - Acceptance: documented tested capability/limits; either working supported
    continuation or a verified foreground fallback. Both must recover on return,
    and neither promises execution after force-quit.

- [x] **T17 — Finish accessibility, privacy, and offline checks**
  - Depends on: T08–T16. Covers: R09, R08; A09, A12.
  - Implementation: feature-screen contrast and accessibility adjustments,
    `BookSyncUITests/AccessibilityTests.swift`, and the hosted publication test.
  - Evidence: [T17 report](docs/reports/privacy-accessibility.md).
    The owner confirmed offline preparation, reading, and playback with no
    microphone prompt and reported the physical VoiceOver walkthrough worked.
    Native simulator checks passed at standard and large text sizes. WebKit
    blocked the generated remote resources and inline script. The owner saw the
    highlight advance offline and confirmed the corrected offline Read switch
    kept the same sentence visible. The saved position retained 82.9406 s and
    matched the exact source anchor. Simulator checks covered highlight
    replacement, failed targets, gaps, and both reproduced viewport changes.
    The original intermittent within-sentence blink had no recorded position.
  - [x] Check VoiceOver control names/order, native Dynamic Type, EPUB sizing,
    contrast, theme behavior, and non-color status cues; prevent narration-follow
    updates from repeatedly interrupting assistive technology.
  - [x] Audit permissions, logs, publication scripts/remote loads, scratch/backup
    policies, and dependencies. Confirm no microphone prompt in file-only use.
  - [x] Test missing-model offline errors, then airplane-mode full preparation and
    normal use after model installation. Verify no app content-upload path exists.
    The native missing-asset check used the production provider on the Mac
    with network access denied. The physical offline run used installed assets.
  - Acceptance: device checklist and corrective changes recorded; no private text
    in logs/fixtures and no content upload or remote EPUB fetch during normal use.

## Milestone 5 — Personal-use acceptance

- [ ] **T18 — Run end-to-end acceptance and report preparation cost**
  - Depends on: T17. Covers: all requirements; A01–A12 and SPEC §7.
  - Evidence in progress: [T18 report](docs/reports/personal-use-acceptance.md).
  - Planned files: `BookSyncUITests/EndToEndTests.swift`,
    `docs/reports/personal-use-acceptance.md`, `README.md`, this task list.
  - [ ] Run the documented build/unit/UI checks and fixture suites. Re-run held-out
    alignment evaluation after any matching change; preserve the original targets.
  - [ ] On the target phone run import -> full preparation -> read -> listen -> read
    -> restart -> backward navigation -> deletion for MP3 and M4B pairs.
  - [ ] Verify all A01–A12 checks, including low space, mismatches, interruption,
    cancellation, storage corruption recovery, lock-screen audio, and layout changes.
    Include a steady highlight spot check during offline narration and compare
    any observed blink with the local map at the reported time.
  - [ ] Repeat the long-book benchmark in the integrated app. Report total wait,
    stage breakdown, time ratio, memory/disk, battery/thermals, conditions, and
    alignment quality separately. Seek owner feedback on the actual preparation
    wait before scheduling incremental-preparation optimization.
  - [ ] Document personal device install/use, model download, independent-mode/gap
    behavior, resuming preparation, backups/deletion, and known limitations.
  - Acceptance: reproducible evidence report with every criterion marked passed or
    explicitly unresolved. Do not mark this task complete while a required check
    is unresolved. Distribution is not part of this milestone.

- [x] **T18A — Clear the title on import review**
  - Depends on: T06, T17. Requested during the full Alice import.
  - The title field offers a labelled 44-point clear button while it contains
    text. Clearing focuses the empty field and disables **Add to library**
    until there is a nonblank replacement.
  - Evidence: the generated fresh-import UI test
    `AccessibilityTests.testClearingTheImportTitleKeepsItReadyForReplacement`
    passed on the iPhone 17e simulator with no failures or skips. The test checks
    the button size, empty state, and typing a replacement immediately.
    The signed build passed strict signature verification and installed on the
    iPhone 15 Pro. An independent review checked focus, accessibility, and the
    existing empty-title guard.

- [x] **T18B — Open the requested format through an alignment gap**
  - Depends on: T11, T13, T17. Requested after the full Oz import.
  - First-use adoption opens the requested format at its saved time or source
    position. Synchronization recovery applies to an active request to switch
    formats. A canceled opening request cannot show recovery later.
  - Evidence: the public Oz record retained 3.2694 seconds, before its first
    match at 19.98 seconds. Two hosted regressions reproduced the unsolicited
    alert and the stale-request alert. The final iPhone 18 Pro simulator run
    passed seven focused tests with zero failures or skips. It covers explicit
    nearby choices and preserving raw positions. The signed build installed,
    and the owner confirmed direct opening of Oz on the iPhone. An additional
    simulator UI run stopped at the reading-position chooser on both the
    baseline and updated build. T18C tracks the separate chooser failure.

- [x] **T18C — Show the starting-position chooser after reader restoration**
  - Depends on: T18B. Covers: R06 and A03/A06/A08 simulator regressions.
  - Show progress while the EPUB's initial restoration is active. Then offer
    both starting positions so the chooser cannot accept a premature tap.
  - Evidence: reproduced the missed tap and traced the five-second timeout on
    the iPhone 18 Pro Max simulator. After the fix, all four focused UI tests
    passed on the iPhone 18 Pro simulator with no failures or skips. The
    [T18C report](docs/reports/t18c-simulator-reader.md) records the earlier
    failures and the reused Pro Max's separate WebKit loading failure.

## Deferred decisions

- A service pivot, if justified at T04, needs a separately scoped design covering
  uploads, retention/deletion, cost, authentication, and the same accuracy gate.
- Faster initial availability/incremental preparation is considered only after
  measurements and owner feedback at T18.
- Distribution, other languages, abridged editions, and cross-device features are
  outside this backlog. Do not add them as incidental prerequisites.
