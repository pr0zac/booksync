# Local library storage

Status: T05 implementation decision verified by focused/full-suite and physical
iOS checks in the [task report](../reports/t05-durable-library.md). This choice is independent
of alignment accuracy and does not accept a production processing route.

## Decision

The initial personal-use library uses one versioned atomic Codable record per
pair behind a single `LibraryRepository` actor, with separate persistent source
media and immutable alignment generations. Scanning a small personal library
reads metadata records, never audiobook data. There is no second catalog or
database whose commit must be coordinated with source-file publication.

The original specification proposed SwiftData before storage was implemented.
Atomic records are the implementation choice for this first version: they keep
the recoverable commit boundary explicit and reuse the existing native file and
alignment validation code. SwiftData can replace the repository later if querying
or library size warrants it. This is not an owner preference or evidence of a
SwiftData limitation. No dependency is added by this choice.

## Persistence and recovery contract

- The library is under app-owned Application Support, separate from disposable
  Caches and the development sample directories. Originals and a complete record
  become visible together only after an import commits.
- A record preserves display/source metadata, source fingerprints, job state and
  a complete reading/listening snapshot. Snapshot locations are original source
  anchors/locators and raw audio time, never pagination or proportional matching.
- Record updates check revision and publish atomically; stale callbacks cannot
  overwrite newer snapshots. Loading persisted jobs does not run them.
  Recovery covers process termination/relaunch; writes do not explicitly flush
  file/directory storage and do not claim a power-loss durability guarantee.
- A replacement map is staged as a new immutable generation. The committed record
  points at it only after complete validation/writing succeeds. A failure before
  that pointer switch leaves the old committed map available.
- Reuse requires matching actual source bytes/fingerprints, recorded provenance,
  artifact size/digest and existing `AlignmentMap.decode` validation against the
  current source index and supported pipeline. Storage metadata alone cannot
  certify source correspondence or alignment accuracy.
- Startup recovery removes only managed orphan staging/unreferenced generations;
  unsupported/corrupt records and their source files remain preserved and surface
  structured issues. Schema1 is the first supported format. A future unsupported
  schema is rejected, not guessed, rewritten or silently deleted.
- Managed paths use UUIDs/fixed relative filenames and reject symlink/traversal
  escapes. Small records and map reads are bounded; audio fingerprints stream.

## File protection and backup

Essential records, imported sources and committed alignment remain persistent
and eligible for OS backup. Regenerable scratch/work and uncommitted import
staging are excluded. Required resource policies are applied before publishing
staged data; Foundation notes that file operations can reset backup attributes.
The iOS policy permits file access after the first unlock following boot,
including subsequent screen locks. This policy does not itself establish
background playback, before-first-unlock access or physical lock-screen behavior.

OS-managed backups are separate from app-level uploads: the app adds no account,
upload, analytics or cross-device sync service. App deletion cannot promise to
erase data already held in an OS backup.

Apple references checked during implementation planning:
[atomic writes](https://developer.apple.com/documentation/foundation/nsdata/writingoptions/atomic),
[backup exclusion](https://developer.apple.com/documentation/foundation/optimizing-your-app-s-data-for-icloud-backup),
[first-unlock protection](https://developer.apple.com/documentation/foundation/fileprotectiontype/completeuntilfirstuserauthentication).

The file layout, concrete public API and verification evidence are recorded in
the T05 report. Physical file-protection/backup attributes pass checks; actual
locked playback and OS backup contents remain separate acceptance work.
