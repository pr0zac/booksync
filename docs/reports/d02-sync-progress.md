# D02 — Pure synchronization progress

The coordinator uses validated `AlignmentMap` lookups and keeps raw audio time,
reader anchor, currently mapped sentence, authority and follow state in memory.
It has no player, reader, persistence or scheduling dependencies. The generated
fixture has two mapped sentences, an audio gap and an unmatched sentence.

## Adapter contract for D03

Construct `SyncProgress(map:)`; serialize `handle(_:)` calls and execute effects in
order. State is exposed through read-only `authority`, `revision`, `readerSentence`,
`audioTime`, `mappedSentence`, and `following`. `mappedSentence` is nil in a gap;
`readerSentence` is the last reading anchor, not a safe fallback target. The
coordinator keeps the eligible resume target separately.

- `readerSelection(id)` means a genuine settled read position or explicit Continue
  action. It switches to read authority and requests pause if listening.
  `readerUnresolved` represents a genuine user page change that cannot resolve a
  sentence; it removes the eligible target. Do not send either event for a browsing
  preview, programmatic navigation, restoration, or layout changes.
- `listen` in read mode requests a revisioned seek to the eligible sentence start
  or retained exact paused time. A successful current completion requests play.
  Without an eligible target it returns `unavailable`. In listen mode it requests
  play at the player's current position, without seeking; while a seek is pending
  it does nothing.
- For `read(pausedTime:)`, pause the player and read its actual current time on
  the player actor before sending the event. The returned `pause` is idempotent.
  No periodic tick estimate may substitute for the actual paused time. A gap
  yields `unavailable` and cannot reuse the last mapped anchor.
- `audioPosition(time)` is actual original-media player time. `audioSeek(time:,
  resumePlaying:)` requests a revisioned user seek. For each seek effect, pass
  its revision and the resulting actual time to `seekCompleted`; report failure
  with `success: false`. Ticks are ignored while a seek is pending. The adapter
  must also reject obsolete player operations/completions and prevent an old
  asynchronous seek from physically overriding a newer operation. A failed seek
  emits `seekFailed`, never play. `pause(actualTime:)` records the actual player
  time after pausing and invalidates pending seeks.
- `browse` suspends follow without changing audio authority. `returnToNarration`
  navigates to the current mapped sentence or returns `unavailable` in a gap or
  during a pending seek. An unavailable Return leaves follow suspended; the user
  can retry after a mapped position becomes available. `readerMovedProgrammatically`
  and `layoutChanged` are inert. Mark adapter navigation callbacks programmatic.
  D03 must independently maintain a latest-navigation generation, cancel obsolete
  navigation where possible, and check current authority, follow state and intended
  destination before applying or completing asynchronous navigation. Seek revision
  alone cannot order navigation: normal audio ticks and browsing do not advance it.
  The coordinator does not issue navigation completion events.
- Apply `highlight(id)` / `clearHighlight` and `navigate(id)` to the reader;
  `unavailable` and `seekFailed` require explicit UI feedback. Do not infer a
  target from the last trusted sentence. The map's bounded continuity spans are
  respected as supplied, without generating new timing evidence.

## Verification

2026-11-16, Mac SwiftPM (Xcode 27.2 toolchain; macOS target reported by Swift
Testing as arm64e-apple-macos14.0):

```sh
env CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache" \
  SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/swift-cache" \
  swift test --cache-path .build/cache --config-path .build/config \
  --security-path .build/security --manifest-cache local --disable-xctest \
  --filter SyncProgressTests
# 12 tests passed

env CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache" \
  SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/swift-cache" \
  swift test --cache-path .build/cache --config-path .build/config \
  --security-path .build/security --manifest-cache local --disable-xctest
# exit 0; 183 tests across seven test executables passed
```

The tool sandbox blocked SwiftPM's manifest sandbox (`sandbox_apply: Operation not
permitted`); both passing runs used outer execution access. Test-first runs showed
missing coordinator/API compilation failures and behavioral failures for stale
Return-to-narration, resuming in an audio gap, and a Return during a pending
same-sentence seek before their respective fixes. The latter is not queued;
follow remains suspended and a successful explicit retry navigates.
The focused and full logs are retained in ignored `LocalReports/AliceDemo/` as
`D02-focused-fix.log` and `D02-full-fix.log`.
The hosted focused suite was also run after the review fixes:

```sh
xcodebuild -quiet -jobs 2 test -project BookSync.xcodeproj -scheme BookSync \
  -destination 'platform=iOS Simulator,id=4218EBC6-856E-448B-865D-58BC8EA81360' \
  -derivedDataPath DerivedData/D01-Loader -clonedSourcePackagesDirPath .build/SourcePackages \
  -parallel-testing-enabled NO -only-testing:BookSyncTests/SyncProgressTests \
  -resultBundlePath LocalReports/AliceDemo/D02-Simulator-2.xcresult CODE_SIGNING_ALLOWED=NO
# exit 0; 12 passed, 0 failed, 0 skipped
```

Result summary: iPhone 18 Pro simulator, iOS 27.2 (24B8117); log and result
bundle are in ignored `LocalReports/AliceDemo/`. This hosted pure-logic test is
not a playback or visual validation. No physical-device test was run. Independent
review and task status are recorded by the coordinating agent.

Independent read-only follow-up approves the corrected code, regressions and
adapter contract with no remaining material findings. Separate verification
confirms the retained 12-test focused log, 183-test full log, 12-test simulator
result, project plist and staged whitespace checks without rerunning passed suites.
Final task/review tracking receives scoped follow-up before commit. Platform
playback, actual highlighting and physical-device behavior remain D03 obligations.
