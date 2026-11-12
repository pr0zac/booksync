# BookSync contributor instructions

## Project and authoritative documents

BookSync is a personal-use iPhone app that imports an EPUB and one MP3 or M4B
audiobook, prepares a local sentence-to-audio alignment, and keeps reading and
listening positions synchronized. Start by reading [SPEC.md](SPEC.md) and
[TASKS.md](TASKS.md). Implementation status and verification evidence belong in
TASKS.md and the per-task reports; this file defines continuing contributor rules.

- `SPEC.md` defines product behavior, scope, acceptance criteria, and assumptions.
- `TASKS.md` is the implementation backlog and completion record. Preserve task
  IDs and dependency order. Update it as work proceeds.
- If implementation evidence changes a design assumption, update both documents
  in the same change. Distinguish an owner's confirmed choice from a proposed
  default or a measured result.

## Scope and priorities

- Prioritize the alignment feasibility milestone before building a polished UI.
- Initial scope: personal use, iPhone, English, matching unabridged narration,
  DRM-free reflowable EPUB 2/3, and one MP3 or M4B per pair.
- Use sentence-level synchronization and live sentence highlighting. Do not
  expand into word highlighting, other languages, abridged editions, accounts,
  distribution, or cross-device synchronization without a scope change.
- Prefer on-device processing. A service-based alternative is acceptable in
  principle if testing shows it is needed; it is not part of the initial build.
  Never silently upload books, audio, transcripts, or reading history.
- Full preparation precedes synchronized use. Independent reading/listening may
  be used before preparation finishes.

## Architecture and implementation

- Follow the native Swift/SwiftUI direction in the spec. Keep EPUB rendering,
  audio playback, transcription, alignment, progress coordination, and storage
  behind separate, small interfaces. Keep platform work out of pure alignment
  and progress-reduction logic.
- Verify APIs and dependency requirements against the installed SDK and official
  documentation before implementation. Pin dependencies and record licenses.
  Treat the reported iPhone 15 Pro / iOS 27.2 test environment as owner-provided,
  not as evidence of an installed compatible SDK.
- Preserve the mapping between normalized alignment text and original EPUB text.
  Never use page numbers, rendered character offsets, or a single duration ratio
  as the source of truth for synchronization.
- Use one authority at a time for progress. Programmatic reader navigation must
  not feed back into playback seeks. Preserve backward navigation and replay.
- Return explicit unmatched/uncertain results rather than inventing precise
  timestamps or jumping across unmatched passages.
- Process long audio with bounded buffers and durable checkpoints. Support
  cancellation and recovery. Never load an entire decoded audiobook into memory.
- Respect iOS execution limits. Do not use background audio or silent playback
  to keep preparation alive. Background preparation is an optimization, not a
  prerequisite for correctness.

## File handling and privacy

- Import through the system file picker, copy into app-owned storage, release
  external access, and leave the original files unchanged.
- Keep private media and full transcripts out of Git, test fixtures, telemetry,
  crash breadcrumbs, and logs. Use generated or redistributable fixtures; keep
  personal acceptance-test media outside the repository.
- Keep Readium trace logging disabled for private publications: its JavaScript
  evaluation traces can include sentence text. Use structured result codes.
- Validate EPUB archive paths and extraction limits; prevent remote resource
  loads and publication scripts. Reject unsupported/protected media clearly.
- Keep file fingerprints and processing versions with derived artifacts. Do not
  reuse alignments across different files or incompatible pipeline versions.
- Deleting a pair must cancel its work and remove all app-owned artifacts without
  touching the user's original files. Explain OS backup behavior separately from
  app-level uploads; do not promise that device backups never contain app data.

## Verification and task tracking

- Start each task by reading its dependencies and acceptance criteria. Add focused
  tests for alignment, source mapping, synchronization authority, persistence,
  and failure recovery as those behaviors are implemented.
- Mark a task complete only when its deliverable and acceptance checks pass.
  Attach evidence: commands/results, device/OS where relevant, and a link to a
  report or concise verification note. Record blockers without checking the box.
- Distinguish simulator checks from physical-device results. Simulator success
  does not establish on-device transcription, thermals, battery cost, or locked
  screen behavior. Do not replace required device checks with mocks.
- At setup, document reproducible build/test commands in `README.md`. Until a
  project exists, do not claim `xcodebuild` or any app tests have passed.
- Before handing off a change, run the checks appropriate to it, review the diff,
  update task status, and report any checks that could not run.
- The owner authorizes continuing through tasks automatically when no input is
  needed and requires a separate detailed Git commit for each completed task.
  Include the task ID, delivered behavior, verification, and limitations in the
  commit message. Keep task-status changes in that task's commit. Do not claim a
  commit was made when Git access is denied; record the blocker.
- Before every commit, have an independent subagent review the exact proposed
  changes against the task and spec. Include code, tests, configuration, and
  documentation in scope. The review is read-only and must not create commits or
  delegate further. Resolve material findings, rerun affected checks, and obtain
  a follow-up review of fixes before committing. Record the review outcome with
  the task's verification evidence. Self-review alone does not satisfy this rule.
- Work on the requested task without undoing unrelated work. Do not add a backend
  or make machine-wide developer-tool changes as an incidental setup step.
