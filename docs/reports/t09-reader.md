# T09 standalone reader controls

Status: **T09 acceptance passed; prepared for its reviewed task commit.** Based
on accepted T08 commit `02a587b`. Final candidate5 passes independent source/fix
review, simulator and physical checks. Owner confirms Contents, appearance and
source restoration, plus the installed sentence highlight/saved-position cue.
No task commit or local integration is claimed before its Git command succeeds.
[Plan](../plans/2026-11-17-reader-controls.md), [task](../../TASKS.md),
[spec](../../SPEC.md) R03/R08/R09 and layout preservation in R06 govern scope.

## Intended behavior

Native Contents and Appearance sheets extend the current production reader.
Contents keeps hierarchy/fragments and validates local reading-order targets.
Text size and System/Light/Dark persist app-wide separately from book positions.
The initial100%,80–200%/10% defaults are implementation choices, not attributed
to the owner. A native Continue from this sentence action resolves the actual
selected DOM range to one indexed sentence, disambiguating repeated text.
Unresolved, stale or multi-sentence selection must leave progress unchanged.

Typography/theme/orientation preserve the logical source anchor without new
reading-progress events. User TOC jumps and explicit selection do save progress.
The existing source index, T08 writer/CAS and bounded close/open handoff remain
the basis; no second progress coordinator, page-number truth or global ratio.
T10/T11/T12 playback/sync/highlight work stays separate. No speech job is needed.

## Dependency/API checks

Readium stays pinned3.11.1. Official pinned docs are queried through Context7:
[preferences](https://github.com/readium/swift-toolkit/blob/3.11.1/docs/Guides/Navigator/Preferences.md),
[selection actions](https://github.com/readium/swift-toolkit/blob/3.11.1/docs/Guides/Navigator/Highlights.md),
[SwiftUI host](https://github.com/readium/swift-toolkit/blob/3.11.1/docs/Guides/Navigator/SwiftUI.md),
and [navigation](https://github.com/readium/swift-toolkit/blob/3.11.1/docs/Guides/Navigator/Navigator.md).
Installed pinned source and iOS27.2 SDK verify exact signatures and behavior.
No dependency/license/account change.

`submitPreferences` returns before async CSS applies; synchronous presentation
change is not completion. Observe actual resource CSS and stable geometry before
restoring the source. System resolves actual interface appearance to concrete
Readium light/dark. A native custom editing action needs a parent controller
responder; currentSelection quotes are insufficient to disambiguate DOM ranges.
Live selection must be validated when the user invokes the action.

Pinned raw-fragment navigation interpolates decoded fragment IDs in JavaScript.
The new TOC path must validate the spine resource and resolve a JSON-serialized
ID itself, verifying actual target visibility. Publication scripts/handlers are removed by SafePublicationHTML and the served
CSP blocks scripts and remote resources while app navigator scripts remain usable.
Readium builds its WebKit configuration internally; the accepted app has no
explicit allowsContentJavaScript override. The SDK header describes that API's
semantics but is not evidence the app configures it. T09 preserves the actual
sanitizer/CSP/resource boundary. The implementation will be tested at these
boundaries; documentation alone does not establish source preservation or safe
fragment handling.

## Verification plan and baseline

Use real Readium/WebKit/repository and generated/public fixtures. A separate new
generated fixture supplies nested/fragment TOC, repeated/inline sentences and
unsafe/missing targets without changing existing fixtures or archived annotations.
Meaningful behavioral RED must be distinguished from compilation/setup failure.

New and affected hosted tests exercise actual source/geometry, unchanged session
revision on reflow, selection atomicity, explicit-origin progress and close/stale
ordering. Real simulator UI covers controls, selection, rotation and reopen;
preserve the existing forward/backward swipe regression. Only one simulator
operator. Signed and physical checks, exact independent review and owner checks
precede task completion. Private covers/text/transcripts/media remain outside
Git/logs/captures and no private ASR is started.

Main checkout stays clean at02a587b while work uses managed02b9 on
`codex/reader-controls`. All20 T08 accepted files initially match its verified
fingerprints; its final15 physical functions/20 invocations and repeated real UI
passes establish the baseline. Unchanged pure modules do not need another full
229-function run solely for platform reader additions. New evidence and actual
counts will be recorded as implementation proceeds.


## Candidate verification and independent review

The first frozen18-file candidate is
`32cdfbe60f33bd75cc1859df4992e9a63593386bf9f3f7bf22de1e5ac5b02a16`.
Root verifies its13 implementation/configuration/fixture fingerprints. Its signed
generic iPhone build and strict signature pass with zero warning/error lines;
no installation follows because independent review requests changes.

Retained evidence in main ignored `LocalReports/T09-Reader/Candidate1/`:

| Bundle | Outcome |
| --- | --- |
| `FinalHosted.xcresult` |25 functions/32 invocations pass, zero failures, one unrelated optional legacy mapped-public experiment skipped. The required public Alice same-element regression runs and passes. |
| `FinalUI.xcresult` |Both real UI cases pass2/2: earlier forward/backward swipe/reopen plus new controls/native selection/rotation/reopen. |
| `UI6-BeforeFreeze.xcresult` |Earlier full controls flow passes1/1; this is pre-freeze evidence. |

All three report zero build/runtime warnings and build errors. Root exports and
views six generated screenshots: nested contents, native sentence menu, dark
settings, dark larger reader, landscape passage, and restored System appearance.
Their names are in `Candidate1/GeneratedScreens/manifest.json`; no private content
is captured. Earlier menu/rotation/screenshot failures are preserved by the
worker and are not counted as passes. The landscape oracle uses full-screen
capture because app-level screenshots were cropped during rotation. The native
menu passes with a real long press and action tap, without a fallback or app CSS
override. No new WebKit scripting flag is claimed.

The first independent exact review raises four material findings:

1. Accepted explicit chapter/selection work is not included in the bounded close
   join and can also be discarded by neutral layout before its save completes.
2. Outer DOM boundaries alone accept visible source-excluded inline text, and
   unrelated unresolved binary-search candidates can block a valid selection.
3. A proved chapter with no fully visible sentence loses its usable raw location;
   capture also needs the target's exact verified viewport.
4. Appearance settings can be stored/shown before they apply and cannot retry
   the same desired setting after timeout or supersession.

The correction adds synchronously registered explicit command tasks, source-
projection and DOM ordering checks, verified target/viewport capture with raw-only
fallback and safe JSON ID restoration, and coherent/retryable preferences.
A directed RED run records4 failed functions/5 failed invocations and3 passed;
wrong excluded-text writes, a missing immediate-Back locator, mismatched160%
settings/old CSS, and a valid illustration reporting failure are actual failures.
A focused GREEN records9 functions/12 invocations passing before one narrow
input-invalidation refinement. Setup/compile errors are excluded from RED.

Candidate2 is
`06709f92be0e8f558de9da83efa1a3767e6090a0fe7ed9abc6120111a3ce3513`.
Its signed build/signature pass with all13 fingerprints stable and zero warning/
error lines. Scoped review addresses findings2/3/4 and both minor documentation/
error-clearing items. It identifies a residual part of finding1: after a chapter
is proved, an attempted page action can invalidate its pending capture even if
the action cancels or cannot move. A confirmed different page should supersede
that capture; unconfirmed input must not erase it. Candidate2 is not installed.

Root retains and directly reads `Candidate2/`:

| Bundle | Outcome |
| --- | --- |
| `FinalHosted.xcresult` |28 functions pass/1 fails/1 optional skip; device38 successful invocations/1 failed/1 skip. Zero build/runtime warnings/errors. |
| `FinalUI.xcresult` |Both real UI cases pass2/2, zero failure/skip/build/runtime warnings/errors. |

The failed hosted case holds an earlier capture, then jumps to a distant repeated
passage within the same resource and immediately selects. Its exact-source/
selection readiness is being established before attributing the failure; it is
not reported as passing or silently removed. Separate Contents tests cover cross-
resource navigation. A bounded second fix round targets only the residual
verified-target/canceled-action ordering and its regression. T09 stays unchecked
until corrected frozen checks, exact follow-up review, physical-device and owner
acceptance pass. No T09 build has been installed or task commit created.

## Candidate 3 follow-up

Candidate3 is
`9fbe637aa90e8aad8e4cb8036383dd553b86cfae43410c1ee3b96c9c30fb1e79`;
its scoped second correction is
`d9aca33b53da18170cfb22d273df82a3f606e92bcd3f809d716073007e9c7cf1`.
Only the model and hosted regression change in the implementation delta from
candidate2. Contents now hands its proved raw locator and viewport to the
existing confirmed-page capture immediately. Unconfirmed/no-op input leaves the
capture intact; a confirmed different viewport supersedes it. The exact source
capture remains joined by the existing bounded close. No second writer is added.

A real WebKit query notification places end-of-book Next between target proof
and capture. On candidate2 the unchanged-viewport parameter loses the locator
and reopens incorrectly; the confirmed-move parameter passes. Candidate3's
focused GREEN passes2 functions/3 invocations, including both parameters and
the retained distant repeated-selection scenario. That scenario now separately
establishes actual stable viewport and live selection endpoints before acting.

Independent scoped follow-up verifies the full/delta patch hashes and all18/13
file fingerprints, marks the residual finding addressed, and passes specification
and quality review with no new material finding. This is source-review evidence;
device/owner acceptance remains separate. The signed generic iPhone build and
strict signature pass in18.38s with all13 implementation/configuration/fixture
hashes unchanged and zero warning/error lines.

Root retains and directly reads `LocalReports/T09-Reader/Candidate3/`:

| Bundle | Outcome |
| --- | --- |
| `FinalHosted.xcresult` |29 functions pass,1 fails,1 optional legacy skip;40 successful parameterized invocations. All new reader-control cases pass. Existing public Alice's page-turn diagnostic times out before entering its capture gate. It is retained, with an isolated affected-suite rerun pending. |
| `FinalUI.xcresult` |Both real UI flows pass2/2 with zero failures/skips. Native sentence menu, Contents, larger dark text, rotation/reopen, and earlier forward/backward swipes are exercised. |

Both bundles report zero build/runtime warnings and build errors. Root exports
the six generated UI screenshots and views the final landscape and native menu;
the correct passage and actual native action are visible. The separate signed
build metrics/log are retained beside the candidate directory.

The phone responds to a reachability-only check. Automatic approval review
rejects a proposed persistent copy of its known-public Alice reading record as
unnecessary reading-history capture; that command does not execute. No reading
record is copied as a workaround. Physical tests will use temporary generated/
public test repositories and owner UI acceptance. Installation, final isolated
regression outcome and owner checks remain pending; T09 stays unchecked.

The isolated `Independent-Repeat-Failed.xcresult` then records13 passing functions,
2 failing functions,0 skips (18 successful/2 failed parameterized invocations),
with zero build/runtime warnings/errors. Public Alice again misses its capture
gate. The no-movement drag parameter also fails cancellation and records a raw
locator and exact source despite no intended turn; the explicit canceled-drag
parameter passes. This is false-progress evidence and remains a release blocker.
The independent reviewer identifies a missing original rendered-page witness in
native drag settlement as a concrete hypothesis; Readium viewport metadata alone
can change while opening/pagination settles. Alice's gate runs after real sentence
lookup, so a trace must distinguish failed capture startup from slow lookup.
The implementer investigates both boundaries in a temporary diagnostic copy,
keeping candidate3 untouched. No phone installation follows the failed checks.

## Repagination correction

A directed generated-fixture trace reproduces false reading progress: pointer
start/move/end and save confirmation all remain on `/EPUB/one.xhtml` at x0/y0,
with rendered dimensions402×750. Offscreen repagination changes Readium's native
resource range from0…0.125 to0…0.02631578947. The native range comparison alone
then publishes a reading anchor. This establishes a product defect; the new
repagination parameter fails on candidate3 while the original stationary and
canceled inputs pass. Existing interruption assertions remain intact.

The correction records the original rendered page at drag start and requires
actual page movement when the drag settles. It reuses the existing lifecycle
and viewport checks. No new coordinator, writer or source-index version is added.
The model also returns its already-running page-settlement task so tests can
separate resource loading from exact capture without changing the UI path.

The original failed Alice run reports a3.218247s WebContent launch around a3s
capture-gate window; that is timing evidence, not proof that its turn succeeded.
Two directed original full traversals complete real Next commands and exact
lookups despite lagging native metadata. An initial exact native/CSS convergence
precondition is too strict for the SDK and fails as test setup. The retained
original full Alice traversal now awaits and requires the existing actual page-
settlement result before waiting for the exact-capture gate. Its real Next,
same-resource/same-selector/different-offset, pending capture with a new canceled
drag, exact-source and reopened-viewport assertions are preserved. No timeout is
merely increased, and no passing result is claimed for the failed setup.

`r3-green2` passes3 functions/8 invocations with zero failures/skips/runtime
warnings: the complete public Alice case, end-before-settlement close, and all
six interruption parameters including the deterministic repagination case.
Implementation/configuration/fixture coverage now has14 files, adding the existing
IndependentUse test source to the prior13. Frozen candidate4's combined affected
hosted/UI runs, exact scoped review and signed build are in progress; physical
and owner checks remain pending.

## Final frozen verification and iPhone installation

The final source-review candidate is
`ac91933585c3e15831bc6812545623729d21ea489495e082479e25cee3285fe3`,
with scoped correction
`d8f6f522cff1903146ce77eec428ca130dececbe9498a764886bf994818a8039`.
Independent review verifies all19 proposed file hashes and14 implementation/
configuration/fixture hashes, accepts both the stationary-drag and Alice test
corrections, and passes scoped specification/quality review without a material
finding. The original rendered viewport is transient movement evidence; it is
never a persisted reading anchor. Source locators and indexed sentence IDs remain
the persisted truth. The existing three-second close and single writer remain.

Root retains and reads these final bundles under ignored `LocalReports/T09-Reader/`:

| Evidence | Result |
| --- | --- |
| `Candidate4/FinalHosted.xcresult` |30 functions/42 invocations pass;0 failures;1 unrelated optional legacy mapped-public alignment experiment skipped. The complete public Alice traversal runs and passes in15.095s. The run takes204.129s. |
| `Candidate4/FinalUI.xcresult` |Both real UI flows pass2/2 with0 failures/skips. Native selection, Contents/Appearance, rotation/reopen and real forward/backward swipes are exercised. The run takes104.327s. |
| `Phone-Candidate4/Reader-Final.xcresult` |25 functions/35 invocations pass on iPhone15 Pro, iOS27.2.1 build24B156, with0 failures/skips. ReaderControlsTests and IndependentUseTests include the staged public Alice regression. The run takes73.85s. |

All final bundles record zero build/runtime warnings and build errors. Simulator
is iPhone18 Pro/iOS27.2 build24B8117. The UI run survives a host-daemon restart;
root identifies its still-running process and allows that same run to finish.
No replacement or duplicate run is counted. All14 implementation/configuration/
fixture hashes remain unchanged across signing and physical tests. The final
signed generic iPhone build and strict signature pass in22.17s with zero warning/
error lines. Root checks project source ownership, plist syntax and diff whitespace.

For the physical run, root uses the already-built signed app with README's
physical-device setup and `test-without-building`, selecting
`BookSyncTests/ReaderControlsTests` and `BookSyncTests/IndependentUseTests` under
scheme `BookSync`. The result path is unique and parallel testing is disabled.
Only generated/public test inputs and temporary test repositories are used. No
speech preparation or private media job starts. The known public Alice diagnostic
input is hash-verified as `4f81245d31380ac1d6eafb9a321e3691369bc70985736ae4bccf849a4f784036`
and staged at the existing diagnostic path, so the required test does not skip.
Its189,249 bytes are a public test input, not a reading-history backup.

The reviewed app installs successfully and launches normally. A bounded inventory
check stores only the count and a fingerprint of book-folder IDs: the same3
entries remain before and after. No book record or reading history is copied.
The earlier rejected history-copy proposal is not retried indirectly. Public/
generated diagnostic exports and their SHA manifests are retained in Candidate4;
`Repagination-Red.xcresult` includes the real false-write failure and the separate
invalid strict-Alice-readiness setup failure. `Repagination-Green.xcresult` passes
all3 functions/8 invocations. Earlier failed candidates remain clearly labeled.

Owner acceptance is pending for Contents, larger/Dark appearance through rotation
and reopen, and native Continue from this sentence/reopen on the installed Alice
reader. The task remains unchecked; no T09 commit or integration is claimed.
T10 player controls and T11/T12 synchronized production use remain separate, as
does the unaccepted full alignment-accuracy route.

## Owner feedback after the installed checks

The owner confirms Contents and appearance through rotation/reopen work. Continue
also reopens the same passage, but no sentence is highlighted and no visible
confirmation appears. Current success clears the native word selection and sets
message to nil; the saved position is otherwise verified by the frozen tests.
This is a feedback gap, not evidence of another failed bookmark write.

A bounded T09 correction will briefly mark the exact selected sentence without
scrolling and confirm the saved reading position accessibly. Success follows a
successful durable writer flush; invalid/stale/failed selections retain their
error and cannot display success. The visual cue adds no reading event or audio
operation. It reuses exact source resolution and stays separate from timed T12
following. Candidate4 remains the accepted review/test baseline; the small
correction needs focused verification and independent follow-up before install.

Simulator cleanup checks both owned generated pairs and all three owned inputs,
but stops before deletion because the app is already stopped and simctl returns
“found nothing to terminate.” No files are removed. The implementer reuses those
fixtures for the feedback checks; root will remove only the verified owned data
once that work is finished.

## Frozen success-feedback correction

The focused behavioral RED is a missing whole-sentence mark in both the second
inline repeated sentence and its replacement. Its durable-record, viewport and
stale-write controls pass. The correction uses a separate CSS Highlight with the
exact staged source Range and a three-second native confirmation/VoiceOver
announcement, after the current request's durable writer flush succeeds. It does
not scroll, issue another progress event or start audio. A failed or superseded
write cannot display success.

The first implementation reveals that WebKit returns a Highlight without the
JavaScript expando used for cleanup ownership. The resulting expiry failure is
retained; document-scoped UUID ownership now protects removal and prevents an
older expiry from clearing a newer mark. The final focused `feedback-green2`
passes3 functions/3 invocations with zero failures/skips/build/runtime warnings,
covering actual full-range mark, expiry/replacement, stale save rejection,
reflow, and timeout/reopen. This is focused evidence; frozen combined checks and
physical/owner feedback acceptance remain separate and pending. The candidate
still has19 proposed files and14 implementation/configuration/fixture hashes.

## Final acceptance of candidate 5

The reviewed final implementation candidate is
`02567c6ed1cd8604173900f18992fafe32a84165c11d048be10deb80e0c14e5a`,
with the bounded feedback delta
`2e16297d9520bd783cc785a8ee05560776a52ee72c28a88dc63eaea4b4097473`.
Independent scoped specification/quality review accepts the feedback correction,
verifies the full19-file proposal and14 implementation/configuration/fixture
fingerprints, and reports no new material finding. Existing candidate4 protections
remain. Root retains the exact patches, fingerprints and review records with the
per-task evidence; final documentation/status changes do not alter tested source.

| Final evidence under `LocalReports/T09-Reader/` | Result |
| --- | --- |
| `Candidate5/Feedback-Red.xcresult` |One function fails because the whole selected sentence is not marked. Record/viewport/stale-write controls pass. This is a real missing-feedback RED. |
| `Candidate5/Feedback-Green.xcresult` |3 functions/3 invocations pass,0 failures/skips; range/expiry/replacement/stale-write, reflow and timeout/reopen checks. |
| `Candidate5/FinalHosted.xcresult` |31 functions/43 invocations pass,0 failures;1 unrelated optional legacy mapped-public experiment skips. Required public Alice runs. Total214.055s. |
| `Candidate5/FinalUI.xcresult` |Both real UI flows pass2/2 with0 failures/skips. Total85.423s. |
| `Phone-Candidate5/Reader-Final.xcresult` |26 functions/36 invocations pass,0 failures/skips, on iPhone15 Pro/iOS27.2.1 build24B156. Command wall time76.96s. |

All final bundles report zero runtime/build warnings and build errors. The same
simulator/device and focused physical command used for candidate4 are retained;
only the frozen implementation changes. Signed generic build/strict signature
pass in27.22s with14 implementation/configuration/fixture hashes unchanged. Root
rechecks project ownership and diff whitespace. No unchanged pure-module suite is
repeated merely for the feedback addition. No private media or speech preparation
runs, and no phone screenshots or reading-history backups are collected.

Root exports the7 generated UI attachments and directly views
`Candidate5/GeneratedScreens/C78BED45-7740-4D18-8097-C399ED4D780B.png`.
The complete second “The café lantern shines.” sentence, including italic café,
is yellow; the following sentence is unmarked. “Reading position saved.” is
visible above the controls. Actual VoiceOver speech is not manually observed;
the announcement call and accessible confirmation are implemented, while broader
accessibility acceptance remains in the later task.

The signed correction installs and launches normally. Privacy-safe before/after
counts and folder-ID fingerprints still show the same3 phone entries. Reading
records are not copied. The owner confirms Contents/appearance/rotation/reopen
and same-passage restoration first, then replies “it does” to the installed
three-second whole-sentence highlight and saved-position confirmation check.
No earlier successful owner checks are requested again unnecessarily.

After all simulator checks, root removes only the2 owned generated pairs and3
owned fixture/diagnostic inputs. Four book/audio source fingerprints and all
input hashes are verified before removal; other IDs remain unchanged. Simulator
Books count returns2→0 and normal launch succeeds. The initial already-stopped-app
cleanup attempt removes nothing; the final cleanup accepts the benign stop result.
The phone is untouched by simulator cleanup. `simulator-cleanup-metrics.json`
records the result. Host-managed worktree and unrelated artifacts remain.

T09's deliverable and owner acceptance are complete. The exact final evidence/
status proposal is independently reviewed before the single detailed T09 commit
and clean local fast-forward. Git history supplies the actual commit; no push is
authorized or claimed. Production player controls, synchronization/highlighting
and the full unaccepted alignment route remain separate tasks.

## Later close-deadline evidence clarification (T10 review)

T09's3s tests bound pending renderer/settlement work with normally writable
storage. T10 review identifies that awaiting an already completed native action's
writer drain or prior handoff can exceed that deadline when the repository is
busy. The earlier3s wording must not be read as proof of an end-to-end bound under
blocked persistence. T09's recorded behavior/tests/owner acceptance remain as
measured. T10 corrects the bounded close-result/ordered-drain distinction and
adds delayed-persistence tests; see [T10 report](t10-player.md).
