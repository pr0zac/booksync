# T06A Genefather compatibility assessment and M4B fix

Status: current-file native compatibility checks pass and a narrow M4B import
fix passes generated regressions. Independent exact read-only review approves the six-file candidate with no
material findings; final review-status closure was checked before the task commit.
The later integrated phone build also imports the current pair through Files;
stored fingerprints match both supplied Mac originals. No EPUB repair, speech
preparation, alignment accuracy or full-book playback is claimed by this task.

## What changed during investigation

The first supplied local EPUB was2,433,835 bytes: it began with a ZIP/EPUB header,
but no central-directory or end record was present. Python zipfile and system
unzip rejected that observed copy. The owner reports the book opens in Apple
Books/other readers, which warrants investigation rather than a DRM conclusion.

The local file subsequently changed to2,447,074 bytes without agent writes. The
current copy has73 ZIP entries, valid checksums for all entries, no encrypted
entries and complete directory/end records. Its directory starts at2,441,646.
The earlier byte sequence was not retained for a prefix/content comparison.
We did not retain the earlier bytes and cannot establish why the file changed,
whether it was replaced/still copying, or which exact bytes were on the phone.
An optional owner clarification remains unanswered; no causal claim depends on it.

The current EPUB opens with the unchanged native iOS publication loader. Mac
canonical source indexing passes for42 HTML spine resources,9,216 sentences and
97,251 raw words. Full native source-range verification also passes. Matching
projection is1,869,866 bytes; full snapshot27,108,777 bytes. No archive-loader,
normalization, source-ID, map-version or security-limit change is needed for this
current copy. Native-source metrics/proofs remain ignored locally.

## Reproduced audio bug and minimal fix

The supplied M4B is identified by native AudioFile as `kAudioFileMPEG4Type`
(1836069990, `mp4f`), not the M4A/M4B-specific IDs our importer allowed. The SDK
and [Apple's file-type reference](https://developer.apple.com/documentation/audiotoolbox/kaudiofilempeg4type)
define this distinct MPEG-4 identifier. Both the original `.m4b` path and a
separate extensionless copy are playable, report no protected content and decode
1,024 frames at both ends. Metadata:44,100Hz,1,627,464,640 frames,
36,903.9600907 seconds, one chapter locale. This is bounded sampled decoding,
not whole-file semantic validation or correspondence evidence.

The native simulator pair probe opens the book successfully and then fails at
Checking audiobook with unsupportedAudio. The existing format switch rejects
this valid native MPEG-4 audio before later checks. The production fix adds only
`kAudioFileMPEG4Type` to the M4B container branch. The selected filename must still
be `.m4b`; playability, protection, native decoding, duration and source integrity
checks remain unchanged. Generic `.mp4`/`.m4a` selections still reject. Container
and filename checks do not establish an unabridged matching audiobook edition.

## Regression and actual current-pair verification

A generated regression uses the existing redistributable four-second tone
fixture. It changes only the ISO-BMFF ftyp major/compatible M4A brands to generic
isom/mp41 values and asserts native AudioFile actually classifies the result as
MPEG-4. No private audio or new binary fixture enters Git.

Before the fix, the positive `.m4b` case fails unsupportedAudio while `.m4a` and
`.mp4` rejection cases pass: one test/three parameter cases, build succeeds and
zero compiler/runtime warnings. After the one-case fix, all affected import
suites pass10 tests/14 parameter executions, with zero failures, skips, compiler
or runtime warnings. Results in the main checkout's ignored
`LocalReports/T06A-EPUBCompatibility/`: `Generated-RED-1.xcresult` and
`Generated-GREEN-1.xcresult`, iPhone17 simulator/iOS27.2 build24B8117.

A temporary explicit current-pair probe then passes one actual simulator test:
`Supplied-Pair-GREEN-2.xcresult`. It copies the current2,447,074-byte EPUB and
585,759,407-byte M4B, prepares/commits/reloads them through the real import service
and repository, and confirms the stored fingerprints equal independent streamed
fingerprints of both Mac originals. Duration is36,903.9600907 seconds, one
committed temporary record is Not prepared, and no map exists. This is a complete
native import check; it is not ASR, playback/listening accuracy or a provider UI
check. Numeric results: `current-pair-import-metrics.json`.

The temporary test helper is removed and its source restored byte-exact to the
regression-tested candidate before review. Only the explicitly owned private
input/expected/result files are deleted from the simulator after recording
aggregate metrics; their absence is verified and normal empty Library launch
restored. The diagnostic repository is separately cleaned. No private book
screenshots, source text, transcript or metadata/title is logged or tracked.

Earlier diagnostic failures and a setup-failed zero-selected invocation are not
counted as passes. The initial pair probe only located the swallowed error;
the later fixed-code phase probe localized audio validation. Actual source/mapping
and final pair results above are separately recorded.

The signed generic-iOS Debug build and `codesign --verify --deep --strict` pass,
using the already configured owner team as a command-line override. No account,
project signing settings or machine-wide tools are changed. Log:
`signed-ios-build.log`. This is not installation/device acceptance.

## Reproduction and next device check

```sh
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination 'platform=iOS Simulator,id=5EEE1E6A-EAE9-4E65-B541-6F5B2CE39ACB' \
  -derivedDataPath /private/tmp/booksync-t06a-derived \
  -clonedSourcePackagesDirPath /Users/zac/Development/booksync/.build/SourcePackages \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO \
  -only-testing:BookSyncTests/ImportServiceTests \
  -only-testing:BookSyncTests/MPEG4AudiobookImportTests \
  -resultBundlePath LocalReports/T06A-EPUBCompatibility/Generated-GREEN-1.xcresult
```

Use a fresh result path and current checkout. The supplied-pair diagnostic is
opt-in and was temporary; it is not bundled or silently run by ordinary tests.
Pure alignment/storage/audio code is unchanged, so already passing unrelated
SwiftPM suites are not repeated. New checks target actual import behavior.

The original phone failure's byte sequence remains unestablished. If a different
EPUB-reader rejection persists, compare byte-identical copies before proposing
archive recovery. Do not silently repair originals or weaken limits.

## Integrated phone confirmation, 2026-11-17

During T07 device validation, the owner imports the current EPUB and M4B through
the phone's system Files picker and confirms the library shows Not prepared.
The iPhone15Pro runs iOS27.2.1 build24B156. Root reads the new app-owned record:
its EPUB2,447,074bytes and M4B585,759,407bytes match independently streamed SHA-256
fingerprints of both supplied Mac originals. Native duration is36,903.9600907s,
formatM4B, statusnotPrepared, and no alignment map exists. The earlier owner pair
and public diagnostic pair remain in the library. The combined generated import/
preparation device suites also pass48 functions/57 parameter executions with zero
failures/skips/warnings/errors, as recorded in the T07 report. Numeric evidence:
main `LocalReports/T07-Preparation/phone-genefather-import-metrics.json`.
No private publication rendering, full audio preparation, playback or alignment
acceptance is implied. The live preparation display defect found with the public
Alice sample remains a separate T07 issue.
