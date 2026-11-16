# D01: experimental Alice pair loader

The DEBUG-only loader opens the cached public Alice EPUB and MP3, assembles a map
from the existing completed checkpoint set through `AlignmentBenchmark.run`, and
reopens it against the actual publication's current-platform sentence index. It
checks the report's byte count and SHA-256, bounds the map read to 64 MiB, checks
source/audio fingerprints and report counts, and delegates map version,
provenance, sentence identity, and span validation to `AlignmentMap.decode`.
Missing media, missing or incompatible/corrupt checkpoints, and invalid artifacts
fail rather than starting transcription or inventing a mapping. Cancellation is
propagated. The demo explicitly names the original Alice checkpoint directory
`db2903f543b34021aaff7f34c5ff591a35b2a48c8572e5391dc576f53711a18c`.
The benchmark's optional saved-root path reads a bounded manifest, verifies its
source hash, original provider, plan, namespace, duration and derived directory
identity against the actual audio, and then validates the original windows. Its
default current-provider behavior remains unchanged. No provider provenance is
rewritten.

This loader is experimental: reopening establishes artifact compatibility, not
alignment accuracy. It does not accept the full feasibility route or prove phone
behavior. Public media, transcripts, and generated maps are not committed.

## Verification

- Initial hosted `build-for-testing` (generic iOS Simulator, Xcode 27.2,
  isolated `DerivedData/D01-Loader`) failed on the expected missing loader symbols
  in the focused tests before implementation.
- `xcodebuild -quiet -jobs 2 test -project BookSync.xcodeproj -scheme BookSync -destination 'platform=iOS Simulator,id=4218EBC6-856E-448B-865D-58BC8EA81360' -derivedDataPath DerivedData/D01-Loader -clonedSourcePackagesDirPath .build/SourcePackages -only-testing:BookSyncTests/DemoBookLoaderTests CODE_SIGNING_ALLOWED=NO`
  exited 0. Result bundle summary: iPhone 18 Pro simulator, iOS 27.2 build
  24B8117; 3 passed, 0 failed, 1 skipped (the opt-in prepared-pair test).
  This command compiled the app and hosted tests.
- Focused generated-data tests cover missing cached media, cancellation, corruption,
  and an actual source-index mismatch. Existing map and checkpoint tests cover
  their underlying validation rules. The default run skipped the opt-in prepared
  pair, which uses the existing `runPublicSamples` flag.
- An initial opt-in run with original checkpoints and the default current-provider
  identity failed with missing checkpoints: the saved provider identifies OS build
  24B119 while the simulator reports build 24B8117. No checkpoint was renamed or
  retranscribed. The conditional saved-manifest path was added after this result.
- Four generated-input tests passed after that change, including manifest audio,
  duration, namespace, plan, and directory mismatches.
- With the original staged EPUB, MP3 and checkpoint envelopes, the coordinated
  simulator command below exited 0; `D01-PreparedLoader-2.xcresult` reports five
  passed, zero failed, zero skipped. The real loader opened the current-platform
  publication, validated all 34 windows and preserved the saved manifest provider
  and checkpoint identity in the map provenance.

  `xcodebuild -quiet -jobs 2 test -project BookSync.xcodeproj -scheme BookSync -destination 'platform=iOS Simulator,id=4218EBC6-856E-448B-865D-58BC8EA81360' -derivedDataPath DerivedData/D01-Loader -clonedSourcePackagesDirPath .build/SourcePackages -parallel-testing-enabled NO -only-testing:BookSyncTests/DemoBookLoaderTests -resultBundlePath LocalReports/AliceDemo/D01-PreparedLoader-2.xcresult CODE_SIGNING_ALLOWED=NO`
- No physical-device loader run or phone accuracy, thermal, or battery claim is
  established by these simulator checks. The separate Mac map generation and
  independent review are recorded by the task owner.

The existing Swift CLI also completed a fresh generate-only Mac run from
`LocalReports/AliceDemo/job.json`: all 34 windows validated; 1,636 of 1,890 sentences
have timing evidence, 254 are unmatched, with 2,351 spans. Matching took 0.965s and
total time before publishing was 1.361s, excluding the 2.15s incremental build. No labels or
evaluation were supplied; these are preparation/coverage observations, not
measured correspondence accuracy. The 547,864-byte map has SHA-256
`a4c83e71a50d16a84df3ae2dc2b9da783a8315390078f73e1ded710c8f7c47b3`.
The CLI validated/reopened its current map before publishing. Input media,
checkpoints and outputs remain ignored. Simulator staging preserved original
checkpoint envelopes/provider, and the prior public-test plan flag was restored
after the successful integration check.

Independent verification confirms the five-test simulator result and Mac map
metadata; project plist and whitespace checks pass. Independent read-only
code/spec review approves the exact ten-file candidate with no material findings,
including the loader, saved-root adaptation, tests, project configuration and
planning/parked-research documentation. Final task/review tracking edits receive
a scoped follow-up before commit. D02/D03 remain to connect this loader to progress
coordination, playback and the visible reader. No physical-phone or accuracy result
is established.
