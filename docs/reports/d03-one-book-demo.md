# D03 one-book demonstration

The DEBUG Alice entry connects the existing validated loader and alignment map to
an actual Readium navigator, `SyncProgress`, and a local AVPlayer. It shows
**Experimental alignment**. The map is not a measured accuracy result; known
alignment feasibility failures and the full product acceptance criteria remain.
The app does not autoplay on opening, start transcription, or upload content.
The first mapped passage is an explicit user action.

The installed iOS 27.2 SDK `AVPlayer.h` and `AVPlayerItem.h` document the
periodic-observer cleanup, zero-tolerance seek and item completion APIs used
here. Readium 3.11.1's installed `DragPointerObserver`, `InputObservable`,
`VisualNavigator` and `EPUBNavigatorViewController` sources document the input
observer, removal token and internal-link delegate. The app does not enable
Readium logging, whose JavaScript trace can contain publication text.

## Verification

- The frozen opt-in Alice and targeted WebKit run on iPhone 18 Pro simulator,
  iOS 27.2 (24B8117), used this command with the public Alice
  plan enabled: [result bundle](../../LocalReports/AliceDemo/D03-Frozen-1.xcresult).
  `xcresulttool get test-results summary` reports 8 passed, 0 failed, 0 skipped.
  The hosted Alice test drives the same model operations as the controls, plays
  the actual cached MP3, checks a same-run-loop Listen/Read seek cancellation,
  checks exact paused-time resume and a later explicit page anchor, and seeks
  before a later mapped boundary. As audio advances across that boundary it
  compares the highlighted DOM range's actual start/end nodes and offsets with
  the independently resolved expected source sentence. It also records a
  screenshot; an earlier equivalent run's exported screenshot is
  [here](../../LocalReports/AliceDemo/D03-Alice-1-Attachments/E515BA91-0406-4F70-962F-F515399978EC.png).
- Exact command for that run:

  ```sh
  xcodebuild -quiet -jobs 2 test -project BookSync.xcodeproj -scheme BookSync \
    -destination 'platform=iOS Simulator,id=4218EBC6-856E-448B-865D-58BC8EA81360' \
    -derivedDataPath DerivedData/D01-Loader \
    -clonedSourcePackagesDirPath .build/SourcePackages \
    -parallel-testing-enabled NO \
    -only-testing:BookSyncTests/DemoBookLoaderTests \
    '-only-testing:BookSyncTests/PublicationRenderingTests/highlightWithoutFollowing()' \
    -resultBundlePath LocalReports/AliceDemo/D03-Frozen-1.xcresult \
    CODE_SIGNING_ALLOWED=NO
  ```

- The full `PublicationRenderingTests` suite on the frozen source, with the
  public flag restored, reported 3 passed test cases, 1 opt-in case skipped and
  0 failed; the device section records 5 passing parameter runs. See
  [D03-Reader-Frozen.xcresult](../../LocalReports/AliceDemo/D03-Reader-Frozen.xcresult).
  This covers the existing source/image, reflow and user-versus-programmatic
  navigator fixtures. Two earlier method-filtered commands selected zero tests
  despite exit zero; they are not counted as passes. The initial test-first build
  failed on missing methods, a compile failure rather than an observed behavioral red.
- Exact command for the full reader suite:

  ```sh
  xcodebuild -quiet -jobs 2 test -project BookSync.xcodeproj -scheme BookSync \
    -destination 'platform=iOS Simulator,id=4218EBC6-856E-448B-865D-58BC8EA81360' \
    -derivedDataPath DerivedData/D01-Loader \
    -clonedSourcePackagesDirPath .build/SourcePackages \
    -parallel-testing-enabled NO \
    -only-testing:BookSyncTests/PublicationRenderingTests \
    -resultBundlePath LocalReports/AliceDemo/D03-Reader-Frozen.xcresult \
    CODE_SIGNING_ALLOWED=NO
  ```

- `swift test` with the README cache arguments passed all 183 pure tests across
  seven executables, recorded in `LocalReports/AliceDemo/D03-Pure.log`.
  The first sandboxed attempt failed before assertions because the nested
  SwiftPM sandbox could not start; the successful run used outer execution
  access. `git diff --check` and project `plutil -lint` passed.
- An exploratory simulator launch opened the real Alice cover without autoplay.
  The prose screenshot shows a visible highlighted source sentence. This is not
  a physical listening, correspondence-accuracy, or display-latency measurement.

The later phone playback spot check is recorded below. Measured visible latency,
gestures, internal links, route changes and actual interruption behavior still
need hands-on device verification. The independent exact-change review and its disposition are
recorded below; simulator acceptance does not substitute for these device checks.

## Independent-review corrections

The review found three issues: an unfinished sentence choice could override a
later seek or Return, a superseded reader task could clear a newer highlight,
and playback had no configured or activated audio session. The adapter now
supersedes an earlier choice for a valid later audio action, checks the current
operation before and after each awaited cached-view clear and reader navigation,
and activates a playback session on an explicit playback request. Activation
failure leaves the player paused and reports an error; cleanup releases a
session successfully activated by the demo.

Before those fixes, real Alice tests reproduced both Choose → seek and Choose →
Return failures (`D03-Review-Red-Order.xcresult`), a real navigator test showed a
cancelled task clearing an existing highlight (`D03-Review-Red-Cancel.xcresult`),
and a two-WebKit-view interleaving showed an old clear erasing a newer highlight
(`D03-Review-Red-Cached.xcresult`). Two attempted audio-category red runs stalled
before a usable result and were interrupted; neither is a behavioral result.

The following opt-in simulator run on the fixed source reported 11 passed,
0 failed and 0 skipped in
[D03-Review-Fix-1.xcresult](../../LocalReports/AliceDemo/D03-Review-Fix-1.xcresult).
It covers the real Alice action ordering, generated-audio playback category and
activation failure/lifecycle, and the two WebKit supersession tests:

```sh
xcodebuild -quiet -jobs 2 test -project BookSync.xcodeproj -scheme BookSync \
  -destination 'platform=iOS Simulator,id=4218EBC6-856E-448B-865D-58BC8EA81360' \
  -derivedDataPath DerivedData/D01-Loader \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -parallel-testing-enabled NO \
  -only-testing:BookSyncTests/DemoBookLoaderTests \
  '-only-testing:BookSyncTests/PublicationRenderingTests/cancelledHighlight()' \
  '-only-testing:BookSyncTests/PublicationRenderingTests/supersededCachedClear()' \
  -resultBundlePath LocalReports/AliceDemo/D03-Review-Fix-1.xcresult \
  CODE_SIGNING_ALLOWED=NO
```

The result contains 14 runtime warnings that synchronous audio-session operations
on the main thread may make the UI unresponsive, including calls while the audio
session is active. The installed SDK's asynchronous activation and deactivation
APIs are available on iOS 27 and later; this demo still targets iOS 26 and uses
the synchronous APIs. These warnings are not suppressed. Physical playback
responsiveness and visible latency remain unverified. The independent reviewer
accepted the disclosed tradeoff for this narrow experimental demo, without
accepting production suitability or measured latency. The full synthetic reader
suite on the corrected reader source reported 5 passing test cases, 1 public
case skipped and 0 failures; the
device section reports 7 passing parameter runs and no runtime warnings in
[D03-Review-Reader-Fix.xcresult](../../LocalReports/AliceDemo/D03-Review-Reader-Fix.xcresult).

```sh
xcodebuild -quiet -jobs 2 test -project BookSync.xcodeproj -scheme BookSync \
  -destination 'platform=iOS Simulator,id=4218EBC6-856E-448B-865D-58BC8EA81360' \
  -derivedDataPath DerivedData/D01-Loader \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -parallel-testing-enabled NO \
  -only-testing:BookSyncTests/PublicationRenderingTests \
  -resultBundlePath LocalReports/AliceDemo/D03-Review-Reader-Fix.xcresult \
  CODE_SIGNING_ALLOWED=NO
```

A further focused check found that a pending Choose could also override a later
Pause or the interruption pause path. Before the model-only fix,
`D03-Review-Red-Pause.xcresult` recorded both authority assertions failing.
The Alice integration exercises the interruption's pause method directly; it
does not simulate a physical audio interruption. Listening-mode Pause now
cancels the earlier pending choice. The final affected suite on this frozen model
reported 9 passed, 0 failed and 0 skipped in
[D03-Review-Pause-Fix.xcresult](../../LocalReports/AliceDemo/D03-Review-Pause-Fix.xcresult):

```sh
xcodebuild -quiet -jobs 2 test -project BookSync.xcodeproj -scheme BookSync \
  -destination 'platform=iOS Simulator,id=4218EBC6-856E-448B-865D-58BC8EA81360' \
  -derivedDataPath DerivedData/D01-Loader \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -parallel-testing-enabled NO \
  -only-testing:BookSyncTests/DemoBookLoaderTests \
  -resultBundlePath LocalReports/AliceDemo/D03-Review-Pause-Fix.xcresult \
  CODE_SIGNING_ALLOWED=NO
```

That final result contains 18 runtime warnings of the same two audio-session
main-thread types described above. The full synthetic reader result remains
applicable: no reader source changed after that run. The later short phone trial
does not establish measured responsiveness/visible latency, actual interruptions
or headset route changes.

Read-only independent follow-up reviews approved the exact reader/session fixes
and the subsequent Choose → Pause correction, with no remaining material
findings. A separate verifier checked the result summaries, test identities,
warning counts, unchanged pure source, project plist and whitespace. No test
suite was rerun merely to repeat passing evidence. The simulator's original
test plan was restored byte-for-byte after the public-sample runs.

## Signed iPhone build and remaining trial

The reviewed, frozen product source also builds as a signed Debug iPhone app
using the existing local signing configuration:

```sh
xcodebuild -quiet -jobs 2 build -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination 'generic/platform=iOS' \
  -derivedDataPath DerivedData/D03-Phone \
  -clonedSourcePackagesDirPath .build/SourcePackages
codesign --verify --deep --strict \
  DerivedData/D03-Phone/Build/Products/Debug-iphoneos/BookSync.app
```

Both commands exited zero with outer developer-tool access; the app's minimum OS
is 26.0. An independent sandbox-only signature check returned
`CSSMERR_TP_NOT_TRUSTED`; the exact command passed with outer access, without
resigning or changing the app. The ignored build log is
`LocalReports/AliceDemo/D03-Phone-Build.log`. It contains a generic-device
placeholder metadata diagnostic, with no compiler errors or compiler warnings.
This is a signed build result, not a phone installation or playback result.

The phone is an iPhone 15 Pro running iOS 27.2.1 build 24B156. It was unavailable
during the build, and the first installation attempt failed with CoreDevice4016
before changing the app. After the owner reconnected the cable and confirmed
Finder visibility, installation and `--book-demo` launch both exited zero.
The ignored logs/JSON are `D03-phone-install-2` and `D03-phone-launch-2` under
`LocalReports/AliceDemo/`.

The initial phone launch correctly reported missing cached media. A scoped file
listing confirmed no `AlignmentAlice` files in Caches; the original checkpoint
folder still contained its manifest and all 34 `window-N.json` files. Restoring
only the existing public `alice.epub` and `alice.mp3` to the app cache resolved
this fixture issue without a code change or retranscription. This development
cache requirement is distinct from the later durable library/import work.

Relaunch produced a fresh schema3 report with the current pipeline, all34 windows,
1,636/1,890 timed sentences and 2,351 spans. The report records 1.742 seconds before
publishing; this is not total launch time or an accuracy measurement. Evidence:
`LocalReports/AliceDemo/D03-phone-loaded-alice-3.json`.

After **First mapped passage → Play / Listen**, the owner confirmed audible
narration and advancing sentence highlighting on the phone. The owner then
confirmed both **Read → Play / Listen** without page movement resumes at the
paused point, and **Read → Next → Play / Listen** starts from the selected sentence
on the new reading page. These are short functional spot checks, not the held-out
correspondence evaluation or a measured 0.5s display-latency result.
