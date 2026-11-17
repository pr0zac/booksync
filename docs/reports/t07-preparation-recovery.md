# T07 foreground preparation and recovery

Status: implementation and short-public-sample physical acceptance complete.
Native speech, durable recovery, foreground interruption and normal-route live
progress pass on iPhone15Pro/iOS27.2.1. The owner confirms fresh elapsed resets
and terminal Completed presentation. Independent exact implementation/fix reviews
find no remaining material defect; final evidence/status review precedes the
separate T07 commit. Accepted T06A baseline5b6d652 is included. Full long-book
preparation and synchronization accuracy acceptance remain separate.

## Delivered behavior

An imported pair has explicit Start/Resume/Pause/Cancel controls and minimal
status/details integration. One foreground preparation owner uses the existing
native source indexer, compact matching projection, Apple speech provider,
checkpoint store and unchanged alignment pipeline. Startup recovers persisted
active jobs as interrupted without auto-starting. Results remain Experimental
alignment, with explicit ready/readyWithGaps/needsAttention outcomes.

`BookSyncPreparation.PreparationCoordinator` is a platform-neutral actor with
`start(id)`, `wait()`, `pause(reason:)`, `cancel(id)`, `delete(id)` and
`recoverInterrupted()`. Native extraction/assets/resources and stage-fault test
boundaries are injected through small closures/provider interfaces. One repository
instance per root remains required. Its in-process claim protects the active pair;
coordinator deletion holds that claim through cancellation/join and deletion,
while direct deletion of the claimed pair rejects.

`PreparationIdentity` binds both source hashes, duration, provider and source-index
signatures, alignment version, and production300s/5s windows. Actual source bytes
are rehashed through bounded reads before processing and again at publication.
`Books/<id>/Processing` in Application Support is backup-excluded and removed with
the pair. Source/alignment artifacts have atomic checksummed envelopes; payloads
are limited to64MiB with90MiB envelope reads. Transcript windows use the existing
atomic store and recovery. Corrupt owned payloads are quarantined; stale scratch
is cleared at reopen. Cached alignment binds compact-source bytes and every
finalized window fingerprint, so regenerating a window invalidates it.

Repository job-only updates preserve fresh independent session/map state and use
optional expected-job CAS to reject stale progress. Extended map publication
checks actual sources, provenance and index before atomically publishing both the
map reference and terminal job in one record. Existing callers remain compatible.
A publication failure preserves the prior map/job. Start over clears processing
outputs while retaining sources, progress and a published map.

`PreparationModel` supplies live Apple speech with assets preflight and no
automatic download. The UI offers an explicit model-download action, stage,
original-audio progress, elapsed, controls and opt-in keep-awake. Backgrounding,
serious thermal pressure and low-space resource checks interrupt safely. Existing
provider cancellation/thermal handling remains in use; idle-timer state is
restored on exit. Raw errors, source text, transcripts and paths are not presented.
No microphone, backend, dependency or matching/accuracy change is added.

## Verification so far

The initial candidate passed220 native tests. After the first independent review
and lifecycle fixes, the full native suite passes225 test functions across nine
executables with zero compiler warnings/errors. The final command uses current
cache flags and no deprecated `--skip-update`:

```sh
env CLANG_MODULE_CACHE_PATH=/private/tmp/booksync-t07-r1-cache/clang-cache \
  SWIFTPM_MODULECACHE_OVERRIDE=/private/tmp/booksync-t07-r1-cache/swift-cache \
  swift test --disable-sandbox --scratch-path /private/tmp/booksync-d05-build \
  --cache-path /private/tmp/booksync-t07-r1-cache/cache \
  --config-path /private/tmp/booksync-t07-r1-cache/config \
  --security-path /private/tmp/booksync-t07-r1-cache/security \
  --manifest-cache local --disable-xctest
```

Final log: `/private/tmp/booksync-t07-r1-readme-final.log`. The earlier initial
run's deprecated-flag warning is historical, not a current compiler warning.

Hosted iPhone18Pro simulator/iOS27.2 selected suites pass38 tests/43 parameter
executions, zero failures/skips/runtime/compiler warnings/errors.
`/private/tmp/booksync-t07-r1-hosted-final.xcresult` and its log record the actual
selection/counts; root reads both summary and build results:

```sh
xcodebuild -project BookSync.xcodeproj -scheme BookSync -configuration Debug \
  -destination 'platform=iOS Simulator,id=4218EBC6-856E-448B-865D-58BC8EA81360' \
  -derivedDataPath /private/tmp/booksync-t07-derived \
  -clonedSourcePackagesDirPath /Users/zac/Development/booksync/.build/SourcePackages \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO \
  -resultBundlePath /private/tmp/booksync-t07-r1-hosted-final.xcresult \
  -only-testing:BookSyncTests/PreparationCoordinatorTests \
  -only-testing:BookSyncTests/PreparationIdentityTests \
  -only-testing:BookSyncTests/LibraryRepositoryTests \
  -only-testing:BookSyncTests/PreparationModelTests test
```

Coverage includes per-stage faults/reopen, completed-window reuse, missing-window
alignment invalidation, pause/cancel/join and stale callbacks, one-job ownership,
source/identity changes, resource interruption, old map/session preservation,
atomic map/job publication, active deletion and completed-checkpoint cleanup.
These tests use generated sources with fake speech/resource/fault boundaries;
they verify orchestration, not real ASR, thermals or complete OS crash behavior.
The early missing-member compilation failure is distinguished from subsequent
behavioral REDs. Some later coverage was added after implementation and is not
claimed as behavioral RED.

Generic iOS Debug builds with `CODE_SIGNING_ALLOWED=NO` succeed. The configured
signed attempt fails because this worktree lacks a development team; this is not
a device/runtime failure. The unsigned log
`/private/tmp/booksync-t07-r1-ios-final.log` has the Xcode App Intents
metadata-skipped diagnostic because the app has no AppIntents dependency.
No signed installation or phone result is established by that unsigned run;
the later root-verified signed integration build is recorded below.

## First independent review and fixes

The exact initial candidate received three material lifecycle findings. Root
checked their control flow and the original worker added deterministic behavioral
regressions before fixing them:

- Pending startup is registered before its first suspension. Pause joins/stops
  startup, including a worker installed before Start returns; stopped Start throws
  cancellation so the model cannot reactivate keep-awake after foreground loss.
- A shared stopping operation joins repeated Pause and escalates to Cancel/Delete;
  ownership survives join/cleanup and secondary actions cannot report premature
  success while the worker remains blocked.
- Model cleanup is tied to the correct book/generation. A rejected Cancel on B
  preserves A's monitor and idle state; stopping A restores its previous timer.

A generated nonempty15-word transcript now exercises failed-window recovery into
readyWithGaps through the real alignment pipeline. Original100–114.5s timed spans
have no duplicate starts, and the completed first envelope remains byte-identical.
This is synthetic timing plumbing, not measured ASR or alignment accuracy.
Live elapsed now advances without persistence writes, and the DEBUG inspection
sheet uses the refreshed record. The final hosted model test checks the real
UIApplication idle flag with a fake speech/resource boundary.

Focused files: PreparationCoordinatorTests.swift and
PreparationHosted/PreparationModelTests.swift. Saved REDs and covering commands
are recorded in the ignored worker handoff; an initial unused test hook caused a
waiting run that was interrupted and is not claimed as behavioral RED. New
nonempty-timing coverage passed on its first run and is not claimed as RED.
Independent follow-up confirms all three material findings addressed, with no
new material defect in the fix delta. Nonblocking test-ordering cleanup remains:
some concurrency tests use50ms sleeps; explicit acknowledgements would improve
heavily loaded runner reliability. The static fixes and current checks are
approved for integration/device verification, not task completion.

## Generated-only UI check and cleanup

Root actually viewed `/private/tmp/booksync-t07-preparation-generated.png`:
initial light/default-size screen shows the experimental notice, status/stage,
elapsed, keep-awake off and Start. It is readable, without claiming running-state
interaction, dark/Dynamic Type/VoiceOver acceptance or real speech.

The DEBUG `--preparation-review-fixture` route reads only explicit generated
SourceMapping3 EPUB/AudioPulses MP3 copies named `booksync-ui-fixture.epub` and
`booksync-ui-fixture.mp3` in Simulator Documents. The worker removes those copies
and only the owned generated pair after byte-comparing it with fixture originals,
then verifies an empty Books directory and normal no-argument launch. The restored
image is `/private/tmp/booksync-t07-library-restored.png`. No private publication
is rendered, copied into fixtures or captured in screenshots.

## Limits and later acceptance

Code/tests/project/package/docs receive independent exact-change review before
commit, and material fixes receive affected reruns and follow-up review. Actual
short-sample speech, termination/reopen/resume and foreground interruption are
recorded below. Installed speech assets work without a download. Actual missing-
model download, locked/background processing, battery/thermals, real low-space
failure, long-book memory fit, complete47-hour processing, alignment accuracy,
accessibility and visible synchronization latency are not established here.

## Reviewed integration and prepared device handoff

The accepted T06A MPEG-4/M4B import fix5b6d652 is fast-forwarded into this
candidate's base. At that integration stage, all11 reviewed T07 code/test/config
files remained byte-identical; the later display fix changes two of those files.
README/TASKS preserve both branches' evidence. The combined iPhone18Pro/iOS27.2
simulator run passes48 tests/57 parameter executions, zero failures/skips/runtime
or compiler warnings/errors. It covers preparation coordinator/identity/model,
storage, ordinary imports and the new native MPEG-4 variants together. Evidence:
main `LocalReports/T07-Preparation/Combined-Simulator-1.xcresult` and
`combined-simulator-metrics.json`. The pure code is unchanged from the verified
225-test run, so that identical suite is not repeated solely for integration.

Root resolves the existing owner team from the already signed app and supplies
it only as a CLI override. The integrated generic-iOS Debug build and strict
signature verification pass, without account/project/machine-wide changes. The
held app is `DerivedData/D03-Phone/Build/Products/Debug-iphoneos/BookSync.app` in
main; `signed-integrated-ios-build.log` records the build. This is not a device
installation or runtime proof. No phone polling is performed while disconnected.

A public12-minute speech sample is prepared under ignored main
`LocalReports/T07-Preparation/PhoneSample/`, with source credits/fingerprints in
its manifest. It uses the frozen public Alice EPUB plus a separate720-second
MP3 excerpt beginning at60 seconds of the full source; original evaluation media
and labels are unchanged. It is a short functional preparation/recovery sample,
not an unabridged product/accuracy proof. Three production windows allow a forced
process stop after a completed window, then resume and byte-compare that prefix.
No full47-hour job is started.

The original device handoff called for installation, explicit short-sample Start,
forced termination after saved progress, reopen/resume, lifecycle checks and the
current Genefather Files retry. The following section records the later results.
The presentation follow-ups are completed below. Final evidence/status review
precedes the task commit.


## Physical checks, 2026-11-17

The connected iPhone15Pro runs iOS27.2.1 build24B156. The signed integrated app
passes all48 selected generated test functions/57 parameter executions, zero
failures, skips, compiler errors/warnings or runtime warnings. These are the same
six suites as the combined simulator selection: coordinator, identity, model,
repository, ordinary import and MPEG-4 import. Result bundle and numeric summary:
main `LocalReports/T07-Preparation/Phone-Generated-1.xcresult` and
`phone-generated-metrics.json`. These generated tests alone do not establish ASR.

The separate real-speech run uses the public Alice720.072-second excerpt and
unchanged public EPUB. The owner explicitly starts with keep-awake enabled;
three production windows use owned intervals0–300,300–600 and600–720.072seconds.
After a completed first checkpoint, root sends SIGKILL only to BookSync and
normally relaunches it. Startup exposes interrupted/transcribing1of3 without
auto-resuming; the first finalized envelope is byte-identical. Owner Resume
reaches readyWithGaps3of3, and the same envelope remains byte-identical after
completion. `phone-first-checkpoint-recovery.json` records this check. Additional
windows could finish between observation and termination; this does not claim
that exactly one checkpoint existed at process death.

A fresh Start over followed immediately by Home pauses at extractingBookText
with reason background. The previous published map reference remains unchanged.
Owner Resume then completes3of3, readyWithGaps. Final published-map bytes match
the atomically saved reference/fingerprint and provenance; source fingerprints
and independent session are preserved. All copied public stage/window envelopes
have valid payload checksums. The map has80 timed sentences/132 spans,104 explicit
audio gaps and1,810 unmatched sentences from the full1,890-sentence EPUB. This is
expected partial-book diagnostic input, not measured alignment accuracy. Starts
are strictly increasing, spans are nonoverlapping and remain within audio bounds.
Evidence: `phone-paused-background-record.json` and
`phone-public-completion-metrics.json` in the same ignored report directory.
Persisted elapsed28.20seconds includes the interrupted and fresh work; per-window
ASR/decode values are retained in the numeric report. No long-book throughput,
thermal, battery or memory-fit conclusion follows from this short sample.

The owner reports that the normal Library→Alice→Preparation screen freezes at
300of720seconds and elapsed20 even though the persisted record is readyWithGaps,
3of3, elapsed28.20. This is a real acceptance failure in the presentation path;
backend completion alone does not close it. The original implementer adds a
behavioral regression and narrow fix, and independent follow-up review plus
focused simulator/device checks pass as recorded below. The owner subsequently
confirms the normal-route physical screen check. No private screen
capture or transcript output is used. The temporary public pair and two explicit
Documents fixture copies remain owned diagnostic data; existing owner imports
are preserved. Real low-storage/thermal pressure and full accessibility checks
remain later acceptance work; generated fault/idle tests are distinguished above.


The owner also imports the current Genefather pair through Files successfully.
Its stored source fingerprints match both supplied Mac originals; status remains
notPrepared with no map. This closes the T06A phone/provider retry, without any
private ASR job. The existing owner pair and public sample remain in the library.
See [the compatibility report](t06a-genefather-compatibility.md) and ignored
`phone-genefather-import-metrics.json` for numeric evidence.


## Physical-review display fix

The normal navigation route supplied a value snapshot of `LibraryRecord` to
`PreparationView`. Its polling loop refreshed the library model, but the pushed
destination kept rendering its original record. A generated hosted rendering
regression reproduces the exact symptom: the repository/library reaches
readyWithGaps3of3/28seconds while the displayed view remains Preparing,
300of720/20seconds and Pause. Four visible-state assertions fail in
`/private/tmp/booksync-t07-ui-behavior-red.log`. An earlier empty-accessibility-tree
attempt was a test-host limitation, not a behavioral RED.

The narrow fix retains the stable book ID and refreshes the destination's own
state from the repository, accepting only its ID and nonolder revisions. Polling
and completed actions update that state. The same generated view now renders
Ready with gaps,720of720,28seconds and removes Pause. Vision OCR reads only an
in-memory rendering of the generated test view; no private library/phone screen
is captured. The focused simulator run passes2 functions in2 suites with zero
failures/skips/build warnings/errors: `/private/tmp/booksync-t07-ui-focused-final.xcresult`.
The same2 affected tests pass on the iPhone15Pro/iOS27.2.1, zero failures/skips/
build warnings/errors; the rebuilt app passes strict signature verification and
is installed/launched normally. Evidence: main
`LocalReports/T07-Preparation/Phone-UIFix-1.xcresult` and
`phone-ui-fix-metrics.json`. These cover the rendered display regression and the
existing active-job/idle-timer model regression. Unchanged pure/native and other
hosted checks are not repeated for this view-only fix.

Independent follow-up approves the exact code/test delta with no material
finding. Its documentation corrections are applied before final status review.
The rendered test uses fixed waits; bounded polling could improve slow-runner
reliability later, a recorded nonblocking limitation. The owner subsequently confirms actual normal-navigation updates and completion;
the elapsed/stage follow-ups are recorded below.


The owner confirms the updated normal Library→Alice→Preparation Start-over run
advances and finishes correctly. Root observes a new map generation with3of3,
readyWithGaps, elapsed42.01seconds. The display defect is closed by that actual
navigation check, not only the generated rendering test. The owner identifies
two remaining details: Start over retains elapsed from the prior preparation,
and the completed screen still labels its last internal stage Validating.
A narrow follow-up will reset elapsed for a fresh job while preserving Resume's
accumulated time, and present Completed for terminal preparation outcomes.
Those follow-up regressions, verification and exact review pass as recorded
below.


The elapsed follow-up has a seeded behavioral RED: a35-second previous job still
starts at35 after Start over, while a compatible checkpoint resume correctly
retains35. The regression also preserves prior map, session and source references.
Fresh/notPrepared/cancelled or checkpoint-free starts now reset elapsed; compatible
resumes keep it. All18 affected coordinator tests pass in
`/private/tmp/booksync-t07-elapsed-final.log`.

The terminal-label regression fails while the generated completed screen says
Validating. A derived presentation label now shows Completed for ready,
readyWithGaps and needsAttention, without changing the stored last-stage value
or the validation/publication pipeline. Both affected hosted tests pass in
`/private/tmp/booksync-t07-stage-verified.xcresult` and its log. One intervening
Swift compile required an explicit return-switch; the corrected build/test run
is the passing evidence, not the compile failure. Exact follow-up review approves
both changes with no material findings. No broad unchanged suite is rerun.


## Final phone confirmation and task closure

The final affected device run passes20 functions across coordinator, rendered
navigation and model suites: zero failures/skips/compiler/build/runtime warnings
or errors. Evidence: main `LocalReports/T07-Preparation/Phone-FinalFix-1.xcresult`,
`phone-final-fix-metrics.json` and log. The corrected app is signed, strictly
verified, installed and launched normally. No private pair is prepared.

The owner confirms both final details: Stage shows Completed, and Start over
begins near zero elapsed before finishing with Completed again. The stored job
ends readyWithGaps3of3 with13.82seconds elapsed and a new map generation; its
independent session remains unchanged. An observation script first attaches after
window1 at5.83seconds, so its initial under-five-second timing assertion was an
invalid observer assumption, not a product failure or evidence of the initial
on-screen value. The owner confirms that initial value, while seeded native and
physical hosted tests establish the reset-versus-resume behavior. Numeric record
inspection is retained in `phone-final-owner-metrics.json`.

T07 deliverables and focused acceptance checks are complete. The task record and
plan close in the reviewed task commit. The short public diagnostic pair/copies
remain available for subsequent UI work; the owner's original files and existing
imports are preserved. Long-book preparation, full reader/player/library UI and
accuracy/accessibility acceptance continue as separately tracked tasks.
