# T05 durable local library

Status: complete. Implementation, macOS and physical/simulator checks pass;
independent exact review approves the implementation. This task provides storage,
not the Files picker, preparation runner or library screens.

## Delivered schema and API

The `BookSyncStorage` package product is linked into the app and hosted tests.
`LibraryRepository` is an actor; one actor owns a given root in the process.
Its default is app-owned `Application Support/BookSyncLibrary`. Call `reconcile()`
on startup before beginning imports; initialization itself does not run recovery
or start persisted jobs. Existing active imports are protected during the same
actor's reconciliation.

Schema1 records are at `Books/<UUID>/record.json`. Each stores display metadata,
format/duration, source byte sizes/SHA256, timestamps, record revision, session
and job snapshots and an optional committed map reference. Fixed relative source
names are `book.epub` and extensionless `audio`; format is explicit metadata and
T06 validates contents, not filename extensions. Maps are immutable
`Artifacts/<UUID>.map` generations. `Staging/<UUID>` is an uncommitted import;
`Scratch` is reserved regenerable work. Records are capped at1MiB and map reads
at64MiB. No second catalog or database is required.

Concrete operations (cross-actor calls use `await`):

```swift
LibraryRepository(root: URL? = nil) throws
beginImport() throws -> ImportStaging
cancelImport(_ id: UUID) throws
commitImport(_ id: UUID, title: String, author: String?, format: AudioFormat,
             duration: Double, session: SessionSnapshot, job: JobSnapshot) throws -> LibraryRecord
list() throws -> LibraryListing
load(_ id: UUID) throws -> LibraryRecord
update(_ record: LibraryRecord, expectedRevision: UInt64) throws -> LibraryRecord
sourceURLs(_ id: UUID) throws -> (book: URL, audio: URL)
publishMap(_ data: Data, id: UUID, expectedRevision: UInt64,
           expected: AlignmentProvenance, index: BookAnchorIndex) throws -> LibraryRecord
loadMap(id: UUID, expected: AlignmentProvenance, index: BookAnchorIndex) throws -> AlignmentMap
reconcile() throws -> [LibraryIssue]
delete(_ id: UUID) throws
```

`ImportStaging` supplies its UUID and fixed app-owned copy destinations.
`LibraryListing` contains valid records and separate bounded-code issues.
`delete` is a storage primitive serialized with other repository operations;
stopping external audio/jobs before deletion remains T15, not a T05 claim.

`SessionSnapshot` stores `reading`/`listening`, opaque raw reader locator data,
source anchor, raw audio time, canonical/last-trusted sentence, resume time and
event revision together. `JobSnapshot` stores validated status/stage, optional
pipeline/provider/checkpoint identity, completed/total windows, elapsed time and
bounded error code. Unprepared jobs require no invented provider or pipeline.
Queued and interrupted states survive reopen. Updating a stale record fails
rather than overwriting a newer job/session snapshot; callers fetch and merge
current state before retrying.

## Publication, recovery and privacy

Imports validate file presence/fingerprints and publish a completed staging
directory into Books only after policies and cancellation checks pass. T06 owns
container validation and external provider access. Atomic record replacement uses
a temporary file with policies applied before same-directory POSIX rename;
commit success is not followed by a misleading cancellation failure.
This establishes process-relaunch recovery, not a power-loss guarantee: the
implementation does not explicitly flush file/directory storage.

Map reuse checks actual source sizes before streaming hashes, then provenance,
bounded artifact bytes/digest and existing `AlignmentMap.decode` against the
current index and supported versions. A failed map-pointer write leaves the old
map and progress intact. Unreferenced generations are recoverable orphans.

Reconciliation preserves corrupt/future-schema book directories and unknown
staging entries, reports missing source/map files, and removes only owned UUID
orphan staging, unreferenced map generations and owned UUID temporary writes.
Schema1 is the initial supported format; future schema bytes are preserved and
reported unsupported. No speculative legacy migration or source deletion occurs.
Unsafe symlinks encountered in some recovery operations throw a structured path
error rather than becoming individual book issues; the caller must surface that
startup error without resetting storage.

Originals, records and committed maps are eligible for OS backup; staging and
scratch are excluded. iOS requests complete-until-first-user-authentication file
protection before publication. OS backups are separate from app-level uploads;
this module adds no network/account/upload capability. Private media and records
are not fixtures or routine log data. See [storage decision](../decisions/storage.md).

## Verification

- Focused real-filesystem SwiftPM storage suite:13 passed. Full SwiftPM suite:
  196 passed across8 targets, including the13 storage tests; recorded in
  `LocalReports/T05-Storage/fingerprint-focused.log` and `fingerprint-full.log`.
  The final regression changes each source to different same-length bytes, proving
  SHA rejection independently of the earlier size-mismatch rejection.
- Focused simulator hosted suite before the final queued/interrupted regression:
  12 passed,0 failed/skipped on iPhone18Pro/iOS27.2, result
  `LocalReports/T05-Storage/Storage-final.xcresult`. It builds the iOS app and
  hosted bundle. The later pure status change passes the focused/full Mac run;
  final physical execution below covers the frozen source, including both later
  regressions.
- Real failing tests preceded state/recovery/atomic-update corrections. The
  initial missing-type compiler failure is not a behavioral regression result.
  Focused tests cover reopen, hidden partial imports, cancellation, stale updates,
  changed sources, corrupt/missing/incompatible maps, failed replacement,
  recovery, symlink rejection and backup policies.
- Final focused physical hosted suite:14 passed,0 failed/skipped on iPhone15Pro,
  iOS27.2.1 build24B156. `LocalReports/T05-Storage/Phone-1.xcresult` reports a
  successful signed build,0 compiler errors/warnings and0 runtime warnings.
  The extra iOS case strictly requires the expected first-unlock protection
  attribute and checks backup exclusions on real files. No private media is used.
- The simulator reports no protection attribute, so only backup exclusion is
  established there. The physical attribute check passes, but it does not prove
  before-first-unlock access denial, actual OS backup contents or locked playback.
- Project plist and whitespace checks pass. No D04/private-media, transcription
  or accuracy checks were repeated. Independent read-only exact review approves
  code/tests/config/docs with no material findings. Its recommendations added
  same-length fingerprint regression coverage for both sources and clarified the
  process-relaunch versus power-loss boundary. Final evidence/status updates and
  the added regression are included in the required pre-commit follow-up.

Reproducible commands (SwiftPM uses the README cache options):

```sh
swift test --jobs 2 --cache-path .build/cache --config-path .build/config \
  --security-path .build/security --manifest-cache local --disable-xctest
xcodebuild -quiet -jobs 2 test -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination 'platform=iOS,id=IPHONE_UDID' \
  -derivedDataPath DerivedData/D03-Phone \
  -clonedSourcePackagesDirPath .build/SourcePackages \
  -parallel-testing-enabled NO \
  -only-testing:BookSyncTests/LibraryRepositoryTests \
  -resultBundlePath LocalReports/T05-Storage/Phone-1.xcresult
```

Use fresh result paths for later runs. T06 consumes this storage through its
system picker/review/copy UI; T07 connects actual processing and resumption;
T08 completes library/status/details. No new UI or processing route is claimed
by the storage task alone.
