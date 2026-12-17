# BookSync

A personal-use iPhone app for pairing an EPUB with its unabridged English MP3/M4B
audiobook and keeping reading/listening progress synchronized at sentence level.

**Current state:** Native Files import and the durable local library are verified
on the iPhone. Select an EPUB plus MP3/M4B, review metadata, then add the pair as
**Not prepared**. Open Preparation to explicitly start, pause or resume. Short
public-sample transcription, completed-window recovery and map publication pass
on the phone. The DEBUG Alice demo provides actual playback, sentence highlighting
and Read/Listen switching. Full synchronization accuracy/production acceptance remain separate;
see TASKS.md for evidence and known compatibility follow-ups.

**Completed development milestone:** D01–D03 connect Alice's saved transcription,
the EPUB navigator and Swift alignment pipeline to actual playback and progress
switching. The reader/player demonstration is verified in the simulator, and the
owner confirms audible narration with advancing highlighting on the iPhone.
Measured visible latency remains pending. Benchmark/controller work
is parked. This development demo
does not establish the full multi-book accuracy or physical-device acceptance
gate. See the [implementation plan](docs/plans/2026-11-16-one-book-demo.md).

The native long-book check also passes on iPhone15Pro/iOS27.2.1: full source and
matching indexing, exact reading navigation and audio seek/playback. The measured
app/test-host peak is404.20MiB; this is not full-book transcription or alignment
acceptance. Durable library storage is now verified with13 focused/196 full Mac
tests and14 physical iPhone tests. File import additionally passes9 service tests
(11 parameter runs) on simulator and phone, actual iCloud/local Files selection,
duplicate handling and relaunch. Recoverable foreground preparation now passes
short-public-sample device checks; the next task is full library/pair details. See the
[large-book report](docs/reports/d04-large-book-compatibility.md) and
[storage contract](docs/reports/t05-durable-library.md).

T03 verified local English transcription on the phone: MP3/M4B samples, bounded
windows, durable checkpoints, native cancellation, an eight-hour thermal-pause/
resume run, and a fresh Airplane Mode sample. The DEBUG-only benchmark lab is
explicitly selected by launch arguments; the main app UI is still the library.
T04's feasibility experiment completed with a no-go result: three public pairs
have complete phone transcripts,
reopenable maps, and completed independent listening labels. The first frozen
Apple-timestamp candidate and its bounded improvement both fail held-out sentence
coverage. T04A's isolated CTC comparison and typed internal sentence continuity
also fall short; WhisperKit's earlier development comparison was insufficient.
Brief internal pauses can now be represented separately from original word
timing in experimental maps. T04B's acoustic boundary prototype improves Oz to
the coverage target, while Alice and Pride still fall short. Contextual sentence
association and intervals have been investigated; no synchronized product route is
accepted. Full route acceptance remains gated; the owner approved experimental native
import/preparation/library development before that gate. See
[alignment-feasibility.md](docs/reports/alignment-feasibility.md),
[local-timing-alternative.md](docs/decisions/local-timing-alternative.md),
[acoustic-boundaries.md](docs/decisions/acoustic-boundaries.md),
[transcription.md](docs/decisions/transcription.md)
and the [benchmark record](docs/reports/transcription-benchmark.md).

Read [SPEC.md](SPEC.md), [TASKS.md](TASKS.md), and [AGENTS.md](AGENTS.md) before work.
The current setup evidence and remaining blockers are in
[platform.md](docs/decisions/platform.md).

## Project layout

- `BookSync.xcodeproj`: native iPhone app and hosted test target; shared `BookSync`
  scheme; exact Readium 3.11.1 requirement.
- `BookSync/App`: minimal SwiftUI entry screen, with no simulated book behavior.
- `BookSync/Demo`: DEBUG-only prepared Alice loader for D01–D03. It reuses the
  original saved transcription manifest, with a real Readium/AVPlayer demo screen.
- `BookSync/Core`: platform-independent validated original-audio time intervals.
- `BookSync/Audio`: bounded AVFoundation decode/resample to temporary PCM windows.
- `BookSync/Alignment`: pure bounded matching, evidence assembly, validated maps,
  labels and evaluation. The tested Apple-timestamp route falls short of the
  held-out coverage target; no synchronized product route is accepted yet.
- `BookSync/Publication/Index`: source-preserving English sentence/word indexing
  and canonical HTML sanitization, using pinned SwiftSoup 2.14.4.
- `BookSync/Publication`: local Readium publication loading and precise DOM-range
  navigation/highlighting. The prototype is exercised through hosted tests.
- `BookSyncTests/Core`: Swift Testing checks shared by SwiftPM and the Xcode test
  target. They check invalid bounds and preserve long-file source timestamps.
- `BookSyncTests/PublicationIndex`: pure index/sanitization regressions.
- `BookSyncTests/Publication`: real WebKit navigator integration over original
  synthetic EPUB 2/3 fixtures in `BookSyncTests/Fixtures/EPUB`.
- `BookSyncTests/Audio`: decode, timing, and cleanup tests over generated stereo
  tones in `Fixtures`; the decoder can also be tested on Mac through SwiftPM.
- `Package.swift`: local core/publication libraries, independently testable on Mac.
  Readium is iOS-only and belongs to the Xcode project's dependencies instead.
- `Tools/AlignmentLab`: local checkpoint-to-map/evaluation executable; synthetic
  IO tests cover provenance and immutable publication.
- `Tools/TranscriptSequenceLab`: bounded read-only export of complete checkpoint
  text with timed-run identities and opaque untimed context. It verifies captured
  hashes and expected native token bindings, publishes immutable local JSON and
  performs no decoding, transcription, model inference or source qualification.
- `Scripts/alignment-annotations`: ASR-independent public listening workspace.

## Requirements and initial setup

Use full Xcode with the iOS SDK, simulator runtime, and device support compatible
with the testing phone. This checkout currently targets iOS 26.0 and later, iPhone
only, with Swift 6 language mode. Xcode 27.2 / iOS SDK 27.2 was discovered during
setup. Installation and the empty-state launch on the owner's phone succeeded.

1. Finish Xcode's first-launch setup and any Apple license review in Xcode. Install
   an iOS simulator runtime if one is not present.
2. Open `BookSync.xcodeproj`. Allow package resolution. Readium's direct dependency
   is pinned to exactly 3.11.1. The checked-in
   `BookSync.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`
   locks transitive revisions. Preserve it unless deliberately updating dependencies.
3. For physical-device testing, connect/unlock the phone, trust the Mac, enable
   Developer Mode if requested, and select your own signing team for the app and
   test targets. Keep personal settings in ignored `Config/Signing.xcconfig.local`:

   ```xcconfig
   DEVELOPMENT_TEAM = YOUR_TEAM_ID
   ```

   The tracked `Config/Signing.xcconfig` optionally includes this local file for
   both targets. Set an available bundle identifier if `local.booksync.BookSync`
   conflicts. No team IDs, accounts, or signing credentials are checked in.
4. Select the shared `BookSync` scheme and your simulator or phone, then run.

Do not use `sudo xcode-select` incidentally. If needed, set a shell-local developer
directory before the following commands:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild -version
xcodebuild -showsdks
```

## Add a book pair (T06 development build)

The import/library UI is verified on the phone. Choose
**Add Book**, select the EPUB, then an MP3 or M4B through Files. **Continue** copies
and checks the files; review the title/author, filenames, duration and format,
then choose **Add to library**. Imported books appear as **Not prepared**.
Identical files offer opening the existing entry. Cancel/Close discards an
uncommitted copy; the selected originals remain unchanged.

Import does not start transcription automatically. Preparation is a separate
explicit action; the complete reader/player/library flow remains subsequent work. Actual local/provider Files
checks pass for iCloud Drive and On My iPhone, including forced relaunch and
Open Existing; see the [T06 report](docs/reports/t06-file-import.md).

The Genefather compatibility assessment found that the current EPUB opens
natively and its M4B uses a generic MPEG-4 container. The importer accepts that
container with the same M4B filename, protection and decoding checks. Generated
and actual-current-pair simulator import checks pass. The owner also confirms
phone Files import; both stored fingerprints match the supplied Mac originals. See [T06A](docs/reports/t06a-genefather-compatibility.md).

## Foreground preparation (T07)

An imported pair's details connect to explicit
Start/Resume/Pause/Cancel controls, original-audio progress, and durable completed
windows. Leaving the foreground pauses safely; keep-awake is opt-in. Model assets
are checked before work and downloaded only through an explicit action. Results
remain labelled Experimental alignment. Code/fix review and automated integration
checks pass. Actual phone short-sample speech, forced-termination recovery and
foreground pausing pass. The owner confirms normal-route live progress, fresh
elapsed reset and the final Completed label. Full long-book preparation and
alignment accuracy acceptance remain separate.
See the [preparation report](docs/reports/t07-preparation-recovery.md).

## Use the Debug Alice demo

Build the Debug app and choose **Open Alice demo**. It requires the existing
cached Alice EPUB, MP3 and complete saved transcription; these are development
inputs, not bundled media. Opening the demo assembles a fresh map without
transcription and does not autoplay.

Choose **First mapped passage**, then **Play / Listen**. **Read** pauses at the
corresponding sentence; listening again without reading movement retains the
exact paused time. **Previous**/**Next** select a settled reading page, and
**Choose sentence** explicitly adopts a visible sentence. Browsing during playback
suspends following; **Return to narration** restores it. Unmapped positions show
unavailable synchronization instead of seeking across a gap.

The optional simulator launch entry is:

```sh
xcrun simctl launch --terminate-running-process "$BOOKSYNC_SIMULATOR_ID" \
  local.booksync.BookSync --book-demo
```

For an installed signed Debug app on the phone, the equivalent entry is:

```sh
xcrun devicectl device process launch --device "$BOOKSYNC_COREDEVICE_ID" \
  --terminate-existing local.booksync.BookSync -- --book-demo
```

The demo is labelled **Experimental alignment**. Compatibility and functional
switching are tested separately from correspondence accuracy; the full feasibility
targets remain unmet. The owner confirmed basic phone playback, advancing
highlighting and both reading/listening switches. Measured visible latency and
gesture/route checks are tracked in the [D03 report](docs/reports/d03-one-book-demo.md).

## Native large-book compatibility check

The next development check opens/indexes a supplied long EPUB, builds its full
native matching index, navigates exact source ranges, and plays/seeks the local
audiobook. It performs no transcription or alignment. Private inputs are never
bundled or committed; ordinary generated-fixture coverage runs without them.

The explicit phone opt-in is at `Documents/LargeBookCheckPlan.json`:

```json
{"schemaVersion":1,"runPrivateLargeBook":true,"removePlanAfterRun":true}
```

Stage the chosen pair in app-owned
`Library/Application Support/LargeBookCheck/Book.epub` and `Audio.mp3`, preserving
any existing check files/plan. `removePlanAfterRun` consumes this one-shot opt-in;
omit it when an existing plan must be preserved. The private check emits only
numeric results in `Documents/LargeBookCheckReport.json` and does not export book
text, audio or screenshots. Restore any prior plan after the run.

```sh
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination "platform=iOS,id=$BOOKSYNC_XCODE_DEVICE_ID" \
  -derivedDataPath DerivedData/D03-Phone \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -parallel-testing-enabled NO \
  -only-testing:BookSyncTests/LargeBookCompatibilityTests \
  -resultBundlePath LocalReports/LargeBookCheck/Phone-1.xcresult
```

Use a fresh result-bundle path for a later run. With no opt-in, the private case
is skipped; simulator/generated results do not establish physical large-book
capacity. See the [D04 report](docs/reports/d04-large-book-compatibility.md) for
actual status and measurement limits.

## Prepare the experimental Alice pair

For the one-book development demo, the existing public Alice inputs are kept in
ignored `LocalReports/T04-PublicSamples/`. A fresh alignment can be assembled
without speech/model work using the job in ignored `LocalReports/AliceDemo/`:

```sh
env CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache" \
  SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/swift-cache" \
  swift run --jobs 2 --cache-path .build/cache --config-path .build/config \
  --security-path .build/security --manifest-cache local \
  BookSyncAlignmentLab LocalReports/AliceDemo/job.json
```

The job uses the complete saved checkpoints and current source-v2 index; omit
labels to prepare without evaluation. Its output directory must not exist.
Generated maps and source media stay outside Git. On iOS the demo prepares from
the cached `AlignmentAlice.epub`/`.mp3` and the original saved checkpoint root,
then reopens the map against the actual current-platform publication index.
This establishes compatibility, not accuracy. See the
[D01 verification record](docs/reports/d01-demo-pair.md).

## Pure tests on Mac

This command resolves SwiftSoup; it does not resolve Readium or test WebKit.
Cache paths stay inside the checkout. It must run in a session that permits
SwiftPM's build processes. Preserve the root `Package.resolved` too.

```sh
env CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache" \
  SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/swift-cache" \
  swift test --cache-path .build/cache --config-path .build/config \
  --security-path .build/security --manifest-cache local --disable-xctest
```

Expected: core intervals/windows, audio decoding, source indexing, canonical
HTML, alignment/evaluation and CLI artifact suites pass.
A manifest/sandbox error means no assertions ran; request the required execution
access before retrying. The hosted simulator/device tests additionally exercise
the actual EPUB navigator; pure test success does not establish rendering.

## Compile app and hosted tests without signing

These commands compile the Release iPhone app and Debug simulator test bundle.
They do not install or run either build on a device or simulator.

```sh
xcodebuild -quiet -jobs 2 build -configuration Release \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination 'generic/platform=iOS' \
  -derivedDataPath DerivedData/T04A-Release \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  CODE_SIGNING_ALLOWED=NO

xcodebuild -quiet -jobs 2 build-for-testing \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath DerivedData/T04A-Simulator \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  CODE_SIGNING_ALLOWED=NO
```

## Resolve, build, and test on a simulator

```sh
xcodebuild -resolvePackageDependencies \
  -project BookSync.xcodeproj -scheme BookSync \
  -clonedSourcePackagesDirPath .build/SourcePackages

xcrun simctl list devices available
```

Set `BOOKSYNC_SIMULATOR_ID` to an available simulator UUID from the command above.
Then run:

```sh
xcodebuild -quiet -jobs 2 build \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination "platform=iOS Simulator,id=$BOOKSYNC_SIMULATOR_ID" \
  -derivedDataPath DerivedData \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  CODE_SIGNING_ALLOWED=NO

xcodebuild -quiet -jobs 2 test \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination "platform=iOS Simulator,id=$BOOKSYNC_SIMULATOR_ID" \
  -derivedDataPath DerivedData \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -resultBundlePath LocalReports/SimulatorTests.xcresult \
  CODE_SIGNING_ALLOWED=NO
```

Create `LocalReports/` first and use a new result-bundle filename for repeated runs.
Expected: build/test success and the shared core suite passes on iOS. A simulator
pass does not establish transcription or background behavior on a real phone.

## Generated-media reader swipe regression

`BookSyncSwipeTests` is a separate, opt-in simulator UI-test scheme. It drives an
actual forward and backward swipe, returns to Book Details and opens Read again
after each, then compares stable, nonblank rendered passages. It rewinds the
generated pair to a verified opening before every run. The ordinary `BookSync`
hosted-test scheme is unchanged.
Use a test simulator with no personal media and the generated SourceMapping3 EPUB
and AudioPulses MP3. This check does not run preparation or evaluate alignment.

First build and install the Debug app on `BOOKSYNC_SIMULATOR_ID` using the commands
above, then seed the existing DEBUG import route:

```sh
xcrun simctl install "$BOOKSYNC_SIMULATOR_ID" \
  DerivedData/Build/Products/Debug-iphonesimulator/BookSync.app
BOOKSYNC_TEST_CONTAINER=$(xcrun simctl get_app_container \
  "$BOOKSYNC_SIMULATOR_ID" local.booksync.BookSync data)
cp BookSyncTests/Fixtures/EPUB/SourceMapping3.epub \
  "$BOOKSYNC_TEST_CONTAINER/Documents/booksync-ui-fixture.epub"
cp BookSyncTests/Audio/Fixtures/AudioPulses.mp3 \
  "$BOOKSYNC_TEST_CONTAINER/Documents/booksync-ui-fixture.mp3"
xcrun simctl launch --terminate-running-process "$BOOKSYNC_SIMULATOR_ID" \
  local.booksync.BookSync --preparation-review-fixture
```

Once the generated import opens Preparation, leave preparation stopped and run:

```sh
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSyncSwipeTests \
  -destination "platform=iOS Simulator,id=$BOOKSYNC_SIMULATOR_ID" \
  -derivedDataPath DerivedData \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -parallel-testing-enabled NO \
  -resultBundlePath LocalReports/ReaderSwipeTests.xcresult \
  -only-testing:BookSyncUITests/IndependentReaderSwipeTests \
  CODE_SIGNING_ALLOWED=NO
```

The fixture remains available for another run. Delete its generated library entry
through Book Details when finished; its originals are the two explicit fixture
copies above. Do not use a private publication for screenshot-based UI tests.

## Generated-media reader controls regression

After the SourceMapping3 import above finishes, keep that library entry for the
swipe case. Seed the additional generated ReaderControls EPUB with the same
AudioPulses input. Wait for each import to finish before replacing its input:

```sh
cp BookSyncTests/Fixtures/EPUB/ReaderControls.epub \
  "$BOOKSYNC_TEST_CONTAINER/Documents/booksync-ui-fixture.epub"
xcrun simctl launch --terminate-running-process "$BOOKSYNC_SIMULATOR_ID" \
  local.booksync.BookSync --preparation-review-fixture
```

Leave preparation stopped. The test simulator now has the two generated pairs.
Run the controls flow alone, or select both classes for the combined regression:

```sh
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSyncSwipeTests \
  -destination "platform=iOS Simulator,id=$BOOKSYNC_SIMULATOR_ID" \
  -derivedDataPath DerivedData \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -parallel-testing-enabled NO \
  -resultBundlePath LocalReports/ReaderControlsTests.xcresult \
  -only-testing:BookSyncUITests/ReaderControlsUITests \
  -only-testing:BookSyncUITests/IndependentReaderSwipeTests \
  CODE_SIGNING_ALLOWED=NO
```

The controls case uses native Contents/Appearance, a long-press sentence action,
actual device rotation, rendering and reopen. It returns the owned test settings
to System/100% and portrait after checking persistence. Both UI classes are
simulator-only and require generated media. Use a new result-bundle name for each
run. Delete only the generated library entries and explicit input copies when
finished. The fixture generator is `Scripts/generate_reader_controls_fixture.py`;
run it only when deliberately updating that reviewed fixture.

## Generated-media player regression

The player uses generated60-second `PlayerTimeline.mp3` and chaptered
`PlayerChapters.m4b` fixtures. Native AVPlayer/decoder checks run with:

```sh
swift test --disable-automatic-resolution --jobs 2 \
  --filter 'AudioPlayerTests|AudioDecoderTests'
```

Keep the two generated reader entries from the preceding instructions. To add
the player M4B entry, wait for the prior import to finish before replacing only
the task-owned input copies:

```sh
cp BookSyncTests/Fixtures/EPUB/SourceMapping2.epub \
  "$BOOKSYNC_TEST_CONTAINER/Documents/booksync-ui-fixture.epub"
cp BookSyncTests/Audio/Fixtures/PlayerChapters.m4b \
  "$BOOKSYNC_TEST_CONTAINER/Documents/booksync-ui-fixture.m4b"
xcrun simctl launch --terminate-running-process "$BOOKSYNC_SIMULATOR_ID" \
  local.booksync.BookSync --preparation-review-fixture --player-review-m4b
```

Leave preparation stopped. Run the player flow alone or all three generated-only
UI cases using a new result path:

```sh
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSyncSwipeTests \
  -destination "platform=iOS Simulator,id=$BOOKSYNC_SIMULATOR_ID" \
  -derivedDataPath DerivedData \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO \
  -resultBundlePath LocalReports/PlayerControlsTests.xcresult \
  -only-testing:BookSyncUITests/PlayerControlsUITests \
  -only-testing:BookSyncUITests/ReaderControlsUITests \
  -only-testing:BookSyncUITests/IndependentReaderSwipeTests \
  CODE_SIGNING_ALLOWED=NO
```

The player flow checks native MP3/M4B transport, actual timeline drag,±15-second
skips, rate/reopen retention, metadata chapters and full/compact presentation.
It exports generated screenshots, including large text and an explicit DEBUG
Listen-only dark override; it changes no device-wide appearance settings. Use
only these generated entries for screenshot automation. Record their IDs/hashes
and remove only owned entries/input copies when finished. The generator is
`Scripts/generate_player_fixtures.py`; the fixture README records provenance.

## Shared progress and storage regression

Run the platform-independent synchronization state and local-storage cases with:

```sh
swift test --disable-automatic-resolution --jobs 2 \
  --filter 'SyncProgress|LibraryRepository'
```

These cover exact paused-time restoration, pending-seek recovery, explicit
position adoption, gaps, revision ordering and current-map session writes.
They are Mac checks; native reader/player switches and iOS file protection need
separate simulator/device verification. T11 integration evidence is tracked in
[the progress report](docs/reports/t11-progress-coordinator.md).

## Generated shared-session regression

Keep the three independent generated entries staged above. Add the distinct
prepared switching fixture through the explicit DEBUG route:

```sh
cp BookSyncTests/Fixtures/EPUB/ReaderControls.epub \
  "$BOOKSYNC_TEST_CONTAINER/Documents/booksync-switch.epub"
cp BookSyncTests/Audio/Fixtures/PlayerTimeline.mp3 \
  "$BOOKSYNC_TEST_CONTAINER/Documents/booksync-switch.mp3"
xcrun simctl launch --terminate-running-process "$BOOKSYNC_SIMULATOR_ID" \
  local.booksync.BookSync --progress-review-fixture
```

This route accepts the known generated file lengths/SHA-256 values and creates
**BookSync Switch Test** with synthetic River Walk8–26s and Homecoming32–53s
spans. It does not transcribe. The tones and artificial map test controller
behavior; they are not alignment-accuracy evidence. Other three entries remain
Not prepared. Record all generated IDs/source hashes before testing.

The real public-Alice reader regression additionally uses the189249-byte EPUB
from the existing public-sample verification. Its SHA-256 is
`4f81245d31380ac1d6eafb9a321e3691369bc70985736ae4bccf849a4f784036`.
With `BOOKSYNC_PUBLIC_ALICE_EPUB` pointing to that verified local fixture:

```sh
shasum -a 256 "$BOOKSYNC_PUBLIC_ALICE_EPUB"
cp "$BOOKSYNC_PUBLIC_ALICE_EPUB" \
  "$BOOKSYNC_TEST_CONTAINER/Documents/BookSync-public-alice-diagnostic.epub"
```

The older mapped-public benchmark is a separate opt-in. Missing sample input
must be recorded as a skip, not a passed real-publication check. Run the hosted
shared session and affected reader/player cases with a fresh result path:

```sh
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination "platform=iOS Simulator,id=$BOOKSYNC_SIMULATOR_ID" \
  -derivedDataPath DerivedData \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO \
  -only-testing:BookSyncTests/ProgressCoordinatorTests \
  -only-testing:BookSyncTests/IndependentUseTests \
  -only-testing:BookSyncTests/PlayerControlsTests \
  -only-testing:BookSyncTests/ReaderControlsTests \
  -only-testing:BookSyncTests/PublicationRenderingTests \
  -resultBundlePath LocalReports/SharedSessionHosted.xcresult \
  CODE_SIGNING_ALLOWED=NO
```

Use the same generated library for the four actual UI flows:

```sh
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSyncSwipeTests \
  -destination "platform=iOS Simulator,id=$BOOKSYNC_SIMULATOR_ID" \
  -derivedDataPath DerivedData \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO \
  -only-testing:BookSyncUITests/ProgressSwitchingUITests \
  -only-testing:BookSyncUITests/PlayerControlsUITests \
  -only-testing:BookSyncUITests/ReaderControlsUITests \
  -only-testing:BookSyncUITests/IndependentReaderSwipeTests \
  -resultBundlePath LocalReports/SharedSessionUI.xcresult \
  CODE_SIGNING_ALLOWED=NO
```

This screenshot flow is simulator-only with generated media. Physical checks use
temporary generated/public hosted repositories and manual prepared-book switches.
Use a new result filename each run. Remove only the recorded generated entries
and exact task-owned Documents copies when finished; preserve other library data.

## Live narration regression

The `ProgressCoordinatorTests` selector above also runs the generated native
narration cases. They use actual AVPlayer time and check the exact visible
source range in WebKit. The cases cover gaps, speed, page and chapter movement,
manual browsing, Return to narration, and selection while a reader action is
pending. Use the same selector against a signed device build for the focused
physical check.

Run `ProgressSwitchingUITests` by itself to exercise Return to narration through
the real controls. Start with a fresh generated **BookSync Switch Test** entry.
If repeating from earlier generated state, remove only that known disposable
simulator pair and keep the two checksum-verified seed inputs above. Use a new
result bundle path. The UI test captures only generated passages.

The artificial map separates renderer and playback behavior from alignment
accuracy. For personal acceptance on the phone, use the existing prepared Alice
sample. Start listening at a matched passage and collapse full Player to see the
reader and compact controls. Turn a page to suspend following, then tap Return
to narration to catch up at the current time.

## Personal iPhone use

Install the normal BookSync scheme on your connected iPhone with your own
Xcode signing team. The commands below give the same build and install flow.

1. Tap **Add Book**, choose a DRM-free reflowable EPUB and its matching English
   unabridged MP3 or M4B from Files, then tap **Continue**. Review the title and
   both files and tap **Add to library**. BookSync uses its own copies.
2. Open the book and choose **Preparation and retry**, then **Start preparation**.
   When prompted, use **Download English speech assets** while online. Keep
   BookSync open during preparation. **Keep screen awake during preparation**
   can help during longer runs. After a lock, interruption, or deliberate pause,
   reopen the book and tap **Resume preparation** to reuse completed windows.
3. You can open **Read** or **Listen** independently before preparation finishes.
   After preparation, the app switches at verified sentences and highlights
   narration in the reader. In an unmapped passage, the app offers the saved
   position in the other format and can offer a nearby verified passage.
4. **Delete Book** in Book Details removes the app's copies and preparation data.
   Your Files originals stay in place. iOS may include app-owned media and
   progress in a device backup. Regenerable preparation scratch data is excluded.

Current checks, preparation costs, and remaining limitations are tracked in
the [personal-use acceptance report](docs/reports/personal-use-acceptance.md).

## Physical-device check

The simplest route is Xcode Run on the connected phone using your signing team.
Verify the BookSync title and empty-state screen render, then run Product > Test.
Record actual device/OS and the outcome in `docs/decisions/platform.md`.

For command-line use, first discover a connected device:

```sh
xcrun devicectl list devices
```

Use Xcode’s Devices and Simulators window for the Xcode destination identifier,
and `devicectl` for its CoreDevice identifier; these identifiers may differ. With
`BOOKSYNC_XCODE_DEVICE_ID`, `BOOKSYNC_COREDEVICE_ID`, and `BOOKSYNC_TEAM_ID` set
locally, build a signed app:

```sh
xcodebuild -quiet -jobs 2 build \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination "platform=iOS,id=$BOOKSYNC_XCODE_DEVICE_ID" \
  -derivedDataPath DerivedData \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  DEVELOPMENT_TEAM="$BOOKSYNC_TEAM_ID"

xcrun devicectl device install app --device "$BOOKSYNC_COREDEVICE_ID" \
  DerivedData/Build/Products/Debug-iphoneos/BookSync.app

xcrun devicectl device process launch --device "$BOOKSYNC_COREDEVICE_ID" \
  local.booksync.BookSync
```

If a different bundle identifier is configured, use it for the launch command.
Provisioning must already be available; resolve account/signing prompts in Xcode.

## Alignment feasibility tools

The [listening guide](docs/reports/alignment-annotation-guide.md) documents the
local public-sample page, fixed-target protocol and draft migration. Complete
development samples before held-out evaluation. Source references are in
[SOURCES.md](BookSyncTests/Fixtures/Alignment/SOURCES.md); large media, transcripts,
owner label exports and generated artifacts stay ignored.

The Mac executable accepts one local JSON job. Paths resolve relative to that
file. For example, inside the retained public-sample directory:

```json
{
  "epub": "alice.epub",
  "audio": "alice.mp3",
  "sourceIndex": "alice.index-v2.json",
  "checkpoints": "alice.transcript",
  "output": "alice-evaluation-new",
  "labels": "alice-development-v2-labels.json"
}
```

`sourceIndex` is the current schema2/sourceIndexVersion2 native export;
source-v1 jobs are rejected. Stable sentence IDs do not permit reusing an old map.
Original source-v1 labels need an explicitly proven source-v2 view, with the same
source signature as the index. Historical reports should use their retained
frozen executable, source index and original labels together.
`checkpoints` contains the manifest and
checksummed complete raw windows. The tool verifies actual source fingerprints,
duration and versions, refuses an existing output directory, reopens the map,
and stages map/report/exact label snapshots together. Omit `labels` for an
exploratory map without an accuracy score. A held-out job also requires
`developmentLabels`, and overlapping source sentences/timestamps are rejected.
For the frozen first candidate, use the historical-union exclusion files retained
in `LocalReports/T04-HeldOutCandidate1/` for that field. They retain every exposed
development sentence/time, including corrected and silence-classified entries;
they are exclusion inputs, not accuracy ground truth. Evaluate with the frozen
executable and verify its manifest/input hashes before consuming held-out scores.

```sh
swift run --jobs 2 BookSyncAlignmentLab LocalReports/T04-PublicSamples/job.json
python3 -m unittest discover -s Scripts -p 'test_*annotations.py'
python3 -m unittest discover -s Scripts -p test_annotation_server.py
python3 -m unittest discover -s Scripts -p test_target_previews.py
node --test Scripts/test_annotation_model.mjs Scripts/test_annotation_app.mjs
python3 Scripts/check_project.py
```

Physical experiment tests require an app-owned
`Documents/TranscriptionExperimentPlan.json` with `schemaVersion: 1` and explicit
`runPublicSamples: true`; private samples and model installation use separate
flags. Leave all flags false for normal regression tests. The DEBUG launch
arguments `--transcription-lab --transcription-mode=public-all` explicitly select
the public preparation experiment; normal launch remains the library.

## Git and task commits

The owner requires one detailed commit for each completed task. Before committing,
obtain independent subagent review, fix material findings, rerun affected checks,
and have the reviewer verify fixes. Include the task ID, delivered behavior,
verification, review outcome, and limitations in the commit message.

The planning baseline is commit `c523d64`. Work continues on
`codex/implementation`. Update `TASKS.md` in each task commit; leave incomplete
tasks unchecked. Build/test tools and Git staging may require an approved command
outside the workspace sandbox. Obtain that access through the normal approval
flow; do not change file ownership or bypass an execution policy denial.

`ThirdPartyNotices.md` retains upstream dependency licenses and is bundled in the
app. Preserve notices and review them when updating resolved dependencies.

Keep private books under the ignored `PrivateMedia/` directory or outside this
checkout. Build outputs, local reports, signing files, and user-specific Xcode
state are ignored. Add redistributable fixtures deliberately and record provenance.

### Source index compatibility tooling

The offline source tool uses the app's canonical HTML policy and exact native
identity recipe. It exports actual image/text ranges, original identity anchors
and word sources. The Python wrapper reads bounded original EPUB ZIP entries,
requires a complete ordered v1/v2 bijection and writes separate label/history
views changing only source-version/signature headers. Original files stay intact.
Pride fails this strict bijection because seven restored MR. abbreviations merge
old entries. The separate explicit T02B lineage workflow accounts for every
original/current partition, rejects any merge referenced by labels/history,
and records one literal apostrophe word-subdivision witness. Its nine proven
views preserve all original annotation fields except the two source headers.
See [T02A](docs/decisions/drop-cap-indexing.md) and
[T02B](docs/decisions/source-lineage.md) for evidence and limitations.

```sh
swift build --jobs 2 --product BookSyncSourceIndexLab
python3 Scripts/prepare_source_index_views.py --help
python3 -m unittest discover -s Scripts/tests -p test_source_index_views.py
```

For matching-only input, export the separate compact format from the same
ordered resource job. This preserves exact sentence IDs, hrefs and original
words with book/source-index provenance, while leaving full rendering/source
snapshots unchanged:

```sh
.build/debug/BookSyncSourceIndexLab matching LocalReports/resource-job.json \
  LocalReports/matching-source-v1.json
```

The output path must be new. This mode exports no rendering-range proof; use the
existing `index`/`verify` modes for the complete source snapshot and verification.
`BookSyncAlignmentLab` and the app alignment benchmark accept this explicit
format or a supported current legacy full snapshot within the unchanged 64 MiB
source limit. Other readers that require full source ranges still need the full
snapshot. See the [native preparation assessment](docs/reports/d05-native-preparation-capacity.md)
for the measured long-book blocker/fix and the remaining preparation checks.

Use the same workspace cache flags shown above if SwiftPM cannot access its
default caches. Pass a new `--output` directory, the original `--epub` and
`--old-index`, the built `--native-tool`, and repeated `--labels` inputs. Keep
all media, resource jobs, indexes and derived views in ignored local storage.
The manifest binds original inputs, new index, native proof, executable and
wrapper hashes. This is source compatibility evidence, not alignment accuracy.

For the explicit lineage workflow, use a frozen input plan containing all three
roles (`development`, `heldOut`, `historicalDevelopmentExclusions`) and the prior
evaluation manifest/hash. Each declared original is checked against that prior
freeze, including expected anchor/main/distinct-main counts.

```sh
python3 Scripts/prepare_source_lineage_views.py --help
python3 -m unittest discover -s Scripts/tests -p 'test_source*views.py'
```

Pass `--epub`, `--original-index`, `--current-index`, `--native-tool`, `--input-plan`
and a new `--output` directory. It preserves current index bytes and retains the
native verifier. Successful views and their manifest publish together under
`views/`; failed attempts have no published view set. Artifacts are processor/
source-signature specific. Do not substitute Mac compatibility for device-source
or accuracy proof, or mix source-v1/v2 maps and labels.
