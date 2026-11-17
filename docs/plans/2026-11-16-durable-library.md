# Durable local library implementation plan

> **For agentic workers:** Use subagent-driven-development for T05 and obtain an independent read-only exact-change review before its separate commit. The owner approved continuous experimental app development after D04; do not request another planning handoff.

**Goal:** Persist imported source files, small book/job/session records and
validated alignment artifacts independently of disposable caches.

**Architecture:** One actor-owned `LibraryRepository` serializes an app-owned
directory containing one versioned atomic Codable record per pair, separate
original media and immutable versioned artifacts. Directory scanning reads only
small records. No second catalog/database, job runner, UI or new dependency.
This implementation choice replaces the initial unvalidated SwiftData candidate
behind the same small repository boundary.

**Tech stack:** Swift6, Foundation/CryptoKit, existing BookSyncCore/Alignment;
iOS26+/macOS15+. No dependency changes. **Spec:** [SPEC.md](../../SPEC.md),
R01/R02/R06/R08 and the approved experimental workflow.

## Choice and constraints

SwiftData remains a possible later replacement if library querying warrants it.
For the initial personal library, individual atomic records keep the metadata
transaction and recovery boundary explicit without a database/file transaction.
This is an implementation decision, not an owner preference or measured database
limitation. Preserve full accuracy/privacy/device acceptance requirements.

- Root owns this plan, SPEC/TASKS/README and storage decision/report documents.
  Worker owns `BookSync/Storage/`, `BookSyncTests/Storage/`, Package.swift and
  necessary Xcode product/test references. Preserve all other edits.
- Use default root `Application Support/BookSyncLibrary`; only caller-supplied
  test roots differ. A single repository actor owns a root within the process.
- Record media format, byte sizes and SHA256, source/map/pipeline versions,
  display metadata, job checkpoint state and the complete progress snapshot.
  Page numbers and duration ratios are never synchronization locations.
- Keep essential records, originals and committed alignment persistent/backed up;
  exclude import staging, scratch and regenerable work from backup. Document OS
  backup separately from app uploads. Apply iOS protection allowing access after
  first device unlock, including later lock; locked playback remains T14 work.
- Verify Foundation API requirements in installed SDK/official docs. `.atomic`
  writes publish a complete auxiliary file; backup attributes can reset on saves.
  Apply required policies to staged data before the publication boundary so a
  failed policy update cannot report failure after a successful visible commit.
- Bound metadata reads (1MiB) and artifact reads (64MiB). Use streaming existing
  `FileFingerprint.sha256` for media and reject symlinks/path traversal throughout
  managed descendants. Use UUIDs/fixed filenames rather than user paths.
- No private media/logging in tests, no retries/backend/controller framework,
  no production UI, transcription or progress-reducer changes in this task.

## T05 — Durable library and artifact storage

**Files:** create small files under `BookSync/Storage/` for Codable records,
repository and file policy as needed; focused tests under `BookSyncTests/Storage/`.
Expose a `BookSyncStorage` package product/target depending on existing
BookSyncCore/Alignment. Link it in the app and compile the same focused tests in
the hosted test target where useful. Root adds `docs/decisions/storage.md` and
`docs/reports/t05-durable-library.md`.

### Stored contract

- A pair has a UUID, title/optional author, format/duration, relative fixed source
  filenames, byte sizes/digests, created/updated dates and a record revision.
- A session preserves authority/mode, raw reader locator data/source anchor, raw
  audio time, last trusted/canonical sentence, pending resume time and event
  revision together. This is a stored snapshot, not a new synchronization engine.
- A job preserves status/stage, pipeline/provider/checkpoint identity, completed/
  total windows, elapsed work and a bounded structured error code. Merely loading
  a job never starts or resumes processing.
- An optional committed-map reference binds an immutable artifact generation,
  byte count/digest, `AlignmentProvenance` and format/pipeline compatibility.
  Existing `AlignmentMap.decode` performs the actual semantic/version validation.
- All decoded records validate schema and field bounds before use. Version1 is
  the initial supported schema; unknown future/corrupt records stay preserved and
  surface a structured issue. Do not invent legacy migrations or delete sources.

### Repository operations

The worker defines exact public signatures once in its report for T06/T07/T08;
the following operations are required rather than a speculative UI-facing API:

```swift
let repository = try LibraryRepository(root: appOwnedRoot)
// Create UUID import staging and return fixed app-owned book/audio URLs.
// T06 copies/validates media there; repository verifies size/digests at commit.
// Commit sources plus complete record by moving the finished staging directory
// into the visible Books directory only after all validation/policies succeed.
// Read/list bounded records and return book-scoped structured issues separately.
// Update job/session/metadata atomically with expected record revision.
// Publish a verified immutable map generation, then atomically switch its record
// pointer; preserve the old valid generation if writing the new pointer fails.
// Reuse maps only after actual source fingerprints, provenance, digest/size and
// existing AlignmentMap semantic/version checks pass against the current index.
// On startup, remove only owned orphan staging/unreferenced artifact generations;
// preserve corrupt/unsupported book directories and essential source files.
```

- [x] Write focused behavior tests first for reopen/persisted session+job state,
  completed import visibility, cancellation/failure before commit, optimistic
  record revisions, map replacement failure preserving a prior valid map, source
  mutation, incompatible versions, missing/corrupt records/artifacts, orphan
  staging recovery and managed-path/symlink escape rejection. Use tiny generated
  source bytes and existing generated alignment fixtures; container validation
  belongs to T06. Verify meaningful backup/protection policy where supported.
- [x] Implement the smallest repository/files/models meeting those behaviors.
  Inject failure at a narrow internal write/commit point if needed; do not build
  a mock filesystem. A commit checks cancellation before its atomic publication
  boundary; after success it returns success rather than a misleading cancellation.
  Stale metadata writes must not overwrite newer job/session changes.
- [x] Run focused storage tests, then the full SwiftPM suite using README cache
  arguments. Build the iOS app/hosted bundle and run focused hosted storage checks.
  Do not repeat D04/private-media experiments or claim phone lock behavior from
  filesystem unit tests. Record platform/check counts accurately.
- [x] Publish the concrete schema/API and policy in the decision/report; update
  task status only after acceptance passes. Review all code/tests/config/docs,
  fix material findings and obtain follow-up review, then commit T05 separately.

## Next consumers

T06 adds the actual system Files picker/review/copy UI and validated import using
this repository. T07 connects existing foreground processing/checkpoints to
resumable persisted jobs. T08 presents the usable library/status/details flow.
Full long-book preparation follows that recovery-capable workflow; experimental
alignment status and explicit gaps remain throughout.
