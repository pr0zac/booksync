# T11 shared reading/listening progress implementation plan

> **For agentic workers:** Use subagent-driven-development, with fresh sequential
> implementers for the two reviewed deliverables and an independent final review.
> One detailed T11 commit after acceptance, including task tracking. The approved
> SPEC/backlog and standing instruction authorize continued execution and local
> integration without another design/execution-menu prompt.

**Goal:** Switch a prepared library book between reading and listening at its
mapped sentence, preserving exact paused time and one shared player/session.

**Architecture:** Extend the existing D02 pure SyncProgress reducer with durable
restoration. Connect it through one small app coordinator to the existing native
reader/player owner and ordered session writer. The prepared-book view presents
Reader + T10 compact transport or full Player without opening a second owner.

**Tech Stack:** Swift6/SwiftUI, existing pinned Readium and BookSyncAlignment,
BookSyncAudio and BookSyncStorage modules; iOS26+, installed SDK27.2.
**Spec:** [SPEC](../../SPEC.md) R06/R08 and necessary R09 composition;
[TASKS](../../TASKS.md) T11/A03/A04/A08. Dependencies T04 deliverable, T05, T09 and
T10 are complete. T10 baseline is `d73ac1010dbe4073c42a0ef2ee4168e371c494e4`.

## Global Constraints

- “Use one authority at a time for progress.” One active book model, player,
  publication session and ordered writer. Programmatic navigation never seeks
  audio or becomes a user reading event; backward movement is valid progress.
- “Store original-media timeline positions, not wall-clock listening duration.”
  Preserve the actual completed native time, especially Read→Listen with no
  movement. A new genuine reading anchor supersedes retained exact resume time.
- “Return explicit unmatched/uncertain results rather than inventing precise
  timestamps or jumping across unmatched passages.” No global ratio or silent
  last-trusted fallback. Preserve raw positions and last trusted counterpart.
- “Full preparation precedes synchronized use.” Unprepared/unsupported/incompatible
  pairs retain independent Read/Listen. Validate published map/source/index/pipeline
  before using it. Never prepare, transcribe, or download speech models to open.
- “Never silently upload books, audio, transcripts, or reading history.” No private
  ASR, record backups, screenshots, text traces or raw paths/errors in diagnostics.
  Automation uses generated/public media; Readium logging stays disabled.
- “Save playback progress at least every five seconds while playing and immediately
  on pause, seek completion, mode switch, and lifecycle transitions when allowed.”
  Retain T10 monotonic4s clock and ordered writer/CAS; update synchronization state
  and raw fields in one session snapshot while preserving job/map/metadata.
- “Do not unexpectedly resume after an interruption or after unplugging headphones.”
  Preserve T10 async foreground session owner, superseded seeks, readiness/errors
  and bounded close with retained drain. Full background/remote work stays T14.
- Native reading controls/source ranges/appearance/visible save confirmation and
  stationary handoff are accepted T09/T10 behavior. Use the mounted restore path
  in real reader tests; no guessed locator or repeated-text search.
- No new dependencies/backend, pipeline/index changes, alignment tuning, or return
  to parked T04Q research. Existing accuracy remains unaccepted. Synchronized use
  remains visibly experimental; coverage is not an accuracy guarantee.
- Workers are not alone. Root owns PBX, README/SPEC/TASKS/plan/report, signed/device
  operations and integration. Workers do not commit, delegate, or use the phone.

## Design decisions and source boundaries

Reuse D02's SyncProgress, extending it rather than creating another reducer.
Keep pure state in BookSync/Alignment (existing automatic SPM target); the native
adapter belongs to BookSync/Progress and has no AVPlayer/WebKit mechanics.

Extend the existing IndependentUseModel behind an opt-in synchronized-session
configuration. Its default independent behavior and existing tests remain valid.
A prepared BookSessionView uses that SAME model for both formats. T10's player
components already consume it; no second model solely to reuse a compact view.
Split the ordered writer into its own app file if needed to keep responsibilities
small. Native events/effects stay in focused extensions/files, not a giant new
switch inside the existing reader capture path.

Pair Details still offers Read and Listen. Prepared compatible entries enter the
shared destination; other entries retain the independent destination. Explicit
Listen from Read seeks then plays only after current success. Opening/restoring
state itself never fabricates user navigation; arbitrary relaunch never autoplays.
The exact entry-intent policy and first-choice sequence must preserve R06 and be
covered by native tests before UI/device acceptance.

After preparation first exposes a map, ask which raw position to adopt: reading
or listening. Persist adoption against that map generation. A replaced/incompatible
map cannot reuse the old adoption silently. Retain both independent raw positions;
choosing a start is explicit, and a gap cannot become a trusted canonical position.
Provide the minimum truthful stay/explicit-independent alternative needed for
switching; richer nearby-passage/retry UI stays T13. Continuous highlight/follow
animation is T12; T11 must still navigate on explicit mode switches and suppress
programmatic feedback. Ignore highlight effects until T12, without implying that
live highlighting is complete.

## Native integration details for Task2

- Extract a `Features/Reader/ReaderContentView.swift` leaf for the existing
  navigator, page controls, Contents/Appearance and saved feedback. Both independent
  and shared parents pass their already-owned model. The leaf never creates a
  writer/player, calls open(), or closes the book when presentation changes.
- BookSessionView owns the opt-in model across Reader/compact/full changes. Only
  leaving the book destination closes it. Reader mounting/restoration and explicit
  mapped navigation are sequenced before enabling a completed mode-switch result;
  hidden pages do not receive playback-tick work.
- An explicit Listen request must first join the latest accepted reading move/
  capture. It cannot seek the old retained position while a new page is still
  being resolved. A stationary/no-op drag keeps the exact prior resume time. A
  superseding Read/Pause/selection cancels the pending Listen intent; a late
  capture cannot autoplay. An unresolved timeout exposes the truthful switch
  choice rather than using an old precise anchor.
- Read during a native seek pauses immediately, then uses the current successful
  confirmed position if completion can be joined under the existing bounded
  lifecycle. It never maps the desired unconfirmed target. A timeout remains
  paused and explains the unavailable switch; newer user intent wins.
- Pair Details Listen is explicit user intent, not an app-launch restore. In a
  compatible/adopted shared session it follows R06 (seek if needed, then Play).
  Cold state restoration itself never autoplays. First-choice adoption preserves
  both raw positions, then honors the still-current entry intent only where it
  has trusted correspondence; an uncertain passage needs explicit alternatives.
- Treat reducer navigation effects from playback ticks as derived progress for
  T11; continuous on-screen following/highlighting remains T12. Execute source
  navigation on explicit mode-switch/adoption commands now. Programmatic movement
  is still origin-tagged and never becomes a reader-selection event.
- Independent use explicitly clears active synchronization metadata before raw
  progress changes. Old-map metadata stays decodable, but only current validated
  generation can supply active sync. Invalid restored canonical/pending state
  requires re-adoption; it never discards the independent raw positions.
- Validate published maps with current source fingerprint/signature/index and
  AlignmentMap envelope pipeline version. Preserve saved transcription provenance;
  do not instantiate Speech just to compare a current provider/model. A source/OS
  signature mismatch produces an independent/reprepare explanation without
  automatic processing. Load once per active owner, not on each mode switch.

## Task 1 — Durable pure state and storage contract

**Worker ownership:**
- Modify `BookSync/Alignment/SyncProgress.swift`.
- Create `BookSync/Alignment/SyncProgressSnapshot.swift`.
- Modify `BookSync/Storage/LibraryModels.swift` and `LibraryRepository.swift`.
- Extend `BookSyncTests/Alignment/SyncProgressTests.swift` and storage tests;
  create `BookSyncTests/Alignment/SyncProgressRestorationTests.swift` if useful.
- No native app/PBX, external docs, phone, fixture-library or preparation edits.

**Produced interfaces:**
```swift
public struct SyncProgressSnapshot: Codable, Equatable, Sendable {
    public let authority: SyncAuthority
    public let revision: UInt64
    public let readerSentence: String?
    public let audioTime: Double?
    public let mappedSentence: String?
    public let lastTrustedSentence: String?
    public let resumeTime: Double?
    public let pendingSeekTarget: Double?
}
// Extend existing reducer without changing existing default behavior.
public init(map: AlignmentMap, restoring snapshot: SyncProgressSnapshot) throws
public init(map: AlignmentMap, independentReaderSentence: String?,
            independentAudioTime: Double?) throws
public var snapshot: SyncProgressSnapshot { get }
public mutating func adoptReading(_ sentence: String?) -> [SyncEffect]
public mutating func adoptAudio(_ time: Double) -> [SyncEffect]
```
`SyncAuthority` becomes Codable. Snapshot memberwise initialization must be public
for adapter/tests; any additional small validation/error type is reported in the
worker contract before native integration.

Storage adds optional `SessionSnapshot.synchronization` metadata containing
`mapGeneration: UUID`, `revision: UInt64`, `pendingSeekTarget: Double?`.
Use a focused Codable/Equatable/Sendable SynchronizationMetadata value and public
initializer. Existing raw/audio/canonical/lastTrusted/resume fields remain the
single stored position values; do not duplicate them in a second state blob.
Old records decode with nil metadata. Validate pending target finite/in original
duration and nondecreasing state revisions. Check current published generation
inside the actor on modified synchronized session/import writes, along with CAS.
Historical reads/job-only updates remain valid after replacement; explicit clearing
and fresh adoption remain available. No dependency or new package target.
The independent-position initializer is effect-free at reading/revision0; use it
before first adoption. The restoring initializer is strict established-state
restoration, not an implicit seed bypass for missing canonical state.

A behavioral storage RED can use only currently existing APIs (unknown fields
are currently discarded), rather than count a missing Swift symbol as failure:

```swift
@Test func synchronizationMetadataSurvivesSessionRoundtrip() throws {
    let input = Data(#"{"mode":"reading","eventRevision":3,"synchronization":{"mapGeneration":"00000000-0000-0000-0000-000000000011","revision":3,"pendingSeekTarget":12.75}}"#.utf8)
    let decoded = try JSONDecoder().decode(SessionSnapshot.self, from: input)
    let output = try JSONEncoder().encode(decoded)
    let dictionary = try #require(JSONSerialization.jsonObject(with: output) as? [String: Any])
    #expect(dictionary["synchronization"] != nil)
}
```

Pure restoration GREEN keeps the expected original-media seek unchanged across
serialization; build the existing generated s2 map with trusted span12...15s:

```swift
var original = SyncProgress(map: map)
_ = original.handle(.readerSelection("s2"))
_ = original.handle(.listen)
_ = original.handle(.seekCompleted(revision: original.revision, success: true, actualTime: 12))
_ = original.handle(.read(pausedTime: 12.75))
let data = try JSONEncoder().encode(original.snapshot)
let saved = try JSONDecoder().decode(SyncProgressSnapshot.self, from: data)
var reopened = try SyncProgress(map: map, restoring: saved)
#expect(reopened.handle(.listen) == [.seek(time: 12.75, revision: reopened.revision)])
```

- [x] Write behavioral RED using existing generated map fixtures. Demonstrate
  Read at actual12.75s→snapshot/recreate→Listen seeks12.75s; new reading selection
  instead seeks that sentence start. Default init and existing D02 tests remain.
- [x] Cover every R06 table row, backward/replay, programmatic/layout no-ops,
  paused browsing authority, repeated Listen, newer seek/read/pause supersession,
  malformed bounds/IDs and revision overflow without wrapping.
- [x] Preserve last trusted counterpart through gaps while canonical remains nil.
  Adopt reading/audio without invented mapping or unsolicited Play. Restore a
  pending seek as unconfirmed; a later explicit Listen can reissue safely, never
  autoplay or wait forever for a callback from a previous process.
- [x] Implement snapshot/state support with no platform dependencies. Validate
  restored times, canonical/trusted consistency and version-compatible identifiers;
  the native adapter additionally validates IDs against actual source sentences.
- [x] Add backward-compatible metadata roundtrip/invalid-time tests; verify a whole
  session update still uses one event CAS and preserves complementary job/map data.
- [x] Run focused progress + all storage tests; retain actual RED/GREEN, commands,
  result counts and byte fingerprints in the ignored worker report. No app claims.
- [x] Return the exact final public contract for Task2 and freeze owned files for
  independent task-scoped spec/quality review. No worker commit.

## Task 2 — One native book session and reader/player switching

**Worker ownership after Task1 review:**
- Create `BookSync/Progress/ProgressCoordinator.swift` for pure-state/storage
  conversion, adoption/map-generation gating and ordered effect intentions.
- Modify `Features/IndependentUse/IndependentUseModel.swift`; create focused
  synchronized-session extensions and `IndependentSessionWriter.swift` as needed.
  Report exact new paths before native builds so root can add app refs.
- Create `Features/Reader/BookSessionView.swift` and `ReaderContentView.swift`;
  modify `Features/PairDetails/PairDetailsView.swift` and IndependentUseView to
  reuse the single reader leaf without copying its controls/lifecycle.
- Extend player components only where actual shared composition needs it; retain
  transport/rate/accessibility behavior and one concrete native model.
- Add `BookSyncTests/ProgressHosted/ProgressCoordinatorTests.swift` and
  `BookSyncUITests/ProgressSwitchingUITests.swift` for generated real reader/player
  switching. Minimal explicit DEBUG-only generated fixture seeding may modify
  LibraryView and add `Features/Library/ProgressReviewFixture.swift`; use known
  generated file fingerprints and no Speech. Root owns PBX references.

**Consumed contract:** Task1 snapshot/adoption API, SessionSnapshot metadata,
existing AudioPlayer.beginSeek and sampled position, PublicationSession validated
navigation/restore/capture, and IndependentSessionWriter serial CAS/close. Native
intent completions carry reducer revision plus active model/navigation generation.
Storage CAS event revision and reducer effect revision have distinct purposes;
never use a persistence tick to accept a stale seek or rebase another writer.

- [x] Write real generated-media RED for a trusted Read→Listen switch and exact
  no-movement resume; missing methods/zero-selected tests do not count as RED.
- [x] Enable shared use only for ready/readyWithGaps, a published compatible map,
  and no library integrity issue. Retry/preparing/failed/needsAttention retains
  independent use, including when a previous pointer remains. Load bounded map
  through repository.loadMap with current source fingerprints, source signature, index IDs and map/pipeline validation. Use saved
  transcript provenance; don't instantiate Speech or require a provider download.
  Map absence/incompatibility leaves independent use and clear status.
- [x] Add an opt-in shared model that opens needed reader/player once and keeps
  one writer for full/compact/reader presentations. Do not close/reopen to switch.
- [x] Require explicit first raw-position adoption after new map availability,
  persisted per generation. Handle changed map/unknown raw anchor/time and gaps
  without a silent seek. User choices get stable native accessibility labels.
- [x] Apply read-authority page/Contents/Continue events to the pure reducer;
  explicit Listen completes current native seek before Play. Read pauses at an
  actual confirmed time then navigates its trusted sentence with programmatic
  suppression. Unmoved Read→Listen retains exact time; a new anchor supersedes it.
- [x] Route timeline/skips/rates into the same authority; reject stale native
  seek/nav callbacks and preserve explicit Pause/Read during pending work. Browsing
  while listening stays preview until Read/Continue. Appearance/rotation add no
  user progress. No automatic precision across a gap.
- [x] Save raw/canonical/lastTrusted/resume/revision/adoption together through the
  same writer at required boundaries. Keep T10 cadence and close/drain behavior.
  Validate reconnect/restart while saving and failed/stale writes without rebase.
- [x] Compose compact in Reader and full Player from that same owner; explicit
  switch buttons are understandable and do not expose implementation jargon.
  Show experimental sync status and minimal unmapped switch choices. Keep live
  highlight/follow completeness marked T12.
- [x] Run focused native/hosted and genuine generated UI switches, reader restore/
  controls/swipes and player regressions affected by integration. Use public Alice
  only when needed; no private screenshots, preparation or full unchanged research
  suite. Freeze code/report for exact independent review and corrections.

## Task 3 — Root review, device acceptance and one T11 commit

- [x] Root adds exact native/hosted/UI refs, verifies public contract/source IDs
  against installed/pinned APIs, and keeps reproducible commands in README.
- [x] Independently review each deliverable and fix material findings with scoped
  follow-up. Submit the exact code, tests, configuration, and completion record
  for final independent review before committing.
- [x] Signed build/strict signature and focused physical tests using generated/
  public repositories. The owner checks prepared Alice switching and resume
  without movement. The generated iPhone and simulator cases verify new reading
  navigation seeks, cross-chapter movement, and reopening.
- [x] Preserve phone library with count/folder-ID hashes, no record copies. Remove
  only owned/hash-verified simulator fixtures. Record actual OS and proof limits.
- [x] Update SPEC only for actual bounded design defaults and TASKS/report with
  evidence after the checks pass. Prepare one detailed T11 commit. Commit and
  fast-forward locally after approval of the exact staged proposal. Record the
  integration result with the local verification evidence.

## Execution setup and acceptance boundaries

Reuse clean managed02b9 on codex/progress-coordinator at d73ac10; original
codex/implementation stays clean there until the accepted T11 commit. All T10
23 committed hashes and its review evidence are retained under main ignored
LocalReports/T10-Player/FinalReview. T10 scratch is archived/removed; do not redo it.
Simulator4218EBC6-856E-448B-865D-58BC8EA81360 has0 library pairs; its owned test
inputs were removed. Explicitly stage generated inputs and record IDs/hashes before
new UI runs. Warm simulator DD /private/tmp/booksync-t08-derived; cached packages
main .build/SourcePackages. Only one simulator/build operator at a time.
Root alone owns physical phone/signed DD. Owner's iPhone15 Pro is measured
27.2.1 build24B156. Task1 requires no phone. T04Q stays parked and full accuracy
remains unaccepted; no experimental result is promoted into route acceptance.
