# T06 validated file import and initial library UI

Status: complete. The native service, initial library/review UI, simulator and
physical checks pass. The owner confirms iCloud Drive import, persistence after
forced relaunch, and local On My iPhone selection/duplicate handling. Independent
code/fix review approves the implementation; final acceptance/status documentation
is included in the required pre-commit review. No transcription starts on import.

## Delivered behavior and contract

The default app opens a native Library with Add Book, persistent title/author
rows, basic book details and startup/refresh retry. Add Book selects an EPUB,
then an MP3/M4B through the system Files importer. Continue copies and validates
both files before showing an editable display title, author, filenames, format,
duration and available chapter count. Add to library atomically commits through
T05; entries say Not prepared. There are no pretend preparation or playback
controls. Full preparation/status/details remain T07/T08.

Identical fingerprints offer Open Existing if the committed sources exist.
Missing-source matches fail clearly; startup reconciliation issues appear as
Needs attention. Presence checks are not a full integrity rehash, and full live
status/recovery work remains T08.

```swift
ImportService(repository:access:)
prepare(book: URL, audio: URL,
        progress: @escaping @Sendable (ImportProgress) -> Void) async throws -> ImportDraft
commit(_ draft: ImportDraft, title: String, author: String?) async throws -> LibraryRecord
discard(_ draft: ImportDraft) async throws
```

The main-actor service uses one repository with detached bounded copy/audio
inspection. Drafts carry staging UUID/paths, streamed fingerprints, filenames,
validated metadata and an optional duplicate record. Coordinated reads use 1 MiB
buffers with incremental SHA-256 and balance successful security-scope grants.
Cancellation reaches child work and NSFileCoordinator. Errors/cancellation clean
staging; UI generations reject stale results/progress and dismissal discards an
uncommitted draft. Selected originals are only read. No uploads, speech assets,
microphone request, dependency or storage-schema change is added.

Two initial material review findings are fixed: retained startup issues now
surface in the UI, and the serialized repository commit accepts optional
`expectedBook`/`expectedAudio` fingerprints (default nil for existing callers).
T06 supplies both validated fingerprints; same-length mutations reject before
publication and clean staging. Both source mutations have regressions. Independent
follow-up review approves these fixes with no remaining material findings.

EPUB validation reuses the bounded protected native loader. Audio validation
checks actual container, playability/protection and first/last decoded samples;
full-file decodability is not established. Duration uses original decoder frames.
Metadata does not establish matching editions.

### Extensionless audio

T05 stores fixed extensionless `audio`. A generated MP3 reproduced unhinted
AVURLAsset rejection while AudioFile/AVAudioFile decoded it successfully. The
installed SDK's public `AVURLAssetOverrideMIMETypeKey` (iOS17+) with header-verified
`audio/mpeg` or `audio/mp4` fixes that boundary without renaming sources. External
asset references are forbidden. T10's eventual player must preserve this hint.
M4B shares the native M4A container: acceptance requires a selected `.m4b` filename
plus valid container/decoding/protection checks; the bytes do not reliably
distinguish renamed M4A. Filename alone never establishes validity.

## Automated and visual verification

Xcode 27.2. Simulator iPhone18Pro/iOS27.2:
`LocalReports/T06-Import/ReviewFixFinal.xcresult` reports 9 selected tests,
11 parameter executions, zero failures/skips/runtime/compiler warnings/errors.
The same final source on iPhone15Pro/iOS27.2.1 build24B156 reports the same
9/11 passes and zero warnings/errors in `Phone-20261117-1.xcresult`.
`xcresulttool` confirms actual selection/counts and successful build results.
The signed app passes `codesign --verify --deep --strict` and is installed by the
physical hosted run, then launched normally without fixture/demo arguments.

Coverage: real native MP3/M4B validation, fingerprints/original-byte preservation,
duplicates/changed bytes, corrupt EPUB/audio, repository reopen, immediate and
mid-copy cancellation, injected low space, scope counters, missing sources and
validated-staging mutation. Because the expected-source boundary changes shared
storage, focused storage 14/full SwiftPM 197 tests were rerun and pass
(`ReviewFix-full-swiftpm.log`). The generated fixtures live in temporary roots;
physical tests do not touch the owner's library/private media. Earlier
zero-selected or compile-failed runs are not counted as passes/behavioral RED.
The valid-MP3 failure before the MIME hint is a behavioral reproduction.

Root inspected generated-fixture simulator screenshots in ignored
`LocalReports/T06-Import/`: `library-empty.png`, `review-normal.png`,
`review-dark.png`, `review-accessibility-largest.png`. Native light/dark review
is readable; largest Dynamic Type wraps file values vertically in the scrolling
Form, while the single-line title field abbreviates. Full VoiceOver/off-screen
scroll interaction is not established. These shots precede the review fixes;
ordinary layout is unchanged. Temporary public preview inputs were removed,
normal launch restored, and prior simulator text/appearance preferences restored.
No private screenshots are taken. The DEBUG-only `--import-review-fixture` route
is not used in normal or release flow.

Reproduce with fresh result paths:

```sh
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination 'platform=iOS,id=IPHONE_UDID' \
  -derivedDataPath DerivedData/D03-Phone \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -parallel-testing-enabled NO \
  -only-testing:BookSyncTests/ImportServiceTests \
  -resultBundlePath LocalReports/T06-Import/Phone-20261117-1.xcresult
xcrun xcresulttool get test-results summary \
  --path LocalReports/T06-Import/Phone-20261117-1.xcresult
xcrun xcresulttool get build-results \
  --path LocalReports/T06-Import/Phone-20261117-1.xcresult
```

For simulator, use destination
`platform=iOS Simulator,id=4218EBC6-856E-448B-865D-58BC8EA81360` and
`DerivedData/D01-Loader`. Developer tools run with outer access. The earlier
signed generic build has only an Xcode generic-device metadata diagnostic;
the final physical build/test has zero compiler/runtime warnings.

## Actual Files-picker acceptance

The owner imports the supplied long-book EPUB+MP3 from iCloud Drive, reaches
Review/Add, and confirms the Not prepared entry. Device listing shows one
committed pair. Stored source fingerprints/counts match independent streamed
read-only fingerprints of the Mac originals: 1,579,652-byte EPUB and
673,509,083-byte MP3; duration168,368.076s, MP3, `notPrepared`/`notStarted`, no map.
The small private record stays ignored; only aggregate comparison booleans/counts
are printed (`provider-import-metrics.json`). No second whole-audio transfer back
to Mac is performed.

After forced termination/normal relaunch, the owner confirms the row persists.
The owner copies both sources to On My iPhone, selects those local copies,
continues through validation, and confirms Open Existing works. This exercises
local selection/copy/validation and duplicate handling; it does not create a
second independent record. Final scoped device listings show one committed pair
and zero staging entries. Original provider/local sources are not moved/deleted.

This establishes actual provider-backed selection, not a cold network download,
a different provider, blocked-provider cancellation or real disk exhaustion.
Automated injection covers relevant failure/cleanup boundaries. Protected-media
and MP3-artwork fixtures, full accessibility and locked/background behavior remain
unverified; no broader claims follow from import acceptance.

## Compatibility follow-up: Genefather

The first owner-selected EPUB from iCloud fails the generic book-open check.
The supplied local copy is 2,433,835 bytes: it begins with a ZIP/EPUB header but
has no central-directory, ZIP64 end-directory or ordinary end-directory record.
Python zipfile rejects it; system unzip exits9 with missing-end-directory error.
Size/mtime are stable during read-only inspection. No source text, archive paths
or raw private-bearing errors are printed. Phone/provider bytes have not been
compared with this supplied copy, so byte equality is not established.

The owner reports this book opens in Apple Books and other readers. That is a
compatibility issue to investigate, not a settled DRM diagnosis or a reason to
abandon support. Track byte-identical reader comparison, native rejection cause,
and bounded compatibility handling as deferred T06A. Do not silently alter
originals, weaken archive/resource/privacy limits or invent a repair. No picker
or loader change is made on an unverified hypothesis. Failure leaves zero
staging entries and no committed partial pair. This known follow-up does not
block the owner-approved preparation milestone.
