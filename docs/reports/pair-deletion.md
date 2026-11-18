# T15 safe pair deletion and storage management

Book Details already offered confirmed deletion and showed per-pair storage.
T15 adds lifecycle handling to that path. BookSync closes the matching Reader
or Player and invalidates native seek and navigation callbacks. The preparation
coordinator cancels and drains work for the pair before the repository moves
the directory out of the library. The repository actor serializes that move
with progress and alignment writes. Each late write must find a live record
before it can publish anything.

## Interruption recovery

The live pair directory is moved within the app's library root from
`Books/<id>` to `Deleted/<id>` with Darwin's exclusive rename. A successful
move removes the entry from the library before recursive cleanup. The
destination cannot replace an existing staged deletion. Reconciliation on
startup retries cleanup of staged entries. A failed cleanup leaves the
book absent from the library and raises a local cleanup notice. The installed
Mac, iPhoneOS, and simulator SDKs declare the rename operation. [Darwin rename documentation](https://raw.githubusercontent.com/apple-oss-distributions/xnu/main/bsd/man/man2/rename.2).

Reconciliation also removes disposable decoded scratch for idle pairs. It
keeps resumable transcripts and published maps, and leaves active preparation
scratch alone. A scratch directory that cannot be safely reclaimed produces
an issue for that pair while the rest of the library opens.

## Storage policy

The storage figure is the sum of regular-file lengths in the app-owned pair
directory. It includes the EPUB and audio copies, the record, and any derived
and working files present at the time of measurement. It measures logical file
lengths. Original Files documents are outside this directory. The importer
releases access to them after copying.

App-owned imported media, the record, and published maps are eligible for OS
backup. The app marks staging, preparation work, and pending-deletion directories
as excluded from backup. The repository explicitly sets iOS
complete-until-first-user-authentication protection on its managed directories,
imported media, records, and published map files. The checkpoint and scratch
writers leave per-file protection to iOS. Deleting the app's copies does not
erase existing backups. The simulator checks backup flags and protection
attributes where available. Encryption and backup execution were outside this
verification. [Apple backup guidance](https://developer.apple.com/documentation/foundation/optimizing-your-app-s-data-for-icloud-backup).

## Player regression

The generated 60-second MP3 exercised all three cases on iPhone 18 Pro
simulator, iOS 27.2 (24B8117). The baseline failed while playing, during a held
native seek result, and during a held seek after close began. The model remained
active after the existing Delete Book entry had removed the files.

The focused fix passed all three invocations with zero failures, skips, or
runtime warnings. Deletion releases the player, rejects new seeks, and ignores
a held native seek result when delivered afterward. Local evidence is in
`LocalReports/T15-Deletion/Player-Delete-Control.xcresult` and
`Player-Delete-Focused.xcresult`. A fourth case then reproduced a race when the
same player was reopened before its previous close finished. The player now
registers after that close drains and checks whether deletion began while it
waited. All four cases passed in the final simulator run.

## Storage and preparation regressions

- A held transcription window receives cancellation. Deletion waits for it to
  exit, then removes the pair. A failure purging the staged directory still
  releases the worker so it can prepare another pair.
- Deleting an idle pair leaves a sibling's active transcription and scratch
  intact. Separate tests preserve another pair and the original Files documents.
- An injected failure after an alignment candidate is written leaves the old map
  published. Deletion removes both artifacts. Reopening the repository rejects
  late alignment and session writes to the removed pair. The repository actor
  serializes map publication and deletion.
- A fresh repository removes an interrupted deletion, reclaims idle scratch,
  and preserves durable checkpoints and published maps. A blocked cleanup is
  reported without preventing access to the rest of the library.

## Verification

- `swift test --disable-automatic-resolution --disable-xctest --jobs 2` passed
  261 test functions across nine Mac test products (`SwiftPM-All-Final.log`).
- The broader iOS 27.2 simulator suite passed 146 invocations across playback,
  progress, preparation, and storage before the review fixes. It skipped one
  opt-in test that requires the public Alice fixture (`Hosted-Deletion-Final.xcresult`).
- The final focused simulator suite ran the storage and preparation suites, the
  hosted library deletion check, and the four player deletion cases. It passed
  53 functions and all 66 invocations with zero failures, skips, or runtime
  warnings (`Hosted-Deletion-Reviewed.xcresult`).

Reports are under `LocalReports/T15-Deletion/`. All test data were disposable.
T15 verification used the Mac and simulator. Device lifecycle and system
expiration during real transcription are tracked in T16.
