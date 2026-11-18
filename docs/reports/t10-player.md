# T10 standalone audio player

Status: **T10 acceptance checks pass, including independent code/fix reviews,
physical suites and owner foreground use.** Based on accepted T09 commit `88a380d`.
The exact final evidence/status review gates the single task commit and local
fast-forward; no push is authorized. Product scope
and acceptance are in [SPEC](../../SPEC.md) R04/R08 and [TASKS](../../TASKS.md) T10;
[plan](../plans/2026-11-17-audio-player.md) records concrete ownership and checks.

Existing Listen already restores/plays/pauses and saves independent original
seconds. T10 adds usable timeline/skips, rates, native chapters and compact/full
presentation with reliable seek ordering and persistence. The same writer and
bounded close survive; reader logic, preparation and maps stay separate.

Source/API exploration is read-only. Installed iPhoneOS27.2 SDK and official
Apple docs verify async seek/cancellation, defaultRate vs rate, native-time
observers, readiness and asynchronous chapter/title metadata. Old four-second
AudioPulses M4B has no chapters; new longer generated fixtures are necessary.
BookSyncAudio is a linked macOS/iOS package, so sources there are not duplicated
in native PBX membership. Non-Sendable metadata stays inside a nonisolated helper.

Proposed app-wide1×/presets preference avoids a SessionSnapshot schema change.
Periodic save scheduling uses monotonic clock time while saved positions remain
native original-media seconds. Compact/full share one listening owner in T10;
T11 composes compact transport in Reader under the same authority. R09's final
placement remains unchanged. T14 owns full background/lock/remote acceptance.

Main remains clean at88a380d; clean host-managed02b9 is reused on codex/audio-player.
The worker owns new player code/tests and the sole simulator/build slot. T09's
tested/owner-accepted source is the baseline;
only relevant new/affected checks will run. Private media, transcripts and phone
reading records will not be copied into diagnostics.

## Initial behavioral test

Root retains and directly reads
`LocalReports/T10-Player/Initial-UI-RED.xcresult`: one selected UI test, one actual
failure, zero skips. The generated SourceMapping3/AudioPulses pair opens Listen
and Play is present before “A playable audiobook needs an accessible seek
timeline” fails. This establishes missing transport behavior in the existing
screen. Compile failures, unavailable fixture setup and zero-selected tests are
not counted as RED. No new player success is claimed.

Root adds the new UI test to the existing opt-in target first. After the RED,
the planned3 app player/preference sources, hosted control test and2 generated
audio resources receive PBX refs. Plist syntax passes; native source ownership
checks wait until the new Swift paths exist. AudioPlayer and its native tests
remain solely in the existing linked SPM module. Original decoder fixtures and
retired synchronization demos remain outside this change.

## First frozen candidate and foreground session warning

The implementer freezes16 implementation/configuration/test/fixture paths;
root verifies its manifest SHA-256
`71247531d090143b6223bb955cde840ecf243d638d6d75b007bc9422250e164d`
and all16 current hashes. Native audio reports an interim14-function GREEN and
the first full generated player UI flow passes; combined frozen checks remain
in progress. Compiler/initializer isolation failures in Hosted1/2 are setup,
not behavioral RED. New generated fixtures retain their native chapter tags;
original AudioPulses bytes remain unchanged.

Root retains and directly reads `Hosted3-Early.xcresult`:4 functions/5 invocations
pass,0 failures/skips, with4 recorded runtime warnings. They identify synchronous
AVAudioSession activation/deactivation on the main thread as a UI responsiveness
risk and recommend the asynchronous activation API. This suite intentionally
plays audio; T09's independent-listening checks restored/paused without activating
that path. The existing foreground session owner is preserved while the exact
modern SDK API and minimal safe ownership/ordering change are investigated.
No warning-free result, final success or phone install is claimed for this
candidate. Full exact independent review will consolidate findings before edits.

## Consolidated C1 review

Independent full review verifies the staged patch
`fc7d35c9f34a180263e7af7510de1f033aaa4ae65a27f98fe36718124fb144eb`
and all20 proposed/16 implementation fingerprints, then requests changes:

1. Synchronous main-thread AVAudioSession transitions can block controls and
   starting the close deadline. Use a focused shared foreground owner with
   serialized/reconciled async27+ transitions and off-main26 fallback.
2. A canceled older native seek can clear play intent before its replacement
   installs identity; a skip can also erase explicit Play during replay rewind.
3. A late failed seek can replace fatal reopen/import recovery after controls
   hide. Readiness/failure observation also has a handoff gap.
4. Polling is bounded but a seek awaiting persistence, previous handoff or final
   writer drain can exceed the claimed total close deadline. Keep a bounded result
   separate from an ordered drain/fence; do not weaken CAS or permit late overwrite.

C1 final UI has3 passing flows,0 failures/skips, with1 recorded session warning.
The worker reports final hosted44 functions/62 invocations,0 failures,1 unrelated
optional skip and4 session warnings; required public Alice runs. These passes do
not cover the new review interleavings. Native audio14 functions pass. No C1
signed build/install is performed while the known issues remain. Player visual
screenshots were absent from C1; reader screenshots do not establish player
appearance. Corrected UI will explicitly capture full/compact/speed/chapters,
large text and light/dark presentation.

The exact SDK/official docs expose iOS27+ activate/deactivate(options:) async
throws→Bool; false without an Error is also failure. AVAudioSession is Sendable,
but OS transitions have no documented overlap/cancellation guarantee. The iOS26
fallback must serialize blocking work off main. Root permits the minimal app-side
ForegroundAudioSession helper, with no generic progress framework or fullT14.
The implementer confirms the close fix can retain ordered drains independently
of its bounded result without a storage schema/repository overhaul.

## First correction checkpoint

The correction introduces an app-internal ForegroundAudioSession owner with
serialized/reconciled asynchronous transitions and an off-main legacy fallback.
Native seek acceptance now fences identity synchronously through the public
`@MainActor AudioPlayer.beginSeek(to:) -> Task<Bool, Never>`; async seek remains.
Fatal playback failure is latched through readiness/restore and pending delivery.
Close result and ordered writer/handoff drain are retained independently so a
busy save cannot allow a later same-book session to overtake it.

Root retains and directly reads `FixRound1/Focused-Green.xcresult`:12 functions/
15 invocations pass,0 failures/skips/build/runtime warnings. Cases include held
session transitions, a forced legacy fallback on the current simulator, controlled
false/throw outcomes, newer owner during release, replay skip, native seek followed
by delayed writer/predecessor close, terminal callback and late completion.
Forced fallback is not an actual iOS26 runtime claim. The native correction log
reports16 functions green, including A's delivery before B's native installation
with both pause variants, and a posted terminal notification during real restore.
That notification injection tests failure handling, not a corrupt decoder event.

Behavioral REDs are retained separately: R1-RED2 loses Play intent when a skip
replaces end rewind; R1-RED3 also exposes delayed-writer/predecessor close, with
a4.5s safety release to keep the original implementation finite. Native RED
misses the terminal notification during restore. A zero-selected method-filter
attempt is excluded from RED. No failed assertion is removed for green.

The first corrected UI interaction pass saved7 player images, but images labeled
Dark actually stayed light. They are not accepted dark-appearance evidence.
The correction adds a DEBUG-only Listen appearance launch override for the
explicit generated UI test, leaving system/device settings and ordinary app
behavior untouched. Final UI must show actual contrast/layout in full/compact,
rate/chapters and large text. Source17-file freeze SHA-256 is
`d0bf204076a359110577ab28f268861839c7162218d1853f3b8ff6ba82b1c643`.
Combined frozen checks and exact follow-up review remain in progress; no T10
physical result, install, task completion or commit is claimed.

## Candidate 2 source and final simulator evidence

Root verifies the full22-file candidate
`4f5ce1522ad8e4e09f362b2f17841a6e9635895bca8268293ac90bfa30af6b1f`
and17 implementation/configuration/fixture hashes. Independent scoped follow-up
passes specification/quality review and addresses all4 C1 findings without a
material residual. The tracked-only R1 delta omits the new helper's body because
it was untracked when captured; the reviewer reads all79 lines directly from the
verified full candidate/index/disk. Approval therefore covers the entire new
helper. The full patch and manifests are authoritative; no omitted body is
represented as reviewed only through that partial delta.

Root retains and directly reads `Candidate2/FinalHosted.xcresult` and
`Candidate2/FinalUI.xcresult` under ignored main `LocalReports/T10-Player/`:

| Final check | Outcome |
| --- | --- |
| Native AVPlayer/decoder |16 functions/22 invocations pass,0 failures/skips. Final log preserved; unchanged original pulse fixtures. |
| Hosted five suites |52 functions/72 invocations pass,0 failures,1 unrelated optional mapped-public skip. Required public Alice runs. Total265.797s. |
| Real simulator UI |All3 flows pass,0 failures/skips. Player transport/chapters/drag/full-compact plus accepted reader menu/appearance and forward/back swipe. Total153.820s. |
| Signed generic iPhone build |Build and strict signature pass in35.77s, all17 source/configuration/fixture hashes stable,0 warning/error lines. |

Both final bundles report zero runtime/build warnings and build errors. Simulator
is iPhone18 Pro/iOS27.2 build24B8117. Native tests run on this Mac. Forced legacy
session tests execute the26-compatible backend on the current27.2 simulator;
they do not establish an actual iOS26 device result. A storage stall can delay
next open behind its ordered fence after close has returned an incomplete result.
No alignment timestamps or storage schema change follows.

Root exports/retains the7 player captures and views full large-text Dark, compact
Light and the five speed presets. Text and controls are readable; full content
scrolls at accessibility size. Actual dark frames have the expected dark native
background; earlier light captures labeled Dark are not used. The screenshots
contain only generated publication/audio metadata. Ordinary app appearance and
system/device settings are unchanged by the explicit DEBUG test override.

The phone is reachable and reports no passcode required. Root stages no book
record/history backups. Candidate2 is being installed and checked with the three
focused hosted suites against temporary generated/public repositories. Owner
foreground audible transport/rate/chapter/reopen acceptance remains pending;
background/remote/headphone and broad accessibility observations belong to later
tasks. No T10 task box or Git commit is claimed yet.

## First device attempt and connection recovery

The reviewed candidate2 installs successfully with17 implementation hashes
unchanged. A count/folder-ID fingerprint still finds the existing3 phone entries;
no reading records are copied. The first `Phone-Candidate2/Player-Final.xcresult`
is **not a pass**:7 functions/8 invocations pass before2 runner/communication
errors, with0 recorded runtime warnings and1 runner-related build error. No
application assertion failure is reported. Xcode then reports the phone locked
while attempting to relaunch its runner. A subsequent read-only lock-state query
responds successfully and reports no passcode required. This does not establish
the unfinished tests as passed.

Root retries only the affected IndependentUse suite on the unchanged installed
build, with a distinct result path. Player/reader physical acceptance remains
pending. Xcode automatically attempts local diagnostics on runner failure; root
does not open or upload its opaque partial diagnostic archive. The failed result,
command and summary are retained separately from later runs. No app code changes
or repeated simulator tests follow this device-connection event.

## Independent device retry — unresolved assertion

The shorter unchanged-build retry finishes in34.68s with13 functions/19
invocations passing and1 actual assertion failure, without build/runtime warnings
or build errors. `Independent-Retry.xcresult` reports
`nextDestinationWaitsForPendingReaderCapture`: the final source anchor is nil
rather than the expected generated source ID. This is distinct from the first
runner-disconnection failure and blocks physical acceptance. Test details show
the function completed in0.638227s, excluding exhaustion of the3s close deadline
as its explanation. The original implementer is investigating capture validation
versus handoff/write ordering using narrowly scoped generated-only diagnostics.
No product fix or weakened assertion has been accepted. The unchanged player/
reader suites run separately while this check is isolated.

`Player-Reader-Retry.xcresult` separately passes all24 functions/31 invocations
on the same iPhone15 Pro/iOS27.2.1 build24B156 in66.30s, with0 failures/skips
and no recorded runtime/build warnings or build errors. It covers the new player
and accepted reader controls; it does not erase the isolated handoff failure.
The final native C2 log is hash-verified into `Candidate2/Native-Audio.log`.

The first diagnostic build fails before tests because the command omitted its
local signing-team override; it is setup failure, not behavioral evidence. The
corrected single diagnostic passes on the phone, but eight repetitions reproduce
four failures and four passes. Generated-only JSON attachments show one capture
entry/return, the expected ID returned, release within65–118ms, and close within
102–160ms. Failing cases retain raw revision2 with no confirmed-anchor write;
listener open/final writes preserve that nil value. Thus the anchor is rejected
before persistence, rather than an accepted confirmed write being overwritten.
Two failing release snapshots already differ in page geometry; two still match
at that observation. The exact rejection boundary remains under investigation.
No production implementation bytes have changed; test-only instrumentation is
not represented as a fix. Repetition results and all8 JSON attachments are local
under `Phone-Candidate2/Handoff-Diagnostic-Repeated*`.

## Startup-lifecycle correction and owner acceptance

A passive DEBUG-only observer at the existing post-capture validation adds no
DOM query or scheduling wait. Eight phone repetitions reproduce1 failure/7
passes. The failing sample has a current viewport, current save token and an
anchor, but a different actual page within the same resource/layout. Close
returns false at153ms, before any confirmed-anchor write. The7 passing samples
have identical expected/current viewports. The existing stale-page guard is
therefore retained. These results do not identify the original scroll caller.

Pinned Readium source shows that a first locator can exist before its delayed
initial-spread positioning completes: navigator reload marks loaded before
spread loading/settings/initial-location positioning finish. The reflowable
spread waits200ms before applying the pending initial location; default start
scrolls to progression0. Ordinary BookSync invokes `model.restore()` on the
mounted navigator and verifies nine stable50ms geometry samples. This test
instead waited only for an initial locator and omitted that real startup path.
Source pointers: swift-toolkit `EPUBNavigatorViewController.swift:629`,
`EPUBSpreadView.swift:398`, `EPUBReflowableSpreadView.swift:147` and`:227`;
app `IndependentUseView.swift:25` and
`PublicationSession+ReaderControls.swift:193`. The explicit Next uses instant
movement; this is not evidence of a long animated Next or a close timeout.

C3 corrects only that test's startup: await real restoration without an error,
require a usable locator and successful turn, hold the capture gate as before,
and now also require close success. Every original anchor/audio/mode/job check
is retained. Changed-viewport and timeout negatives remain. All temporary probes
are removed;16 of17 implementation/configuration/fixture hashes equal C2, and
the production model is exactly C2 again. No navigation equality, capture
validation, production timing, storage or playback behavior is relaxed. This
does not establish safety of every user tap during initial reader startup.
C3 freeze manifest is
`9ba783b9bfe1018727c7ada5e02d4a2eff9dffe6af0f8e091635171c6880302e`;
test-only correction patch is
`a07ed3c10059ea19568d2e15a3e66e1c6a9d0fd937e438b887690bcd52722374`.

The owner confirms all installed Genefather foreground checks: audible narration,
timeline/±15s,1.5×, chapter navigation if present, compact/full presentation and
paused-time/speed restoration. No preparation is started. The check uses the
otherwise unchanged player with an unused temporary DEBUG capture observer;
C3 removes that observer and restores the reviewed C2 production source. It is
not represented as a new background/remote/headphone or alignment-accuracy check.
Independent C3 follow-up passes specification/quality review. It independently
verifies all17 hashes and the exact test delta, retains changed-viewport/timeout
negatives, and accepts production-equivalent setup without treating unmeasured
early startup taps as proved safe.

## Final device and corrected-test verification

Root retains and directly reads the corrected simulator bundle and both final
phone bundles. All17 C3 hashes remain stable throughout final device checks.

| Check | Result |
| --- | --- |
| C3 simulator IndependentUse |14 functions/20 invocations pass,0 failures/skips/runtime/build warnings/errors;110.586s. Includes required public Alice and both stale-viewport/timeout negatives. |
| C3 iPhone IndependentUse |14 functions/20 invocations pass,0 failures/skips/runtime/build warnings/errors;67.54s. |
| C3 iPhone handoff repetitions |8/8 invocations of the corrected function pass,0 failures/skips/runtime/build warnings/errors;36.95s. |
| Unchanged C2 phone player/reader |24 functions/31 invocations pass with no failures/skips/warnings/errors, as recorded above. |
| Final signed app |Strict deep signature verification passes after the signed C3 test build. |

The two complete physical-suite groups cover38 distinct functions/51 invocations;
the additional8 targeted repetitions are reported separately, not added as new
functions. Phone is iPhone15 Pro/iOS27.2.1 build24B156. C3 changes one test function
and no production source relative to reviewed C2, so unchanged native/player/UI
checks are retained rather than repeated. The failed runner, early-start and
probe runs remain separate evidence; none are relabeled successful.

Final results are under ignored `LocalReports/T10-Player/Candidate3/` and
`Phone-Candidate3/`; earlier accepted player/reader phone results remain under
`Phone-Candidate2/`. Fresh count/folder-ID fingerprint confirms the same3 phone
entries without copying book records. Phone opens normally. Simulator cleanup
verifies hashes for all3 owned generated pairs and4 task inputs before deleting
only those; its library returns3→0 and normal launch succeeds. No source/private
media is removed, no app uninstall or simulator reset occurs. A sandbox-limited
simctl inventory attempt is not treated as a simulator-service failure; the
permitted operation succeeds without service changes.

Reproduce with README's cache/signing setup. Native checks use
`swift test --disable-automatic-resolution --jobs 2 --filter 'AudioPlayerTests|AudioDecoderTests'`.
The C2 simulator hosted run selects AudioDecoderTests, IndependentUseTests,
PlayerControlsTests, PublicationRenderingTests and ReaderControlsTests with
`-parallel-testing-enabled NO`. README provides the three generated-only UI
selectors and exact fixture staging. Final focused phone commands use the same
project/scheme and existing local signing team:

```sh
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination "platform=iOS,id=$BOOKSYNC_XCODE_DEVICE_ID" \
  -derivedDataPath DerivedData/D03-Phone \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO \
  -only-testing:BookSyncTests/IndependentUseTests \
  -resultBundlePath LocalReports/Independent-Final.xcresult \
  DEVELOPMENT_TEAM="$BOOKSYNC_TEAM_ID"

xcodebuild -quiet test-without-building -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination "platform=iOS,id=$BOOKSYNC_XCODE_DEVICE_ID" \
  -derivedDataPath DerivedData/D03-Phone \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO \
  '-only-testing:BookSyncTests/IndependentUseTests/nextDestinationWaitsForPendingReaderCapture()' \
  -test-iterations 8 \
  -resultBundlePath LocalReports/Handoff-Repeated-Final.xcresult
```

Player/reader physical checks select `BookSyncTests/PlayerControlsTests` and
`BookSyncTests/ReaderControlsTests` with the same device/build configuration.
Use fresh result names. Physical automation uses temporary generated/public
repositories; it does not reprocess private media. Actual iOS26 execution,
background/lock/remote/headphone behavior, broad accessibility interaction,
early reader-startup taps and alignment accuracy remain outside this evidence.
A blocked writer can still delay next same-book open behind its retained drain
after bounded close reports incomplete. No storage/schema/dependency change.

Final immutable proposal fingerprints, independent evidence/status review and
subsequent commit/integration result will be archived locally under
`LocalReports/T10-Player/FinalReview/`. The original checkout is fast-forwarded
only after that review and the one detailed T10 commit; no push follows.
