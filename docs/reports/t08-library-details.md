# T08 library and book details

Status: **T08 acceptance passed; prepared for its reviewed task commit.** The
owner confirms both forward and backward swipe -> Back -> Read restoration on
the installed fix, completing the final normal-use check. Earlier audible
listening/restoration and generated-book deletion are confirmed. Native,
simulator, physical-device and independent code-review evidence is recorded
below. The Git commit is made only after exact final status review; no commit ID
is asserted by this pre-commit report.

## Delivered scope and boundaries

The native library displays title/author, bounded local cover or fallback,
preparation status, last-used mode/date, independent reading/listening positions
and actual owned storage. ID-driven details expose import, Read/Listen,
preparation/retry, separate qualitative experimental timing availability and
confirmed deletion. Reading/listening progress is not alignment coverage or
preparation completion. Unknown legacy dates/positions are labeled honestly.

Basic production Read and Listen work for selected imported pairs before
preparation. The reader embeds the existing navigator and saves the raw locator
plus the first fully visible existing source-sentence ID after confirmed user
movement. Restoration resolves that source anchor after mounting the navigator;
old records without an anchor use native raw-locator fallback until a new saved
movement. The foreground player supports play/pause and original-media time
restoration, periodic saves and teardown; it does not autoplay.

Full TOC/typography/themes, audio seeking/rates/chapters/background controls,
authority switching and live highlighting remain in T09/T10/T11/T12 and later
tasks. This change does not establish arbitrary-book synchronization, alignment
accuracy or full long-book preparation acceptance. The public Alice device sample
is a12-minute excerpt with the full EPUB, not an unabridged accuracy evaluation.

New optional schema1 session fields remain backward compatible. Session writes
are serialized and use expected-event-revision CAS, preserving fresh preparation,
map, source and other-mode state. Opening a usable destination records last use;
viewing details or a background job does not. Closing/opening handoff is scoped
by repository and book. Failed, timed-out and stale work must not overwrite newer
progress; the existing three-second close deadline is retained.

Covers share validated local publication opening without full sentence indexing,
cap encoded raster input at8MiB, downsample to512pixels and use a32MiB memory
cache. Missing/unsupported covers fall back without rejecting the book. Storage
walks metadata with path/symlink/overflow limits. Deletion joins/cancels preparation
and removes only owned artifacts. No dependency, model, pipeline version, source
ID or matching change; no backend, private speech job or machine-wide setup.
Readium trace logging stays disabled.

## API and dependency verification

Readium remains pinned3.11.1. Context7's pinned official documentation and installed
source verify metadata/resource/navigation APIs. Its `coverFitting` helper scales
an already decoded UIImage, so it is not assumed to bound decoding memory.
Bounded resource reads plus ImageIO perform thumbnail decoding instead.
The [official getting-started guide](https://github.com/readium/swift-toolkit/blob/3.11.1/docs/Guides/Getting%20Started.md)
and installed SDK are the references; dependencies/licenses are unchanged.

The native-swipe diagnosis checks pinned Readium's DOM pointer observer and
public `NavigatorViewport`, together with SDK `UIScrollView.isDragging` and
`isDecelerating`. Viewports establish movement/settlement only. Persisted reading
truth remains source locators and sentence IDs, never screenshot coordinates.
The separate simulator UI test uses pixels only as a same-layout test oracle.

## Verification already completed

Evidence is retained outside Git in main checkout
`LocalReports/T08-LibraryDetails/`. Xcode is27.2. Simulator: iPhone18Pro,
iOS27.2 build24B8117. Physical device: iPhone15Pro, iOS27.2.1 build24B156.
Simulator evidence does not establish actual phone behavior or audible output.

| Evidence | Result and scope |
| --- | --- |
| `native-full-1.log`, metrics and source fingerprints |229 functions across9 native executables pass; zero warning/error lines; pure source/test hashes stable. Includes21 storage tests. |
| `Library-Focused-1.xcresult` |5 generated scalar/cover/rendered tests pass, including real PNG cover, live details updates and deletion during fake preparation. |
| `Independent-Focused-2.xcresult` |9 functions/10 invocations pass after initial metadata, cadence and native MP3 fixes. |
| `Combined-Simulator-1.xcresult` |8 suites,48 functions/54 invocations pass; zero failures/skips/build/runtime warnings or errors. Broader library/import/storage integration before subsequent reader deltas. |
| `signed-ios-build.log` |Signed generic Debug app and strict signature verification pass. Existing team supplied only as CLI override. |
| `Phone-UI-1.xcresult` |6 selected physical suites,45 functions pass; zero failures/skips/build/runtime warnings or errors. Generated EPUB/MP3/M4B, storage, presentation, preparation-model and import checks. |
| `Handoff-Focused-1.xcresult` |12 functions/13 invocations pass for precise source restoration, bounded close/open ordering and native audio restore. |
| `Phone-Restoration-2.xcresult` |12 affected physical functions pass; zero failures/skips/build/runtime warnings or errors;14 then-current code hashes stable. This drives page controls, not an actual swipe. |

The full native run uses the documented cached SwiftPM command with
`--disable-sandbox --scratch-path /private/tmp/booksync-d05-build`, local manifest
cache and `--disable-xctest`. The exact cached command is in the T07 report;
its T08 output is retained in `native-full-1.log`. No unchanged full native rerun follows platform-only reader fixes.
Hosted commands follow README, with explicit result bundles, package cache,
`-jobs 2 -disableAutomaticPackageResolution -parallel-testing-enabled NO`.
The combined selection is LibraryPresentationTests, LibraryScreenTests,
IndependentUseTests, LibraryRepositoryTests, PreparationModelTests,
PreparationNavigationTests, ImportServiceTests and MPEG4AudiobookImportTests.
The first physical run excludes the two rendered screen/navigation suites.

Root views generated light/dark/large-type details and the actual normal full
library populated and empty screens. The simulator begins empty, imports one
owned generated pair without preparation, and returns empty after hash-verified
cleanup. Early2-second startup captures are excluded. Final images and cleanup
metrics are under `GeneratedScreens/` and `sim-generated-cleanup-metrics.json`.
Text wraps at accessibility size; this is not a VoiceOver acceptance claim.
Earlier UIKit handler/AppIntents metadata-skipped diagnostics are disclosed in
focused logs; the combined and physical result bundles record zero warnings.

## Owner checks and preservation of phone data

- Listening produces audible narration and reopens near the paused time: **pass**.
- Deleting the explicitly generated fourth book through confirmation returns the
  library to the original three entries: **pass**, followed by root verification
  of exactly the original IDs and absence of the owned test ID.
- Reading after a page turn initially reopens the beginning: **fail**, diagnosed
  as coarse element restoration across a long paragraph; precise source-anchor
  restoration is added and covered by rendered tests.
- Actual swipe then Back/Read initially reopens the prior page: **fail** on the
  earlier build. On the reviewed installed fix, the owner confirms **pass in both
  forward and backward directions**, completing the reported-symptom check.

Both reserved public fixture inputs used for deletion testing are backed up,
verified and restored. A separate189KiB public Alice diagnostic is deliberately
retained in phone Documents, outside the library, for opt-in reader regression;
it starts no speech job. Owner media, originals and preparation checkpoints are
preserved. `phone-delete-verification-metrics.json` records cleanup. Public state
reads attempted later cannot reach CoreDevice (4016); that is not evidence about
saved bookmarks and does not block simulator diagnosis. No repeated owner action
is requested before a concrete reviewed build is ready.

## Review findings resolved before the swipe follow-up

Independent exact reviews initially identify missing chapter/progression metadata
on raw first-visible locators, details refresh lifetime uncertainty and a periodic
audio save cadence drifting from callback time. Compatible settled display
metadata, explicit details refresh and separate cadence scheduling address them.
Meaningful regression tests fail first and pass afterward. Cover read ranges also
stay within known resource length for ZIPFoundation compatibility, with a positive
generated cover test. An invalid empty-state symbol becomes `book`.

Native MP3 integration exposes extensionless owned audio requiring the same MIME
hint/reference restrictions as the importer. Public Alice reproduces a real
long-paragraph restoration error of804points despite a saved element locator;
source-anchor restoration addresses it. Subsequent review finds asynchronous
close/open ordering, then native seeking before item readiness and unchecked seek
completion. The per-book close handoff, bounded capture and audio readiness/result
guards address those cases. Exact patch `8c1b1813023cb7da80c30ac709837cb85cf61ecb0ce890d5133d5aa81adb2039`
is independently approved before the affected physical12-function run. That
approval precedes the real-swipe delta and is not approval of the latest code.

## Actual swipe diagnosis and independent review

A temporary generated-only actual XCUITest reproduces the owner symptom through
normal Library -> Details -> Read. Native pagination takes over the touch:
`dragStart -> dragCancel -> locationChange`, with no `dragEnd`/settled callback
or saved bookmark. Native scrolling is active at cancellation. Stable rendered
samples differ by12,469 pixels after the swipe; initial and reopened pages differ
by zero. An earlier spinner-contaminated comparison is excluded. All temporary
trace instrumentation/file writes are removed from production.

Recognizing native pan takeover produces the first integrated real-swipe pass.
A separate same-turn settled-callback/Back regression also fails first, then
passes when the raw locator lookup joins the pending sentence capture. It begins
after settlement delivery and does not cover earlier producer/close ordering.

Root retains meaningful round4 bundles, scalar codes, worker report and directly
inspected metrics in `SwipeRound4/`:

| Bundle | Outcome |
| --- | --- |
| `RealSwipeTraceStable.xcresult` |Behavioral real-swipe RED:1 failed. |
| `ImmediateCloseRed2.xcresult` |Behavioral same-turn close RED:1 failed,2 saved-position assertions. |
| `IntegratedSwipe.xcresult` |First integrated UI pass:1 passed. |
| `FinalHostedSwipe.xcresult` |14 functions/19 invocations passed. |
| `FinalIntegratedSwipe.xcresult` |1 failed in changed-page readiness before Back; it does not verify reopening. |

All five record zero runtime/build warnings and build errors. A prior zero-
selected close filter and temporary-project/spinner setup failures are excluded
from behavioral RED. The retained UI test adds polling for stable nonblank pages;
its RED is an equivalent diagnostic runner, not the exact final source.
The final failed replay's separate generated record advances from paragraph3 to
paragraph12 with locator/source anchor. Neighboring fixture pages look similar;
the failing ink/stability/distance subcondition is not isolated. The earlier
passing run is not substituted for this failed latest replay.

A fresh whole-candidate independent review verifies20 files and16 code hashes for
patch `e4f56d0e54a2f561826ad8b317432ad1a7463ce876714b91376571af1fa595f4`
and returns **changes required**:

1. Back can invalidate pending gesture settlement after motion stops but before
   the bookmark callback. Closing must include the producer in its bounded join.
2. Starting a second canceled/no-op action can erase the preceding confirmed
   page's pending precise capture. Unconfirmed intent must preserve that page,
   with locator and sentence bound to the same viewport.
3. The real UI regression needs a repeatable verified generated starting passage
   and separate readiness/movement/restoration failure diagnostics.

A signed generic build of that rejected candidate passes, with all16 source
hashes unchanged (`signed-swipe-build-metrics.json`), and is not installed. The
final wave reproduces both races as behavioral REDs, including a real canceled
WebKit drag during public Alice same-element capture. A third RED accepts a
sentence from a different actual viewport. The first Alice attempt instead hits
front matter without a visible sentence and is excluded from that race's proof.

The corrected lifecycle keeps pending user settlement and source capture in the
same bounded close join. A confirmed capture survives unconfirmed intent; a new
confirmed page supersedes it. Locator and sentence queries are bound to the same
rendered viewport, with source sentence and instantaneous viewport returned by
one evaluation and checked again afterward. Timeout/stale invalidation remains.
The unused formatter is removed.

`BookSyncSwipeTests` is a separate opt-in scheme with one standard generated-
fixture UI target; ordinary `BookSync` hosted tests are unchanged. README records
fixture setup/execution. No production test hook or general UI framework is added.


## Final swipe verification and installed build

Meaningful final-wave bundles, quiet logs, worker report, image comparison and
root-inspected metrics are retained under main ignored
`LocalReports/T08-LibraryDetails/SwipeRound5/`.

| Final evidence | Result |
| --- | --- |
| `FinalHosted.xcresult` |20 functions/27 invocations pass across IndependentUseTests and PublicationRenderingTests, zero failures. One separate opt-in `mappedPublicSentence` legacy device-report/map experiment is skipped. Required public Alice same-element/canceled-drag regression runs and passes. |
| `VerifiedUI1.xcresult` |1 complete generated real UI test passes known-start setup, forward swipe/Back/Read and backward swipe/Back/Read. |
| `VerifiedUI2.xcresult` |The same complete UI test passes again on the retained pair without data reset. |
| `Phone-Swipe-Final.xcresult` and `phone-swipe-final-metrics.json` |15 affected functions/20 invocations pass on iPhone15Pro/iOS27.2.1, zero failures/skips. All16 code/test/config hashes remain unchanged, and strict signature verification passes. |

All four final bundles report zero build warnings/errors and recorded runtime
warnings. The signed generic build also passes with zero warning/error lines
(`signed-final-swipe-build-metrics.json`). A subsequent isolated UI-test-only
oracle refinement does not change its app/hosted code; the final phone run uses
the current code and the complete current16-file fingerprint set.

The earlier final-wave `FinalUI1.xcresult` fails before backward Back/Read even
though the recording shows the correct opening text. Root views the side-by-side
image: only a restored yellow heading highlight differs. That failed result is
retained. The final backward oracle checks stable nonblank content, the unique
opening signature, separation from the measured forward page and dark-glyph row
profiles tolerant of highlight backgrounds. Forward rendering comparison remains.
An earlier setup failure expecting0% is also retained: display percentage cannot
establish the exact first passage. Both later complete runs pass independently.
These test-oracle corrections do not change production reading behavior.

The independent read-only follow-up verifies the exact full20-file candidate
`45d6c84cecbf9de7d32e057ca5a65a3447fda30a8b5c3ce1ab649cc4efa4c48b`
and all fingerprints. It marks all three material findings and the formatter
cleanup **addressed**, with spec and quality **pass**, no new material finding,
and approval for physical retest. It directly checks both UI activity trees,
including both drags and all reopening actions. This approval precedes the
15-function physical run and normal app launch. Final evidence/status documents
will receive their own exact follow-up before the task commit.

The physical command uses the README xcodebuild setup with the connected device,
`-scheme BookSync -only-testing:BookSyncTests/IndependentUseTests`, the existing
signing team as a CLI-only override and explicit `Phone-Swipe-Final.xcresult`.
Root confirms exactly the same3 phone book IDs before/after testing and normal
launch success (`phone-final-library-preservation-metrics.json`). No owner book,
original source or preparation checkpoint is deleted or reprocessed.

After the UI tests finish, root verifies both owned generated source hashes and
the two explicit Documents input hashes, removes only that generated simulator
pair and its inputs, and verifies the original empty library. A first termination
guard rejects the already-stopped app's `found nothing to terminate` response;
no files are touched until that condition is classified and accepted. Root views
the final No books yet screen. Evidence:
`sim-swipe-fixture-cleanup-metrics.json` and
`GeneratedScreens/booksync-post-swipe-empty.png`. No other simulator data is reset.

The owner now confirms that the normal Alice forward and backward swipe, Back
and Read sequence reopens correctly in both directions. T08's product acceptance
checks pass. The final operation is exact independent review of these status
changes, the separate detailed T08 commit, and local fast-forward integration.
No push is authorized or performed as part of this task. T09/T10/T11/T12 and full
alignment/long-preparation acceptance remain separate.

The optional cover implementation is checked with generated raster/fallback
fixtures and generated light/dark/large-type presentation. No separate visual
claim about the owner's private cover artwork is made; private book imports and
their existing records are preserved. No additional private-content capture is
required for this task's library acceptance.
