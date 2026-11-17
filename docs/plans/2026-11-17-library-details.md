# Library and book details implementation plan

> **For agentic workers:** Use subagent-driven-development. This plan delivers
> one backlog task, T08; root makes one detailed independently reviewed commit.
> The owner approved the native UI/spec and automatic progression. Do not ask
> for another design approval or delegate from the assigned worker.

**Goal:** Make imported pairs usable from a native library and book-details
screen, including real basic independent Read/Listen destinations.

**Architecture:** Keep the existing repository and serial preparation coordinator.
Project display state from persisted records by stable ID. Add small backwards-
compatible independent-session/storage APIs and a bounded local cover loader.
Use existing publication policy/navigation and native lazy audio playback for
basic destinations; full reader/player controls remain T09/T10.

**Tech stack:** Swift6, SwiftUI/UIKit, iOS26+, pinned Readium3.11.1,
AVFoundation/ImageIO/Foundation. No new package, backend or model.
**Spec:** [SPEC.md](../../SPEC.md), R01/R02/R03/R04/R08/R09; T08 acceptance in
[TASKS.md](../../TASKS.md). T05/T06/T07 complete at92e0c3d.

## Global constraints

- Initial scope: personal use, iPhone, English, matching unabridged narration,
  DRM-free reflowable EPUB 2/3, and one MP3 or M4B per pair.
- Full preparation is required before automatic synchronization. Independent
  reading/listening may be used before preparation finishes.
- Keep private media and full transcripts out of Git, fixtures, logs and captures.
  Generated/public-only screenshots and device checks; no private ASR job.
- Readium trace logging stays disabled. Retain local resource/sanitization,
  archive size/path, protection and format policies. No publication scripts or
  remote resources. Do not index full book text merely to show a library cover.
- Never use page numbers, rendered character offsets or a duration ratio as the
  source of truth for synchronization. Reader/audio percentages are independent
  display indicators only. Do not change matching/pipeline/source IDs.
- Use one repository per root, bounded reads and lazy audio; preserve finalized
  checkpoints, independent progress and published maps. No fake enabled actions.
- One preparation job runs at a time. Deletion joins/cancels its work and removes
  only app-owned data. Restore keep-awake, never resurrect deleted artifacts.
- Mark T08 complete only after checks and actual normal navigation work. Record
  simulator vs device evidence, warnings and remaining limits distinctly.
- Workers are not alone; never revert others. No worker commits/delegation or
  machine-wide tool/account changes. Root owns docs/project refs/review/commit.

## Approved UI and scope decisions

A native list shows a small cover or book fallback, title/author, last-used mode,
independent saved reading/listening progress and preparation status. Open a row
for details: larger cover/title, working Read/Listen actions, separate preparation
and experimental timing availability, saved independent positions, actual storage
and confirmed deletion. Keep the existing Add Book flow and DEBUG tools.
Use system colors/type/controls, Dynamic Type and VoiceOver labels; no search,
custom art, shelf themes, settings system or new navigation framework.

Alignment availability may be qualitative (not prepared, timing with gaps,
previous timing retained). Do not parse a whole alignment map per row or invent
coverage/accuracy/completion percentages. Reading/listening progress must never
be presented as preparation or alignment coverage. Unknown progress/date is
explicitly unavailable; updatedAt is not last used because jobs change it.

Basic Read and Listen are real production destinations, available before
preparation. Reader displays the selected EPUB with previous/next and current
raw-locator restoration; only settled user gestures/page turns persist reading
position. Player plays/pauses and saves/restores raw audio time, with bounded
lazy AVPlayer and teardown. It may pause when leaving its screen in this task.
Full TOC/typography/themes, robust player seek/rate/chapter/background controls,
authority switching and live synchronization remain T09/T10/T11/T12, which stay
unchecked. Do not route arbitrary books through the hardcoded DEBUG Alice demo.

## Shared interfaces and ownership

Storage worker provides these additive contracts in BookSyncStorage:

```swift
// New optional, schema1-compatible SessionSnapshot fields (nil by default):
var lastUsedAt: Date?
var readerChapter: String?
var readerProgression: Double? // 0...1, display only

// Actor methods; validate bounds and preserve fresh job/map/source state.
func updateSession(_ id: UUID, session: SessionSnapshot,
                   expectedEventRevision: UInt64) throws -> LibraryRecord
// Require current.session.eventRevision == expectedEventRevision and incoming
// session.eventRevision == expectedEventRevision + 1, reject overflow/stale data.
func storageUsage(_ id: UUID) throws -> Int64
```

Session writes must be ordered, scope-checked after awaits and flushed before
teardown; never blindly retry an older event into a newer position. Reading and
listening writes preserve the other mode's raw position. Opening an actual
usable destination records its mode/lastUsedAt; viewing details does not.

Reader/player worker provides this production SwiftUI entry point:

```swift
enum IndependentUseMode { case reading, listening }
struct IndependentUseView: View {
    init(bookID: UUID, mode: IndependentUseMode, repository: LibraryRepository)
}
```

The native loader worker may extract shared validated publication opening before
full indexing in PublicationLoader.swift, retaining every existing policy. The
reader/player worker owns only PublicationSession.makeNavigator's optional
initialLocation parameter in PublicationSession.swift and its new feature files.
Root owns BookSync.xcodeproj references and any required Package.swift wiring;
workers send exact new paths as soon as known and coordinate builds with root.

### Task 1: T08 library, details, metadata and storage boundary

**Ownership:** Features/Library/, Features/PairDetails/,
Features/Preparation/PreparationView.swift only its narrow delete/idle wrapper,
Storage/LibraryModels.swift and LibraryRepository.swift, PublicationLoader.swift,
a small cover helper under Publication/, tests under Storage/ and LibraryHosted/.
Do not change independent-use worker files or pipeline/matcher/import semantics.

- [x] Add focused storage/presentation tests before implementation. Verify older
  schema1 records decode missing optional session fields, session updates preserve
  concurrently fresh job/map, stale event revisions reject, independent positions
  survive reopen, storage counts actual owned files and refuses symlinks.
  Examples of required observable assertions:
  `#expect(reopened.session.lastUsedAt == openedAt)`;
  `#expect(saved.job == jobBeforeSessionWrite)`;
  `#expect(saved.session.audioTime == priorAudioTime)` after a reading update.
- [x] Implement additive session fields/APIs and bounds, then run affected tests.
  storageUsage walks file metadata without reading whole media/following links;
  validate overflow and cap traversal, exclude non-owned paths.
- [x] Load a bounded raster cover using the existing validated local publication
  policy without full sentence extraction. Downsample via ImageIO to at most
  512pixels on the longest side; cap encoded input to8MiB and memory cache32MiB.
  Use `.cover` resource candidates; unsupported/missing/unsafe cover falls back.
  Avoid SVG execution/remote resources. No persistent cover framework is needed.
- [x] Implement list and ID-driven details with honest statuses for empty,
  notPrepared/preparing/paused/interrupted/failed/ready/readyWithGaps/needsAttention.
  Avoid the frozen destination snapshot fixed in T07. Preserve normal Add Book,
  prepare, retry and DEBUG routes. Wire Read/Listen to the shared real destination.
- [x] Confirm deletion; use preparation coordinator delete/join, restore the active
  model's idle state and remove its visible/cache state. Handle failure visibly;
  don't clear UI before success. Describe retained external originals truthfully.
- [x] Exercise generated light/dark/large-type presentation and live state updates,
  meaningful non-color-only labels and no conflation of timing vs completion.
  Missing source/storage/cover failures remain actionable without raw error paths.
- [x] Freeze and report files, SDK checks, behavioral RED vs compilation/harness
  failures, actual commands/counts/warnings and limits in the ignored task report.

### Task 2: T08 basic independent reader and listener destinations

**Ownership:** Features/IndependentUse/ (new), narrow optional initialLocation in
PublicationSession.swift, tests under IndependentUseHosted/; optional new native
playback adapter file outside DEBUG. Coordinate exact new paths with root.
Do not edit storage/loader/library/details/config owned by others.

- [x] Add meaningful hosted tests first with generated/public fixtures. Cover raw
  position/mode persistence across reopen, the other mode's position and job/map
  preservation, stale callbacks after close, failure/cancellation, and teardown.
  Do not claim missing-type compile errors as behavioral RED.
- [x] Implement the shared IndependentUseView API. Load by selected ID and owned
  sources; show actual EPUB or an honest failure. Restore only compatible raw
  locator; persist user-settled/page-turn locators/chapter/total progression.
  Do not emit synced progress or seek audio during restoration/layout.
- [x] Implement foreground play/pause/time, restore raw audioTime, save at least
  every5seconds and immediately on pause/close/lifecycle. Use AVPlayer without
  whole-file decoded buffers. Pause on output loss/interruption and teardown;
  no autoplay, microphone or model downloads. Keep complex T10 controls out.
- [x] Serialize progress saves and reject late callbacks after close/delete.
  Preserve fresh prep/map/session fields through the shared storage method.
  Record last used only after successful opening, never from background jobs.
- [x] Run affected hosted tests and compile iOS; freeze with exact report paths,
  commands/counts/warnings and limitations. No phone action by the worker.

### Task 3: Root integration, verification and reviewed task commit

- [x] Add exact project references, integrate both workers, run affected suites
  and full current native tests once. Build signed iOS with existing owner team
  as CLI override only. Verify actual selected test counts, not zero-selected.
- [x] Inspect generated-only library/details/destination screens; test empty,
  running, gap, failed and restored states plus dark/large type. Reuse existing
  simulator; clean only owned generated data. Preserve owner media/libraries.
- [x] Install on connected phone, check normal library/details, public Alice Read/
  Listen/return/reopen without private screenshots/content logging or ASR. Owner
  confirms both swipe directions, audible listening restoration and deletion;
  all three original phone entries remain. Cover acceptance uses generated
  raster/fallback fixtures; no private-artwork visual result is claimed.
- [x] Write T08 report/README/TASKS and clarify T09/T10 remaining features without
  changing IDs or full accuracy acceptance. Independent read-only exact combined
  review covers both task spec/quality, tests/config/docs; resolve findings,
  affected reruns and follow-up review before committing.
- [x] After acceptance, close T08 and prepare its detailed commit and final exact
  status-review package. Commit and fast-forward the clean original checkout
  only after that review passes; do not push.
