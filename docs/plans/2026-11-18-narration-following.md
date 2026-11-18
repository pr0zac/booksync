# T12 live narration following implementation plan

> Use subagent-driven development for this focused feature and independent review
> of the exact proposed commit. The owner has approved continuous execution and
> one task commit. T11 is verified and committed as `7918584`.

**Goal:** Show the current narrated sentence while the prepared book's Reader is
visible. Follow pages and chapters, let the user browse without moving audio,
and return to the current narration on request.

**Architecture:** T11 remains the single source of playback time, progress
and user intent. Attach one small main-actor narration follower to its model
and reuse `PublicationSession.highlight` and `clearHighlight` on the existing
Readium navigator. Drive display with the current trusted map lookup and the
existing following state. Keep decoration and navigation outside the writer.

**Tech stack:** Swift 6, SwiftUI, AVFoundation, pinned Readium 3.11.1 and WebKit.
**Spec:** [R07 and A05](../../SPEC.md), [T12](../../TASKS.md). Same app, one active
book owner, current published map only, iOS 26+.

## Global constraints

- The actual confirmed original-media position is the source of narration.
  Skip, seek and speed update through T11. No desired seek target is highlighted.
- Use the exact indexed EPUB source range. Never guess across a gap, use page
  ratios, search repeated text, or stretch timed spans. A continuity span that
  the map already trusts may keep the sentence during its internal pause.
- Leave independent Reader and Player, first adoption, gap handoff and ordered
  persistence intact. Programmatic navigation cannot create a progress write or
  audio seek. All sound remains owned by the original T11 player.
- Defer background audio and remote controls to T14. For current foreground use,
  reconcile the confirmed position and highlight when Reader becomes visible or
  the scene returns active. No per-tick WebKit work in full Player or offscreen.
- Never copy private book records, media, covers or transcripts into test outputs.
  Use generated fixtures and existing prepared public Alice for owner listening.
  Readium trace logging stays disabled. No transcription/model downloads/deps.
- Keep separate proof boundaries for map lookup, exact DOM application, and visible
  playback latency. The accepted 0.5-second display target does not authorize
  changes to the map or acceptance thresholds. Full accuracy study remains parked.

## Task 1 — Connect the existing sentence renderer to the shared session

**Worker owns** `BookSync/Features/Reader/NarrationFollower.swift`, the existing
`BookSessionView.swift`, `IndependentUseModel.swift` and its synchronization
extension, focused `ProgressCoordinatorTests.swift` extensions or a dedicated
`BookSyncTests/Reader/NarrationFollowerTests.swift`, and
`BookSyncUITests/SynchronizationTests.swift` if needed. Touch PublicationSession
only for a narrowly demonstrated renderer edge. Preserve independent paths.
Root owns Xcode project references, documentation, phone, and final integration.

**Inputs already available:** `coordinator.progress.following`, authority,
`coordinator.map.sentence(at:)`, `player.position`, `canSampleAudio`, `seeking`,
`readerMounted`, `fullPlayer`, explicit Read/Continue/layout and native browse
callbacks. `PublicationSession.highlight(_:in:following:whileCurrent:)` decorates
an exact source range and navigates if necessary. `clearHighlight` clears cached
web views. `SyncProgress.handle(.browse/.returnToNarration)` manages follow state.
Reuse these. Avoid a second progress model or a general task/event framework.

**Proposed small adapter contract:** an actor-isolated follower accepts a
nil or exact sentence ID and the existing session/navigator. Its latest request
owns the display. Identical requests are deduplicated. A newer sentence, gap,
manual input, Reader visibility, layout, or mode/lifetime change invalidates
older display work. Keep pending JS/navigation bounded and use `whileCurrent`
before and after awaits. If a stale awaited platform action can run, the latest
clear or decoration follows it in order. No unbounded Task per playback tick.
This adapter owns no audio, storage or map provenance; model calls it at verified
transitions. Retain a small focused interface and explain any necessary deviation.

- [x] Add a concrete failing native renderer or UI assertion on T11. The generated
  Reader and playback must already be open. Assert the exact trusted sentence is
  visibly decorated, or assert Return to narration after actual browse. Prefer
  existing public APIs/runtime state for RED over missing Swift symbols. Use a
  distinct result name and preserve actual setup failures separately.
- [x] On confirmed audio position/seek and Reader reveal, resolve the current
  sentence exactly once. Apply decoration only for a visible, mounted Reader with
  adopted listening authority. Keep an existing correct highlight when the same
  sentence repeats, including map-approved brief internal pauses. Clear all
  previous highlights in audio gaps and on Read/independent mode. A seek in flight
  either clears the decoration or retains confirmed display only until its result.
- [x] Hook browse start to suspend immediately without taking audio authority or
  seeking. Show Return to narration while suspended; that action reads current
  confirmed time, resumes following, and displays it. At a gap it must not jump
  elsewhere. Keep the existing explicit Continue action and verify it pauses audio
  and takes reading authority from the selected sentence. A follower in flight
  should not clobber Read, user navigation, appearance or close.
- [x] Keep one native view identity across compact/full. Cancel in-flight work
  when hiding and show the current mapping on reveal, never the old highlight
  from a cached page. A layout change rechecks the same logical source and never
  reinterprets renderer movement as reading. No continuous WebKit work while hidden.
- [x] Run the real generated Reader with actual AVPlayer. Check exact DOM highlight
  and visible range, repeated ID deduplication, gap clear and reacquisition,
  chapter/page follow, seek and rate changes, ignore late work, manual browse,
  return, and Continue. Cover timing from known generated map boundary to visible
  range at supported rates as feasible; report elapsed and sampling limits, not
  audiobook accuracy. Use a focused in-process test hook only if needed.
- [x] Run the affected T11 shared session and switching regressions and new focused
  tests. Use the existing guarded ReaderControls + PlayerTimeline generated
  seeder for the 8–26s and 32–53s chapters and intervening gap; keep T11 fixture
  semantics. If same-chapter page following needs a third source, seed additional
  hosted-only spans rather than altering the T11 fixture. Record temporary paths,
  four generated source hashes if reusing prior entries, and simulator/app state.
- [x] Freeze and hand off source hashes, RED/GREEN evidence and test limits to root.
  Ensure existing unaffected behavior remains testable. No worker commit/device.

## Task 2 — Confirm the app and complete the task

- [x] Root registers exact app/hosted/UI file references and applies project/whitespace
  checks. Capture procedural findings and honest scope in TASKS, README and report.
- [x] Independent reviewer checks exact source/test/config/doc proposal. Resolve
  material findings and run the affected checks before follow-up review.
- [x] Signed focused physical generated/renderer checks on the owner iPhone 15 Pro.
  Reuse prepared Alice for a short real narration check near the confirmed matched
  interval, with Reader and compact Player visible. Confirm highlights advance,
  follow suspends on manual browse, and Return catches up without a seek. No broad
  private tests or new alignment processing. Record actual measured results.
- [x] Check same phone library count and folder-ID fingerprint. Remove only known
  generated simulator fixtures after hash verification.
- Review the final staged proposal before the single task commit and retain its
  exact hash and verdict with the local verification artifacts.
