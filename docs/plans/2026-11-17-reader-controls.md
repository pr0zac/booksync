# T09 standalone reader controls implementation plan

> **For agentic workers:** Use subagent-driven-development for this single
> cohesive reader deliverable and independent review. Root makes one detailed
> T09 task commit after acceptance, not separate commits for plan substeps.
> The owner approved the T09 scope and said “lets get going”; existing SPEC and
> standing autonomous progression authorize routine UI/default choices.

**Goal:** Add usable contents, typography/themes and explicit sentence selection
while preserving the exact reading anchor through reflow, rotation and reopen.

**Architecture:** Extend the existing production IndependentUse reader and
PublicationSession. Keep the T08 serial writer, CAS and bounded close/open handoff
as the only progress persistence path. Small Reader components own native
presentation/preferences; verified source operations stay in PublicationSession.
No second progress coordinator, generic operation queue or renderer replacement.

**Tech Stack:** Swift6/SwiftUI/UIKit, pinned Readium3.11.1, WebKit; iOS26+.
No new package, service, speech model or source/pipeline version change.
**Spec:** [SPEC.md](../../SPEC.md) R03/R08/R09, layout rule in R06; A08/A12;
[TASKS.md](../../TASKS.md) T09 and completed T02/T05/T06 dependencies.
Base: reviewed T08 `02a587bef88b6e25f34e7c80ecfac29bc22fb383`.

## Global constraints

- “Preserve the mapping between normalized alignment text and original EPUB text.”
- “Never use page numbers, rendered character offsets, or a single duration ratio
  as the source of truth for synchronization.”
- “Use one authority at a time for progress. Programmatic reader navigation must
  not feed back into playback seeks. Preserve backward navigation and replay.”
- “A settled user page change while in read mode makes the first fully visible
  sentence the reading anchor. Opening a book, repagination, restoring a location,
  or programmatic movement must not create new reading progress by itself.”
- “Keep private media and full transcripts out of Git, test fixtures, telemetry,
  crash breadcrumbs, and logs.” Readium trace logging stays disabled.
- Preserve archive/local-resource/CSP/scripting policies. Never interpolate an
  untrusted TOC fragment into JavaScript. Only local reading-order targets.
- Independent reading works before preparation. T10 player work, T11/T12 syncing
  and highlighting, background audio and accuracy acceptance remain separate.
- Keep T08 native-swipe, no-op/cancel, viewport-bound capture, three-second close
  deadline, ordered writer and same-pair handoff protections.
- Workers are not alone; preserve other changes. No commits/delegation/phone use
  by the implementer. Root owns docs/project references/review/device/commit.

## Native UI and defaults

Keep Read and Previous/Next. Add Contents and Appearance toolbar buttons, with
native navigation sheets. Contents preserves nested groups and fragments, with a
clear empty/fallback state. Appearance provides text-size adjustment and System,
Light and Dark. Proposed implementation defaults:100% text,80–200% in10% steps;
settings persist app-wide locally, separately from reading progress. System
resolves the effective interface appearance into Readium light/dark and responds
to trait changes. No custom fonts, sepia, themes gallery or settings subsystem.

A native text-selection edit action is titled **Continue from this sentence**.
It chooses exactly one indexed sentence containing the live selected DOM range.
Collapsed, stale, unresolved or multi-sentence selection is rejected visibly;
it never chooses a sentence by quote text or defaults to the page's first one.
This establishes a reading anchor, with no audio start/seek in T09.

TOC jumps and explicit selection are user-origin reading changes. Appearance,
rotation, restoration and layout only preserve the existing logical source
anchor; they do not increment the session's reading progress revision. Capture
and quiesce current confirmed user work before applying a layout operation.
Repeated preference changes must retain the original anchor and let the latest
appearance win. Stale operations cannot restore over subsequent user progress.

## Checked SDK boundaries

Official pinned Context7 docs: Navigator/Preferences.md, Navigator/Highlights.md,
Navigator/SwiftUI.md and Navigator/Navigator.md. Installed source is authoritative.

```swift
// Existing toolkit APIs:
navigator.submitPreferences(EPUBPreferences(fontSize: 1.6, theme: .dark))
let toc = publication.manifest.tableOfContents // [Link], populated by EPUB parser
let action = EditingAction(title: "Continue from this sentence",
                           action: #selector(ReaderHostController.continueFromSelection))
```

Use the EPUB parser's populated manifest TOC on the MainActor. The generic async
service API's non-Sendable ReadResult crosses a Swift6 concurrent boundary; the
implementation avoids unsafe Sendable casts by consuming the manifest cache.

The custom selector belongs to the parent UIViewController responder above the
navigator. `currentSelection.locator` has quotes/context but not an exact DOM
range. Query live `window.getSelection()` on action and compare actual endpoints
against the existing validated indexed ranges. Preserve normalization, UTF16,
inline markup and semantic image-letter checks; do not create a second index.

`submitPreferences` returns before asynchronous CSS applies. The presentation
callback fires synchronously and is not reflow completion. Observe applied inline
`--USER__fontSize` and `--USER__appearance` on the actual resource, then stable
layout across frames before source restoration. Theme values are empty/light,
`readium-night-on`/dark; nil is light, not System. Check actual computed style and
source range in tests. Keep all waits bounded and supersedable.

Pinned Readium's raw decoded-fragment navigation interpolates JavaScript.
Navigate to a validated fragment-free spine resource, then resolve the fragment
with JSON-serialized app JavaScript (`document.getElementById`) and verify its
geometry before publishing progress. Reject remote, non-spine and traversal
links. A successful SDK go Boolean alone does not prove the fragment resolved.
The accepted renderer removes publication scripts/handlers and serves restrictive
CSP (`script-src 'none'`, remote-resource restrictions) through SafePublicationHTML.
Preserve that actual boundary while native navigator evaluation remains available.
Readium constructs WKWebViewConfiguration internally; the app does not currently
set a separate allowsContentJavaScript flag. Do not claim it is configured.

## Task1 — Complete the cohesive reader behavior and controls

**Ownership/files:**
- New: `BookSync/Features/Reader/ReaderPreferences.swift`,
  `ReaderControlsView.swift`, `ReaderHostController.swift` as focused units.
  Additional focused Reader helper is allowed if needed; tell root exact path.
- Modify: `Features/IndependentUse/IndependentUseModel.swift` and View,
  `Publication/PublicationSession.swift`, `PreciseSentenceScript.swift` and
  `Publication/PublicationSession+ReaderControls.swift` for focused platform
  operations. Preserve private coordination behind narrow Session methods.
- New tests: `BookSyncTests/ReaderHosted/ReaderControlsTests.swift`.
- Extend existing IndependentUse/PublicationRendering regression suites only as
  needed; keep `BookSyncUITests/IndependentReaderSwipeTests.swift` passing and
  add `BookSyncUITests/ReaderControlsUITests.swift` to that opt-in target.
- New `BookSyncTests/Fixtures/EPUB/ReaderControls.epub`, generated by
  `Scripts/generate_reader_controls_fixture.py`, for nested/fragment TOC and
  repeated/inline sentences. Do not rewrite existing EPUBs or annotations.

**Consumed interfaces:**
```swift
// Existing production boundaries; preserve their semantics.
func firstFullyVisibleSentence(in navigator: EPUBNavigatorViewController,
    at viewport: PublicationSession.Viewport) async -> String?
func go(to sentenceID: String, in navigator: EPUBNavigatorViewController,
    origin: ReaderNavigationOrigin) async throws
func readingPosition(_ data: Data, chapter: String?, progression: Double?,
    sourceAnchor: String? = nil)
@discardableResult func beginClose() -> Task<Bool, Never>
```

**Produced app surface:**
```swift
enum ReaderTheme: String, Codable { case system, light, dark }
struct ReaderPreferences: Codable, Equatable {
    var fontScale: Double = 1.0
    var theme: ReaderTheme = .system
}
@MainActor final class ReaderPreferencesStore {
    init(defaults: UserDefaults = .standard)
    func load() -> ReaderPreferences
    func save(_ preferences: ReaderPreferences)
}
// Add these reader commands to IndependentUseModel; existing initializer callers
// keep defaults, and tests may inject an isolated ReaderPreferencesStore.
@discardableResult func navigateToChapter(_ chapter: ReaderChapter) -> Task<Void, Never>
func setReaderPreferences(_ preferences: ReaderPreferences) async
@discardableResult func continueFromSelection() -> Task<Void, Never>
```
`ReaderChapter` is an Identifiable projection containing `id: String`,
`title: String`, `link: Link?`, and `children: [ReaderChapter]`; group-only rows
have no target. The original Link is retained for resource/fragment validation.
Model publishes current ReaderPreferences and contents. Explicit commands
register synchronously before returning their task, so Back and neutral layout
can join them; asynchronous UI wrappers must not delay registration. Private
helper signatures are implementer-owned. Native sheets and parent host use those commands and size/
trait events. Preserve `IndependentUseView(bookID:mode:repository:)` and default
navigator/source-script consumers, including the experimental demo.

- [x] Write meaningful hosted tests before behavior. Name the wrong branch each
  catches. Use real PublicationSession/Readium/WebKit/repository; no fake renderer.
  Missing-symbol/compile errors do not count as behavioral RED.
- [x] Verify deterministic nested TOC with same-resource fragment and another
  resource; assert actual target/source visibility and persisted user anchor.
  A group-only node is not a broken chapter button. Missing fragment is an error,
  and unsafe/remote/traversal targets cannot execute or publish a new position.
- [x] Verify a word selected in the second repeated occurrence resolves to that
  occurrence's indexed ID. Include inline/Unicode, collapsed/multi-sentence/stale
  selections. Explicit raw locator + selected ID are written atomically; an old
  implicit capture cannot replace them. No audio field/job/map change.
- [x] Verify typography/theme and orientation preserve the logical source, with
  actual CSS/range effects and unchanged persisted session after opening flushes.
  Include repeated changes, pending confirmed capture and close/reopen. Compare
  the complete SessionSnapshot before/after layout, after the opening write has
  flushed; verify the original source range is actually visible independently
  of currentLocation. Explicit selection must instead persist the second repeated
  occurrence's ID, with initial audioTime/job/map fields unchanged.
- [x] Test the actual local preferences store across instances, for example:
```swift
@Test @MainActor func appearanceSurvivesStoreRecreation() throws {
    let name = "BookSync.T09." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: name))
    defer { defaults.removePersistentDomain(forName: name) }
    let store = ReaderPreferencesStore(defaults: defaults)
    store.save(ReaderPreferences(fontScale: 1.6, theme: .dark))
    #expect(ReaderPreferencesStore(defaults: defaults).load()
        == ReaderPreferences(fontScale: 1.6, theme: .dark))
}
```
  Malformed/unsupported stored preferences must fall back safely without changing
  a book record. Test behavior, not a constant's spelling or JSON implementation.

- [x] Implement the minimum production code for those observed failures. Keep
  layout anchors transient and distinguish user events at their origin. Add a
  navigation-only precise-range option if needed; default demo highlighting
  stays unchanged. Bound late callbacks and close behavior without new queues.
- [x] Add the native sheets/selection action with VoiceOver labels, Dynamic Type,
  truthful errors, missing-TOC fallback and both reader color schemes. Save only
  appearance preferences when appearance changes.
- [x] Add a real generated-only UI flow through Contents, Appearance, long-press
  sentence action and reopen; check rotation in real simulator UI, not only
  manually changing a detached view's dimensions. Preserve existing real swipes.
- [x] Run focused new and affected hosted suites, existing real swipe UI and new
  controls UI using warm DD; retain actual counts, skips, warnings, RED/GREEN
  evidence and source hashes. Freeze code before final review/verification.
- [x] Write an ignored implementation report with commands, outcomes and limits.
  No commit, device operation, delegation or private input by the worker.

## Task2 — Root integration, review and acceptance

- [x] Add exact PBX references/resources from the worker; retain the ordinary
  hosted scheme and the separate opt-in UI scheme. No package/account change.
- [x] Inspect generated-only light/dark/large text/TOC/selection and final UI
  results. Retain only generated/public screenshots and verification artifacts.
- [x] Independent read-only exact review of all code/tests/config/docs, using the
  immutable candidate and fingerprints; resolve material findings, run affected
  checks and get scoped follow-up review before installation/commit.
- [x] Signed app/build and focused physical tests when the phone is available.
  Ask the owner only the actual reader-control/reopen checks that need a person.
  Never require a private processing job or full audiobook preparation here.
- [x] Update SPEC proposed defaults, TASKS status and `docs/reports/t09-reader.md`
  with measured evidence and limits. Mark T09 only after its acceptance passes.
- [x] Prepare the exact final evidence/status candidate for independent review,
  one detailed T09 commit and clean original-checkout fast-forward. Git history
  records the actual Git outcomes. No push; leave host-owned worktree.

## Verification setup

Reuse managed02b9 worktree on `codex/reader-controls`; main stays clean at02a587b.
Cached packages: `/Users/zac/Development/booksync/.build/SourcePackages`.
Simulator4218EBC6-856E-448B-865D-58BC8EA81360, iPhone18Pro/iOS27.2.
Warm DD `/private/tmp/booksync-t08-derived`; result bundles go under main ignored
`LocalReports/T09-Reader/` or a new `/private/tmp/booksync-t09/` directory.
Only one simulator/build operator at a time. Root owns source refs, documentation,
signing/device and reviews; the implementation worker owns reader/source/test
files. The ordinary library is currently empty on the simulator; seed only an
owned generated pair through the existing DEBUG route, record its ID/hashes,
and remove only those owned inputs/pair after checks. Never reset the app data.

Baseline T08 code and all20 tracked files are byte-identical to its accepted,
physically tested commit. Existing229 pure tests cover unchanged modules; do not
repeat them for platform-only additions without a relevant change or failure.

## Execution checkpoint

Final frozen candidate4 passes independent source/fix review, the signed build,
30 hosted functions/42 simulator invocations, both real UI cases, and25 physical
functions/35 invocations. One unrelated optional legacy simulator case skips;
physical checks have no skips/failures/warnings. Same3 phone entries remain and
the app is installed/open normally. Owner controls/reopen acceptance is pending,
so the task completion/status commit and local integration are not yet performed.
Final implementation fingerprints have14 paths; the existing IndependentUse test
file is added for the deterministic repagination regression. The original full
public Alice traversal remains, with actual page settlement distinguished from
exact capture timing. See the report for exact candidates, failures and outcomes.

## Bounded owner-feedback correction

Owner confirms all installed navigation/appearance checks and same selected
passage on reopen. Continue lacks visible success feedback. Add a brief exact-
sentence mark with no scroll and an accessible saved-position message only after
the durable write succeeds. Invalid/stale/failed work cannot show success; visual
expiry/new input cannot clear a newer marker or change progress. Reuse the source
resolver and existing writer, with no new coordinator or audio operation. Focused
actual-range/session/viewport and native-menu checks precede independent scoped
review, signed build and the installed owner feedback check. Routine UI feedback
is authorized by the owner's request and standing autonomy; no new scope/merge
approval or separate substep commit is needed.

## Accepted final deliverable

Candidate5 passes independent source/fix review, signed build/strict signature,
31 hosted functions/43 simulator invocations, both real UI flows, and26 physical
functions/36 invocations. One unrelated legacy simulator case skips; physical
has no skips/failures/warnings. All14 implementation/configuration/fixture hashes
remain unchanged. Owner confirms the already accepted navigation/appearance and
reopening, then the installed brief whole-sentence mark and saved confirmation.
T09 is checked in TASKS. The same3 phone entries remain. Only owned generated
simulator data is removed, restoring its0-book baseline. The one reviewed task
commit and clean local fast-forward are the final Git operation, without a push
or deleting the host-managed worktree. Final review evidence stays in the ignored
per-task report directory; no extra status-only commit is planned.
