# D04 native large-book compatibility check

Status: complete as a scoped native compatibility assessment. The physical-phone
check passes. This task checks native opening/indexing, exact source
navigation and audio playback/seeking on the supplied long private pair. It does
not run transcription, assemble an alignment, or establish synchronization
accuracy, measured highlight latency or long-run preparation capacity.

## Scope and input privacy

Read-only container/audio metadata inspection found a roughly1.6MB EPUB,
3.5MB expanded archive with237 HTML resources (largest52,563 bytes), and a
673,509,083-byte MP3 with168,368.076 seconds of audio (about46h46m).
These metadata checks alone do not establish that the phone can open the book.
The standard300s processing plan would contain562 windows; none are transcribed
by this check.

The owner's original private files remain under ignored `PrivateMedia/`.
They were staged into a separate app-owned `LargeBookCheck` directory as generic
`Book.epub` and `Audio.mp3`. The device listing confirms exactly two files with
byte sizes matching their originals. The Alice demo inputs and completed
transcription checkpoints were not replaced. Media, source indexes and source
text are excluded from Git and logs; this test produces only numeric local
diagnostics and no screenshots or sentence-bearing attachments.

The check requires a bounded explicit `LargeBookCheckPlan.json` opt-in. No prior
check directory or plan was present on the phone. The one-shot cleanup flag
removes the temporary plan after private execution; a generated fixture test
never reads private media or writes its report.

## Native operations and evidence boundary

The hosted check reuses `PublicationSession`, `BookAnchorIndex`, `DemoPlayer`
and `BenchmarkSampler`. It retains the complete matching index while mounting
the real Readium navigator, then resolves exact original DOM ranges in
first/middle/last distinct indexed resources. It independently seeks and plays
the audio near beginning/middle/end. These independent sample positions are
capacity probes, not claims that selected text and audio correspond.

Reported memory is the main app/test-host process lifetime peak RSS, including
framework/startup allocations and excluding separate WebKit processes. Baseline
and final peaks are not isolated per-stage allocations. Short playback cannot
establish long-run battery, thermals, full-book alignment capacity, accurate
spoken onsets or physical audible output. Full preparation follows durable
storage/import/recoverable jobs rather than running a47-hour job through this
test.

## Simulator verification

Installed toolchain: Xcode27.2 build27B52. The focused hosted suite on iPhone18Pro
simulator/iOS27.2 reports1 generated-fixture pass,1 private opt-in skip and0
failures in `LocalReports/LargeBookCheck/generated-20261116-2.xcresult`.
An initial build failed because the enabled trait accessed actor-isolated plan
state; that compilation issue was corrected before the passing run. It was not
a behavioral test failure. The passing result contains6 runtime warnings about
the existing synchronous main-thread audio-session calls, retained from the demo
adapter; this is not a measured responsiveness result.

The simulator run predates a one-line explicit navigator-detachment cleanup.
Independent follow-up review approved that change; the final phone build and both
generated/private cases below verify the resulting frozen source.

## Physical-phone result

iPhone15Pro, iOS27.2.1 build24B156, Developer Mode enabled. The final signed hosted
build and test run exit zero. `xcresulttool` confirms2 passed,0 failed,0 skipped:
the generated fixture and the actual private pair both ran. Result bundle:
`LocalReports/LargeBookCheck/Phone-1.xcresult`; numeric report:
`LocalReports/LargeBookCheck/phone-report-1.json`.

| Operation/observation | Measured result |
| --- | ---: |
| Complete EPUB open/source indexing |9.2073s|
| Complete native matching-index construction |1.6452s|
| Indexed sentences |35,197|
| Indexed source resources |230|
| Matching-index tokens |418,276|
| Lifetime peak RSS before private check |242,188,288B (230.97MiB)|
| Lifetime peak RSS after private check |423,837,696B (404.20MiB)|
| Exact first/middle/last resource navigation |3/3|
| Navigation/check elapsed time |0.2184 /0.8404 /0.3846s|
| Audio duration |168,368.076s|
| Actual seek times |0.1 /84,184.038 /168,367.076s|
| Advancement during each short playback check |0.3082 /0.2873 /0.2666s|
| Maximum observed thermal state |0 (nominal)|
| Charging state, start/end |2/2 (charging)|
| Battery fraction, start/end |0.9/0.9|

All three seeks complete at the requested times within the test's0.1s tolerance;
each target advances during actual playback. The approximately0.5s playback
sampling intervals include player startup and do not measure seek-only or spoken
onset latency. The navigation timings include exact-range verification; they are
not the0.5s live-highlight transition acceptance test. No human audible/private
correspondence check is claimed.

The result has12 runtime warnings for the same synchronous main-thread audio
session operations already disclosed in D03;0 compiler warnings/errors.
Xcode's supplementary device-diagnostic collection reports an error and leaves a
partial local diagnostic archive, while both selected tests pass. This is not a
test failure or an app resource crash. Raw results/diagnostics remain ignored
locally; only the numeric summary belongs in Git.

The private test consumes its one-shot plan. A successful scoped device listing
afterward confirms the prior plan absence is restored. Its source media remains
in the separate app-owned check directory for repeat checks; the Mac originals
and Alice files are unchanged. App-owned files can be included in OS backups;
no content-upload path is added by this task.

## Reproduction, review and next action

After staging the private pair and explicit one-shot plan described in README:

```sh
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination 'platform=iOS,id=IPHONE_UDID' \
  -derivedDataPath DerivedData/D03-Phone \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -parallel-testing-enabled NO \
  -only-testing:BookSyncTests/LargeBookCompatibilityTests \
  -resultBundlePath LocalReports/LargeBookCheck/Phone-1.xcresult
xcrun xcresulttool get test-results summary \
  --path LocalReports/LargeBookCheck/Phone-1.xcresult
```

Use a fresh result path for later runs. Developer tools ran with outer access;
no machine-wide setup or dependency change was needed. The independent read-only
review approved code/tests/configuration/privacy/docs before private execution
and then approved the explicit navigator-detachment cleanup. Final result and
task-status documentation are included in the required pre-commit follow-up.
Project plist and whitespace checks pass. Pure/runtime source is unchanged, so
the prior pure suite was not repeated.

The measured native opening/indexing/navigation/playback path does not reproduce
the historical experimental Mac alignment memory failure. It supports proceeding
to T05–T08's experimental durable library/import/preparation workflow. It does
not establish full47-hour transcription, map assembly, alignment accuracy,
background/locked operation or long-run thermal/battery/storage capacity. Those
checks follow the recovery-capable workflow rather than extending this probe.
