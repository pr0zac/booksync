# T10 standalone audio player implementation plan

> **For agentic workers:** Use subagent-driven-development for this cohesive
> player deliverable and independent review. Make one detailed T10 commit after
> acceptance, including task status and this plan. Existing SPEC/TASKS and the
> owner's standing instruction authorize autonomous routine choices; do not ask
> for a new design, execution-menu or local-integration approval.

**Goal:** Provide usable MP3/M4B transport, chapter/rate controls and reliable
independent position restoration without disturbing the accepted EPUB reader.

**Architecture:** Extract AVPlayer mechanics from IndependentUseModel into the
existing BookSyncAudio package. Keep that model and its single ordered writer as
the listening destination's persistence/lifecycle adapter. Full/compact views
share one model/player; no competing session writer or new progress coordinator.

**Tech Stack:** Swift6, AVFoundation, SwiftUI/UIKit, iOS26+; installed SDK27.2.
BookSyncAudio also builds on macOS15. Existing pinned packages/licenses unchanged.
**Spec:** [SPEC.md](../../SPEC.md) R04/R08, part A07; [TASKS.md](../../TASKS.md) T10,
completed T03/T05/T06 and accepted T09 commit `88a380d4321a35f5365606ee14d3dbd008d70c29`.

## Global Constraints

- “Use one authority at a time for progress.” Keep the existing serial writer,
  event revision/CAS, complementary reader state and same-pair close/open handoff.
- “Store original-media timeline positions, not wall-clock listening duration.”
  Speed does not change alignment timestamps; never use a duration ratio.
- “Save playback progress at least every five seconds while playing and immediately
  on pause, seek completion, mode switch, and lifecycle transitions when allowed.”
  Schedule periodic saves from a monotonic clock, with a four-second interval
  margin; sample valid original-media time, not elapsed clock time. A pending seek
  cannot publish or save an unconfirmed transient native time.
- “Process long audio with bounded buffers and durable checkpoints.” Playback uses
  lazy native AVPlayer; no whole-audiobook Data load or decoded buffer. No ASR,
  preparation, alignment/index/model-version changes or backend work in T10.
- “Never silently upload books, audio, transcripts, or reading history.” Use only
  generated/public inputs for automation. No private phone screenshots/record
  backups, raw NSError/path logs or publication text traces.
- Preserve original files, validated app-owned source paths, MIME overrides and
  all reference restrictions. Existing audio storage is extensionless `audio`.
- “Do not unexpectedly resume after an interruption or after unplugging headphones.”
  Preserve current interruption/route/inactive pause safety. T14 adds complete
  background, lock-screen, remote/headset and broader route acceptance later.
- No packages, tool installs or machine-wide changes. New BookSync/Audio sources
  belong to SPM automatically; do not also add them to native app sources.
- Preserve accepted T09 source mapping, native swipe/no-op behavior and selection
  confirmation. Extend its bounded callback join to a three-second close-result
  boundary, retaining ordered persistence/handoff drains when storage takes longer.
- Workers are not alone. Do not revert root's docs/PBX edits. No commits,
  delegation, phone use or private-media inspection by the implementer.

## Bounded UI and persistence decisions

The existing Listen destination opens the full player. Add a compact transport
presentation and an explicit expand/collapse control in that same destination;
both use one player/model without a navigation/close event between them. Full
player shows original elapsed/duration, seek timeline, Play/Pause, ±15-second
skips, prescribed rate menu and chapters when available. Compact shows title,
current position, Play/Pause/skips and expand. Use native controls, accessible
labels/values and Dynamic Type, with truthful loading/seeking/error states.

Rates are exactly0.75×,1×,1.25×,1.5×,2×. Initial1× and app-wide local retention
through a focused UserDefaults store are implementation defaults, not an owner's
new confirmed choice. Speed preference is separate from SessionSnapshot, so no
storage schema/dependency change is needed. A paused rate change stays paused.

R09's compact player alongside EPUB content is composed in T11 with its shared
progress authority. T10 produces a usable compact component/presentation, while
T11 integrates that component into Reader without a second same-pair writer.
The final product requirement is unchanged; T10 does not introduce automatic
mapping or simultaneous independent reader/player authorities as a shortcut.

No chapter metadata is a normal MP3 state. Chapter failure leaves a usable
playable timeline and a truthful chapter-unavailable state. Chapter titles/start
seconds assist audio navigation and never establish EPUB correspondence. Use
finite native starts, deterministic title fallback and stable per-load identities.
Only read needed title/time metadata; do not load artwork or transcript content.

## Checked platform boundaries

Official Apple docs are queried through Context7 and primary Apple documentation:
[seek completion](https://developer.apple.com/documentation/avfoundation/avplayer/seek(to:tolerancebefore:toleranceafter:completionhandler:)),
[default rate](https://developer.apple.com/documentation/avfoundation/avplayer/defaultrate),
[chapter loading](https://developer.apple.com/documentation/avfoundation/avasset/loadchaptermetadatagroups(withtitlelocale:containingitemswithcommonkeys:)).
Installed iPhoneOS27.2 SDK headers/Swift interface confirm exact availability.

```swift
let finished = await player.seek(to: target,
    toleranceBefore: .zero, toleranceAfter: .zero)
player.defaultRate = selectedRate // next Play; changing it does not start playback
let locales = try await asset.load(.availableChapterLocales)
if let locale = locales.first {
    let groups = try await asset.loadChapterMetadataGroups(
        withTitleLocale: locale, containingItemsWithCommonKeys: [])
    // Build plain title/time values here, within this metadata helper.
}
let title = try await item.load(.stringValue)
```

A superseding seek and cancelPendingSeeks complete an older callback with false.
Install request/item generation before cancellation, reject stale completions,
and resample native currentTime after current successful completion. Periodic
callbacks occur on jumps/start/stop too; do not publish a queued pre-seek value
once a newer seek wins. Keep current paused/playing intent distinct from the
state captured when a seek started. Pause/close can never be undone by completion.

Use defaultRate for subsequent Play and rate only for intentionally active
playback. Ready items support1–2×; canPlaySlowForward governs0.75×. A supported
file remains playable if a preferred rate is unavailable, with truthful effective
rate feedback. Native seconds and repository duration may differ slightly for
codec padding: enforce valid persisted bounds without rescaling timestamps or
fabricating the requested target as a completed seek position.

Wait for readyToPlay before restore; a rejected/canceled restore cannot become
successful zero progress. Handle item/player failure and failedToPlayToEndTime.
Metadata helpers build plain Sendable title/time values inside a nonisolated
helper; AVTimedMetadataGroup/AVMetadataItem must not cross actor boundaries.
Keep AVPlayer/AVPlayerItem lifetime on MainActor. Retain/remove observer tokens
on the same player, invalidate late callbacks on close/replacement, cancel loads.
Preserve the existing iOS audio-session activation/deactivation owner; keep
AVAudioSession out of the macOS-buildable package or guard its platform use.

## Task 1: Complete the cohesive standalone player and controls

**Worker ownership/files:**
- New `BookSync/Audio/AudioPlayer.swift` for public native player mechanics and
  small Sendable chapter/state values. BookSyncAudio is already app/test linked.
- New `BookSync/Features/Player/PlayerPreferences.swift`,
  `FullPlayerView.swift`, `CompactPlayerView.swift`; one responsibility per file.
- Add `BookSync/Features/Player/ForegroundAudioSession.swift` for the minimal
  shared foreground transition owner required by actual C1 session warnings.
  Use async27+ APIs and a serialized off-main26 fallback, with explicit owner/
  intent reconciliation. This handles platform singleton transitions; T14 still
  completes background/remote/extended interruption behavior.
- Modify `Features/IndependentUse/IndependentUseModel.swift` and View for adapter,
  commands, single-writer persistence and actual full/compact presentation.
- Minimal DEBUG-only `Features/Library/LibraryView.swift` fixture path/format
  selection if required to exercise M4B through the existing review route.
- New `BookSyncTests/Audio/AudioPlayerTests.swift` (automatic SPM target),
  `BookSyncTests/PlayerHosted/PlayerControlsTests.swift`,
  `BookSyncUITests/PlayerControlsUITests.swift`.
- Extend only relevant audio portions of
  `BookSyncTests/IndependentUseHosted/IndependentUseTests.swift`; retain reader
  tests/acceptance. Existing DemoPlayer and decoding/transcription stay unchanged.
- New deterministic `PlayerTimeline.mp3` and `PlayerChapters.m4b` under
  `BookSyncTests/Audio/Fixtures/`, generated by
  `Scripts/generate_player_fixtures.py`, with fixture README updates. Original
  four-second AudioPulses inputs stay byte-identical. New audio is60 seconds of
  generated non-speech tones/silence; M4B chapters start0,20,40s with plain titles.
  Codec versions may change bytes; record version/hashes and verify native timing.
- Root owns PBX entries, README/SPEC/TASKS/report/plan and final integration.
  Report any adjusted focused path before its first native build.

**Consumed interfaces to preserve:**
```swift
IndependentUseView(bookID:mode:repository:)
IndependentUseModel(id:mode:repository:)
@discardableResult func beginClose() -> Task<Bool, Never>
func readingPosition(_ data: Data, chapter: String?, progression: Double?,
                     sourceAnchor: String? = nil)
func audioPosition(_ time: Double)
func flush() async -> Bool
```
Existing published audioReady/playing/time/duration and ordinary reader entry
points remain compatible. Readium/source operations are not moved into Audio.

**Produced boundary:**
```swift
// All platform player operations are MainActor; keep additional details private.
public struct AudioChapter: Identifiable, Equatable, Sendable {
    public let id: Int
    public let title: String
    public let start: Double
}
@MainActor public final class AudioPlayer {
    public init()
    public func open(url: URL, mimeType: String, durationLimit: Double,
                     initialTime: Double, rate: Double) async throws
    public func play()
    public func pause()
    public func seek(to seconds: Double) async -> Bool
    public func setRate(_ rate: Double)
    public func stop()
}
// Snapshot/state callbacks and test scheduling barriers may be focused additions.
// Report the final public signatures; no generic command queue or reducer layer.
@discardableResult func seekAudio(to seconds: Double) -> Task<Bool, Never>?
@discardableResult func skipAudio(_ seconds: Double) -> Task<Bool, Never>?
func setPlaybackRate(_ rate: Double)
```
Model publishes effective playbackRate, chapters, seeking and valid original time
from the one player. Its preference store has injectable UserDefaults and a1×
default; invalid stored values fall back without changing a book record.

- [x] **Step1 — Behavioral RED on the existing UI.** Add a generated-only opt-in
  UI check that opens the existing valid MP3 Listen route and requires the Audio
  position slider and playback-speed/skip controls. Build with only existing app
  APIs, run it and retain the actual missing-control failure. Missing symbols,
  compile/resource failures and zero-selected tests do not count as RED.
- [x] **Step2 — Native player and fixture tests.** Use real AVPlayer/AVAsset on the
  generated files. Verify actual metadata starts/titles, unchaptered MP3 timeline,
  interior ±15 skips, endpoint clamp and source-time rate behavior. Write failure
  cases before behavior; keep phase-specific compile/setup failures separate.
  No fake renderer/player or whole-decoded-audio allocation. A tiny barrier after
  a real native completion may deterministically delay delivery for stale tests.
- [x] **Step3 — Minimal player extraction.** Keep MIME/reference restrictions:
```swift
let asset = AVURLAsset(url: url, options: [
    AVURLAssetOverrideMIMETypeKey: mimeType,
    AVURLAssetReferenceRestrictionsKey: NSNumber(value: 0xFFFF)
])
```
  Validate playable local unprotected audio and finite time, observe readiness,
  restore without autoplay and expose actual failure. Do not touch prep validity.
- [x] **Step4 — Ordering and persistence.** Exercise two rapid native seeks with
  reversed delivery, seek then pause, seek then close/reopen, item replacement,
  canceled/failed completion and queued old ticks. Only the current successful
  completion saves sampled native time; every failure preserves known valid
  progress. A current pause/close intent prevents delayed playback restart.
  Join accepted work under the existing total3s close deadline; on timeout cancel
  and report incomplete save, never invent the desired target. Deactivate the old
  iOS audio session promptly so delayed close cannot deactivate a newer player.
- [x] **Step5 — Original-time periodic saves.** Use a monotonic four-second
  foreground save schedule while playing, canceled on pause/close. Sample valid
  actual/confirmed original time; skip unconfirmed transient seek state. Verify
  at0.75× a saved position advances within5 wall seconds even though fewer than5
  media seconds elapsed. Verify immediate seek/pause/lifecycle saves and preserve
  the entire complementary reader/job/map state. No storage schema change.
- [x] **Step6 — Preferences and no autoplay.** Test across store recreation:
```swift
let name = "BookSync.T10." + UUID().uuidString
let defaults = UserDefaults(suiteName: name)!
defer { defaults.removePersistentDomain(forName: name) }
let preferences = PlayerPreferencesStore(defaults: defaults)
preferences.save(rate: 1.5)
#expect(PlayerPreferencesStore(defaults: defaults).loadRate() == 1.5)
```
  On actual paused player, changing rate keeps original position/paused state;
  Play/Pause/Play retains selected rate, and reopen restores independent time.
  Allowed presets are exactly SPEC R04's list; malformed preferences use1×.
- [x] **Step7 — Native full/compact UI.** Use the same model/AVPlayer through
  expand/collapse without another opened event, close, time reset or rate reset.
  Timeline draft stays stable during dragging; submit on release. Chapters seek
  their real native start. Show no-chapter vs unavailable states truthfully and
  keep the timeline usable. Add VoiceOver labels/values, native large-text/light/
  dark layout and actionable missing/corrupt-media handling. Don't expose pipeline
  jargon. Reader compact composition belongs to T11 as recorded above.
- [x] **Step8 — Final affected checks.** Run new native AudioPlayer and existing
  AudioDecoder tests; hosted PlayerControls/IndependentUse/ReaderControls and
  relevant rendering regressions; real player UI plus accepted reader native-menu
  and forward/back swipe UI. Preserve original public Alice regression staging.
  Record actual commands/counts/skips, source hashes and RED/GREEN. Freeze code
  before exact independent review, generic signing and device checks by root.
- [x] **Step9 — Report and handoff.** Write the ignored task report with final
  public interfaces, generated IDs/hashes, commands/results and concerns. Return
  status/test summary only. No worker commit, phone operation or delegation.

## Task 2: Root integration, independent review and acceptance

- [x] Add exact app/hosted/UI/resource PBX refs, avoiding duplicate SPM membership.
  Leave ordinary hosted and existing opt-in UI schemes intact. Check project IDs.
- [x] Inspect actual generated full/compact, chapter, rate, light/dark and large-
  text UI. Retain artifacts/diagnostics, not private content. One simulator operator.
- [x] Independent read-only exact code/tests/config/docs review against this plan
  and SPEC; fix material findings, run affected checks and obtain scoped follow-up.
- [x] Signed generic app/strict signature, focused physical tests and owner audible
  seek/rate/chapter/reopen check on installed app, with no ASR/private captures.
  Use count/folder-ID hashes for preservation, not reading-record backups.
- [x] Remove only owned generated simulator entries/inputs after hash verification;
  preserve unknown data, host-managed worktree and original user files.
- [x] Update spec defaults, TASKS/report with measured outcomes/limits. Only then
  mark T10 and prepare exact final status review + one detailed task commit.
- [x] Prepare the exact reviewed proposal for one detailed task commit and local
  fast-forward into clean original codex/implementation; no push. Integration
  executes after final read-only review and is recorded in ignored local evidence.
  Archive verified task evidence before removing only this plan's scratch.
  Continue to T11 when no input is needed.

## Verification setup and baseline

Managed02b9 is reused clean at88a380d on new `codex/audio-player`; original main
codex/implementation is clean at the same commit. Accepted T09 source14 hashes
and owner verification are the baseline; do not repeat an unchanged full229 suite
or private long-book processing merely for setup. New BookSyncAudio behavior and
shared lifecycle changes get the focused native/hosted/real UI checks above.

Simulator4218EBC6-856E-448B-865D-58BC8EA81360 (iPhone18 Pro/iOS27.2), warm DD
`/private/tmp/booksync-t08-derived`; packages
`/Users/zac/Development/booksync/.build/SourcePackages`. The simulator's ordinary
library has0 books and owned T09 Documents inputs were removed. Stage generated
inputs deliberately and record IDs before use. Required public Alice diagnostic
source is main `LocalReports/T07-Preparation/PhoneSample/Book.epub`, SHA-256
`4f81245d31380ac1d6eafb9a321e3691369bc70985736ae4bccf849a4f784036`.

Root owns separate signed DD `DerivedData/D03-Phone` and physical iPhone15 Pro,
measured iOS27.2.1 build24B156. Keep app's existing three phone pairs unchanged.
No changes to global signing settings. Build caches can be reused; do not reset
simulator services, uninstall app or install tools as incidental setup.

## C1 independent review and bounded correction

Full C1 review verifies20 proposed/16 implementation hashes and finds4 material
issues: main-thread session transitions; superseded seek/replay losing play
intent; late completion replacing fatal recovery and an early observer gap;
close's deadline excluding persistence/previous handoff. The corrected foreground
helper has a concrete app source path above. SDK proves async activation and
deactivation are27+;26 blocking calls must run on the serial background fallback.

Retain accepted ordered persistence independently of the bounded close result.
Caller can receive incomplete status by3s while an ordered drain fences a later
same-book open; do not abandon old writes or redesign storage schemas. Keep normal
reader behavior. Historical T09 tests established bounded renderer/settlement
waits with normal writes, not a blocked final drain. The related report is
corrected to distinguish those evidence boundaries. All4 fixes require targeted
RED/GREEN, full corrected freeze and scoped independent follow-up before signing.

## Candidate2 checkpoint

All4 review corrections pass scoped follow-up. Native16functions/22invocations,
hosted52/72 (1unrelated optional skip),3realUI flows and signed build/strict
signature pass; final bundles have zero runtime/build warnings/errors. Source17
hashes stay fixed. Root views the actual generated dark/large/full/compact/rate
captures. Phone testing and owner audible foreground acceptance remain pending;
T10 is not yet checked or committed. README now supplies reproducible player
fixture/test commands; that documentation receives final evidence/status review.

## Final acceptance checkpoint

C3 changes only one hosted handoff test to call the real reader startup/restore
path. Device diagnostics show a different page at exact capture validation,
with no confirmed write to overwrite; source inspection identifies an omitted
startup step. The corrected settled-handoff test retains original checks and
adds close success. All temporary probes are removed;16/17 hashes equal C2.
Independent scoped review approves the correction and its bounded proof scope.
C3 simulator14/20, phone14/20 and8/8 targeted repetitions pass without warnings;
unchanged phone player/reader24/31 also pass. Owner confirms every Genefather
foreground player check. This is not a claim about every early startup tap.

Same3 phone entries remain by count/folder-ID hash; no record backups. Only3
owned/hash-verified simulator pairs and4 test inputs are removed;3→0, normal
launch succeeds. T10 deliverable/acceptance are checked. Final immutable
code/tests/config/docs evidence/status review gates the single commit and local
fast-forward; exact integration outcome is retained under ignored
LocalReports/T10-Player/FinalReview. Full background/remote/headphone checks stay
T14; compact in Reader/shared switching follows as T11. Full accuracy remains
unaccepted. No private preparation or backend work was added.
