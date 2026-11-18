# T11 shared reading/listening progress

Status: The shared reader/player implementation and review corrections are in
the T11 worktree. The signed candidate passes the focused iPhone suite, the final
switching UI test and the owner matched-time check. Final integration review
precedes the task commit.
Baseline is accepted T10 commit d73ac10. Scope and acceptance are SPEC R06/R08
and TASKS T11. [Plan](../plans/2026-11-17-progress-coordinator.md) defines one pure
state reducer, one native book owner and one ordered writer.

T10 is complete with owner-confirmed audible foreground controls. T11 connects
those controls to reading; T12 still owns continuous live highlighting/follow.
Full alignment accuracy remains unaccepted and T04Q research remains parked.
No private media, transcripts or reading records are included in this report.

## Task1 durable progress and storage

Root verifies the exact7-file candidate, retains/directly reads actual RED/GREEN
logs under ignored LocalReports/T11-Progress/Task1, and obtains independent
specification/quality approval after one consolidated correction. Initial checks
passed47 functions/56 cases but review found4 gaps: failed-seek blind Play,
stale published-map writes, exhausted-revision stale Play, and contradictory
established listening restore. Six regression tests reproduce all4 with26 issues
before correction. Corrected focused run passes25 progress +28 macOS storage
functions/63 expanded cases, including all12 D02 tests, without failures/build
warnings. Both whitespace checks pass. Native/iOS protection/device checks are
not established by this phase.

Pure state now round-trips actual paused time, backward progress and retryable
unconfirmed targets without old callback/Play intent. Strict durable restore
validates canonical against actual time; a separate effect-free raw-position
initializer seeds explicit first adoption. One optional three-field storage
metadata value retains map generation, intent revision and pending target. The
actor checks current published generation with session/record CAS on changed
synchronized writes, while historical reads/job-only updates/independent clearing
remain supported. Intent revision and storage CAS have distinct meanings.

Accepted7-file patch SHA-256:
`72f3bf00c802c397eba359031d51a2e8cb770aeb99ce55f99360a791c7bdb711`.
Independent follow-up verifies all7 fingerprints, complete patch/fix delta and
report; all4 findings resolved, no material residual. No subtask commit: all
T11 code/tests/config/docs will be reviewed together before the single task commit.

## Native preflight

Pinned Readium3.11.1 and installed27.2 APIs are checked in source. One existing
model owns both formats and the ordered writer. Reuse a reader leaf instead of
copying controls/lifecycle. A verified move invalidates old resume immediately;
a mere drag start does not. Listen joins the accepted capture with an intent
fence; Read pauses hardware and joins confirmed actual seek time, with no desired
target invention. Keep the reader mounted with stable identity while hidden in
full Player, and avoid hidden playback-tick rendering. Shared use requires ready/
readyWithGaps and a compatible published map without integrity issues; old timing
during retry remains independent. Explicit entry Listen differs from effect-free
cold restoration. Synthetic generated fixture maps establish control flow only.
No native code/build/device result is claimed at this checkpoint.

## Initial native UI regression

Root retains and directly reads `LocalReports/T11-Progress/Initial-UI-RED.xcresult`.
One generated-only UI case reaches the prepared test book and fails specifically:
“A prepared reader must offer a switch to the mapped audiobook.” There are zero
skips/runtime/build warnings/errors. It runs on iPhone18 Pro/iOS27.2 simulator
build24B8117; this is an actual missing-control RED, not compilation/setup failure
or a zero-selected filter. Only the guarded DEBUG generated seeder and UI test
are registered at that point. Native shared-session implementation follows; no
native GREEN/device/T11 completion is claimed by this regression.

## Preliminary native progress

The first native generated-media run passes3 hosted functions, and the switching
UI case passes on the same simulator. Root retains/directly reads both bundles
under `LocalReports/T11-Progress/Preliminary/`. Native-1 has1 compiler warning for
a redundant test requirement,0 runtime warnings/failures/skips/errors; Switch-2
has0 warnings/failures/skips/errors. These are provisional runs: source and
coverage continue to change, so neither is accepted as the final frozen proof.
All8 native/hosted/UI paths are registered and project syntax/ownership checks
pass. A reference-token typo caught during configuration is corrected before
native tests; it is not a product failure or a behavioral RED. The accepted
7-file pure/storage contract remains unchanged.

Additional native cases exercise pending read capture/stop, map replacement,
malformed same-generation restoration and an interruption between explicit reset
and re-adoption. Final UI will retain generated-only captures for the position
choice, compact/full presentation and unavailable switch. Final tests, review,
signing/device/owner acceptance and the T11 commit remain pending.

## Frozen native candidate and visual check

The shared-mode gap alert uses local presentation state and an explicit Stay here
button. The expanded switching flow repeats the previously failing gap/reset/
back sequence, checks real cross-chapter relaunch and larger-text restoration,
and passes1/1 without runtime/build warnings, failures or skips. Root retains
and directly reads `Candidate1/Final-Switch.xcresult`, exports5 generated captures
and views first adoption, larger Reader+compact, full Player and unmatched choices.
Controls and message text are visible/readable; the Stay action is present. These
captures contain only generated source/audio metadata. Continuous live sentence
highlighting/following remains T12.

The native implementation freezes13 source/test files; the accepted7 core files
remain unchanged. With root's project configuration the code/config freeze has21
files. Final hosted run is still completing with the exact public-Alice EPUB
staged. The preceding full UI run passes all3 unchanged independent cases; its
shared-case failure and warning are retained separately from the corrected case.
Code review can inspect this frozen candidate while the last hosted evidence
completes. No signed T11 build, physical test, owner result, cleanup or task commit
is claimed at this checkpoint; parent T11 remains unchecked.

## C1 complete hosted result and native review

Root retains/directly reads `Candidate1/Final-Hosted.xcresult`:52 functions/68
expanded invocations pass,1 reader reflow function fails,1 optional mapped-public
skip,0 runtime/build warnings/errors. The actual public-Alice reader case and
all new shared-session cases pass. The grouped result is **failed**. The failing
rapid1.4→1.8 appearance request reports22.4px versus required>24px after a bounded
apply timeout/rollback. Root also retains/directly reads the unchanged isolated
`Reflow-Retry.xcresult`:1/1 passes without warnings/skips. This retry does not
retroactively make the grouped run green. The correction must rerun affected
checks and investigate if this failure recurs; no assertion/timeout is relaxed.

Independent full26-file review verifies patch
`30d9f5e854705d14f0edbaa94d1e95d365b07e901a3575d99ce791163ff86c06`
and all21 source/config hashes, then requires6 corrections: stale reader capture
after audio intent; Details Listen surviving a newer stop during open; gap Play/
EOF replay; layout promoting an unresolved saved source; gap first-use timestamp;
and stale raw/display metadata when mapped navigation has no usable locator.
One consolidated correction is assigned to the original native worker. Accepted
Core/Storage7 remain unchanged. README now contains the exact generated staging,
DEBUG flag and hosted/UI filters requested by review. No T11 completion follows.

## Candidate 2 follow-up and verification

Independent follow-up matched the exact full patch
`826eb80fc7d9aa768e6154a92c41cbbf456b7d49fc70433f1adb6a93a5e36ba3`
and all 26 files. The review confirmed the six corrections by source inspection.
It also found two related defects during opening. A failed audio open could
leave the Reader interactive without an attached writer. First-use adoption
could appear before opening finished. Both require a follow-up code correction.

The simulator audio device remained unreliable after an ordinary shutdown and
boot. The four generated entry IDs and their eight source hashes matched before
and after, as did the six fixture inputs. The C1 tests reproduced the gap Play,
end-of-book replay, and orphan position defects. Four other regression methods
stopped at the audio setup assertion. The C2 focused result reports 9 passed
functions across 11 invocations, 5 failures, zero skips and zero runtime
warnings. Four failures stopped at the audio setup assertion. The playback
clock case failed to observe sufficient advancement. Delayed capture, EOF
replay, orphan recovery, first use date, and both locator arguments passed.
The aggregate is failed. Result bundles are retained under
`LocalReports/T11-Progress/Candidate2/`.

The C2 signed iPhone build and strict signature verified successfully with the
same 21 code/configuration fingerprints. The iPhone test waited at Xcode's
unlock prompt and was interrupted before tests ran after the readiness review.
The phone's existing three entries were counted before installation. Only a
folder-ID fingerprint was saved. The corrected candidate still needs phone
verification and owner acceptance.

## Candidate 3 readiness correction

A failed Listen open now keeps the error screen and removes the reader that had
no position writer. The independent Read fallback still saves positions. Shared
controls and first adoption wait for the book and writer to finish opening.
The generated missing-audio regression reproduced the Listen failure before the
fix. Both Listen and Read arguments pass afterward, with zero skips or runtime
warnings. The exact 26-file candidate passed the independent scoped follow-up.
The full review snapshot SHA-256 is
`e678d2d6dd863d2a036c48ad1b8ef1198b4405518e4b287036676d550ea90e65`.

The candidate passed signed `build-for-testing` and strict signature validation.
All 21 code/configuration fingerprints matched before and after the build, with
zero compiler warnings or errors. A focused device attempt stopped at Xcode's
unlock prompt before executing any test. Device and owner acceptance remain
pending. The signed build and test logs are in
`LocalReports/T11-Progress/Phone-Candidate3/`. The signed build is at
`DerivedData/T11-Phone/Build/Products/Debug-iphoneos/BookSync.app` in the main
checkout. After unlock, run the focused `BookSyncTests/ProgressCoordinatorTests`
against this signed build, install and launch for the prepared Alice switch
check, then verify the phone inventory and complete task tracking and review.

The final four-flow simulator UI attempt stalled during XCTest teardown after
the first independent swipe case. It was canceled. The partial result contains
zero passes and one canceled case. The isolated final switching run below
completed without depending on this grouped run.

## Focused iPhone verification after unlock

The signed candidate matched all 21 code/configuration fingerprints and passed
strict signature verification. `xcodebuild test-without-building` selected
`BookSyncTests/ProgressCoordinatorTests` on iPhone 15 Pro, iOS 27.2.1 build
24B156. It passed 15 test functions across 18 invocations in 61.4 seconds,
with zero failures, skips, or runtime warnings. The suite covers real native
switches, exact resume, newer user intent, gaps, EOF, layout, adoption and
recovery with generated temporary book pairs. This closes the physical hosted
check that had been blocked by the lock screen. The earlier simulator failures
remain separately recorded.

The phone had the same three entry folders after the run, verified by count
and a hash of their IDs. No library record contents were copied. Normal app
launch succeeded. The owner has been asked to confirm audible switching using
the installed prepared Alice sample. Result files are in
`LocalReports/T11-Progress/Phone-Candidate3/`.

## Final generated switching UI

On the same 21 checked code/configuration fingerprints, the isolated
`BookSyncUITests/ProgressSwitchingUITests` run passed in 117.0 seconds on the
iPhone 18 Pro simulator with iOS 27.2 build 24B8117. It exercised first adoption,
Read and Listen switches, exact resume, compact and full transport, changing
chapters, staying in a gap, and relaunching with larger text. There were zero
failures, skips, runtime warnings, build warnings, or build errors. This run
selected the T11 flow directly, so it bypassed the independent swipe case that
had stalled in teardown. The three independent UI flows passed on the earlier
candidate as recorded above.

Five generated screenshots and the exact result are in
`LocalReports/T11-Progress/Candidate3/`. The compact Player in Reader and the
larger-text reopened screen were inspected directly. The owner audible Alice
check remains separate from the generated controls and timing tests.

## Owner gap observation

During Alice playback, the owner tapped Read and received “Synchronization is
unavailable at this position.” Choosing Stay here left the player visible. This
is the intended cancellation behavior for an unavailable switch. The same
message can arise from an unmatched playback time or an unsuccessful attempt
to confirm or navigate to the source. The initial elapsed time and the currently
published map generation are unverified, so this observation does not establish
which condition occurred. Switching to a matched passage remains unverified.

The retained T07 public sample map matches the local EPUB and MP3 source
fingerprints. It contains a timed range at 20.52–46.14 seconds, so the owner was
asked to pause at about 0:33 and tap Read for a targeted check. The map is a
retained verification copy from an earlier preparation run. The app can have
a newer publication from Start over. No device book record or playback position
was accessed or copied for this check.

At the requested matched-time check, the owner reports that the previous alert
did not appear. Whether the Reader opened at the narration passage, playback
stayed paused, and Listen resumed at the same elapsed time are still to be
confirmed. This result alone does not identify the initial failure's cause.

## Owner matched-time check and completion evidence

After seeking to about 0:33 in Alice, the owner reported that the unavailable
alert was absent. The owner then confirmed the matched Read and Listen check.
Read opened the passage with audio paused, and Listen resumed at the paused
point without a page turn. The focused physical suite directly checks the exact
paused value, a new chapter's seek, a backward chapter change, and reopening at
an expected source with no autoplay. The simulator UI case exercises a real
relaunch and larger text. These generated checks cover navigation and reopening
without requiring the owner to repeat them on Alice. The initial unavailable
time is unknown. The owner check does not measure book-wide alignment accuracy,
continuous highlighting, or the latency of highlighting.

The signed code and configuration still match all 21 checked fingerprints.
The existing three phone folders match the pre-test count and fingerprint.
The test simulator's four generated pairs and six fixture copies were hashed
against their known sources and removed. The simulator library went from four
entries to zero, and normal launch worked. The cleanup summary is
`LocalReports/T11-Progress/Candidate3/Sim-Cleanup.json`.

The independent correction reviews resolved the material findings listed above.
The final reviewer receives the complete proposed patch, including tests,
configuration, and documentation. Its verdict and the local commit and
integration results are retained under `LocalReports/T11-Progress/FinalReview/`.
