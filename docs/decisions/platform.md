# T01 platform setup and verification

Status: T01 complete; final independent review approved.
Date: 2026-11-12.

## Environment and decisions

- Xcode 27.2, build 27B52; Swift 6.4.2; iOS and iOS Simulator SDK 27.2.
- Native SwiftUI iPhone app, iOS 26.0 deployment target, Swift 6 language mode.
  Verified simulator runtime: iOS 27.2 on an arm64 iPhone 18 Pro simulator. No
  runtime test on iOS 26.0 or other phone hardware is claimed.
- Physical device verified through Xcode/CoreDevice: iPhone 15 Pro, iOS 27.2
  (24B119), paired, Developer Mode enabled. Device IDs/serials stay in ignored
  local reports and are intentionally omitted here.
- The owner's selected development team lives in ignored
  `Config/Signing.xcconfig.local`. The tracked optional include
  `Config/Signing.xcconfig` applies to the app and hosted test targets. Personal
  signing identifiers and credentials are not committed.
- Core invariants live in a local Swift package, linked by both the app and its
  hosted test target. One Swift Testing source serves Mac and iOS tests.
- The test harness exercises `AudioTimeRange`: finite, nonnegative start and
  finite end strictly after start, preserving the original source timeline. No
  decoding, transcription, playback, or alignment behavior is implemented yet.

## Dependency evidence

Readium is pinned to exactly 3.11.1. The resolved graph has been built successfully
for the simulator and the physical-device SDK. Its lockfile is
`BookSync.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`.
The app selects Shared, Streamer, and Navigator; LCP and OPDS products are not linked.

| Resolved package | Version | Top-level license |
| --- | --- | --- |
| Readium Swift Toolkit | 3.11.1 | BSD-3-Clause |
| CryptoSwift | 1.10.0 | Custom permissive notice with acknowledgment requirement |
| DifferenceKit | 1.3.0 | Apache-2.0 |
| Readium Fuzi | 4.0.1 | MIT |
| Readium GCDWebServer | 4.0.1 | BSD-3-Clause |
| SQLite.swift | 0.17.0 | MIT |
| SwiftSoup | 2.14.4 | MIT |
| Zip | 2.1.2 | MIT |
| Readium ZIPFoundation | 3.0.2 | MIT |

Optional dependencies may appear in the resolved graph without being linked.
`ThirdPartyNotices.md` preserves each resolved package's unmodified top-level
license with its exact revision and is copied into the app bundle. Upstream
resource notices remain in their packages. Distribution/expanded licensing
review is outside T01; preserve notices when changing dependencies.

The pinned manifest declares iOS 15.0 and Swift tools 5.10. Its README lists Swift
6.0 / Xcode 16.4 for the current toolkit line without a separate 3.11.1 requirements
row. BookSync's deployment floor is stricter; the actual Xcode 27.2 builds provide
compatibility evidence for this app's selected products.

Sources: [release](https://github.com/readium/swift-toolkit/releases/tag/3.11.1),
[manifest](https://github.com/readium/swift-toolkit/blob/3.11.1/Package.swift),
[requirements](https://github.com/readium/swift-toolkit/blob/3.11.1/README.md),
[license](https://github.com/readium/swift-toolkit/blob/3.11.1/LICENSE).
Other notices were read from the pinned local checkouts, not inferred from package names.

## Verification performed

| Check | Result |
| --- | --- |
| SwiftPM core suite | Passed: 2 tests, including 10 parameterized invalid-bound cases; no failures. |
| Temporary mutation check | Removing bounds validation in an ignored copy caused all 10 invalid-bound cases to fail with the expected missing-error assertion. Working source was unchanged. |
| Core suite after mutation check | Passed again using the original working source. |
| Generic simulator app build | Passed with the resolved Readium graph. |
| Hosted simulator test run | Passed: 2 tests, 0 failures, 0 skipped. |
| Final simulator run after signing/resource changes | Passed: 2 tests, 0 failures, 0 skipped. |
| Signed device build and final incremental build | Both passed with the owner's local signing configuration. |
| Bundled dependency notices | Found in the final signed app bundle. |
| Local signature/profile verification | Passed with approved access to macOS trust services: valid signature, unexpired profile, target phone provisioned, matching app entitlement, debug entitlement enabled. |
| Physical install | Succeeded for `local.booksync.BookSync`. |
| Physical launch | Passed: owner confirmed the expected “No books yet” screen after developer trust; a subsequent trusted `devicectl` launch also exited successfully. |
| Project/links/privacy checks | Project plist, source/scheme references and documentation links checked; local signing file/build products/reports ignored. Final staged review approved with no remaining findings; private paths remain excluded. |

Representative commands and all reproducible build/test/install instructions are
in [README.md](../../README.md). Commands needing Xcode services, trust services,
SwiftPM subprocesses, or Git writes were run through the normal approved execution
flow. No global developer-directory, certificate-trust, or permission-policy
changes were made by the agent.

Local artifacts (ignored, not portable evidence):

- `LocalReports/T01-SimulatorTests.xcresult` and `T01-SimulatorSummary.json`.
- `LocalReports/T01-SimulatorFinal.xcresult` and `T01-SimulatorFinalSummary.json`.
- `LocalReports/T01-CoreFinal.log` and `T01-Mutation.log`.
- `LocalReports/T01-DeviceBuild.log` and `T01-DeviceBuildFinal.log`.
- `LocalReports/T01-DeviceInstall.json`, initial `T01-DeviceLaunch.log`, and
  successful `T01-DeviceLaunchTrusted.json` / `T01-DeviceLaunchTrusted.log`.

## Earlier setup restrictions

The initial session selected Command Line Tools while Xcode installation was in
progress. Installation completed outside the agent's actions. The earlier
workspace-only execution attempts failed on Git index writes, SwiftPM's nested
sandbox/cache, and simulator/device service access. After execution approvals
became available, Git staging/commit, real Swift tests, package resolution,
simulator services, and device access succeeded. T00 is commit `c523d64`.
Those earlier restrictions are historical, not current build blockers.

## Review and acceptance

An independent subagent reviewed the code, tests, project, lockfile, signing
configuration, notices, commands, and staged privacy checks and found no material
issues. It verified that all nine notices match pinned checkouts and both
simulator summaries show two passing tests. Its minor README status correction
was fixed and re-reviewed. It did not run competing builds.

The first phone launch was rejected before developer trust was established. The
owner then trusted their signing account and explicitly confirmed that BookSync
opened and displayed “No books yet”. This completes the physical-launch criterion;
no reading, playback, alignment, or background capabilities are implied.

All T01 acceptance checks are satisfied. Final independent review approved the
staged completion evidence with no remaining findings. T02/T03 implementation has
not started in this task commit.
