# BookSync application specification

Status: initial product specification; implementation progress is tracked in TASKS.md.
Created: 2026-11-12. Working name: **BookSync**.

## 1. Purpose

Import an ebook and its audiobook, then move between reading and listening without
manually finding the same passage. Listening advances the saved reading position;
reading advances the saved listening position. While listening with the reader
open, highlight the sentence currently being narrated.

The app builds its own correspondence between these two independent files. It
does not require a publisher-supplied transcript, timestamps, or synchronized-book
format. Equal percentages through the files are not sufficient for alignment.

## 2. Confirmed decisions and proposed defaults

### Owner-confirmed decisions

| Topic | Decision |
| --- | --- |
| Initial audience | Personal use; distribution can be considered later. |
| Test phone | iPhone 15 Pro running iOS 27.2, as reported by the owner. |
| Processing | Prefer entirely on-device; a service-based pivot is acceptable if local processing proves inadequate. |
| Synchronization | Sentence-level switching with live sentence highlighting. |
| Highlight transitions | Up to 0.5 seconds of delay is acceptable, confirmed 2026-11-14; actual visible latency still needs device verification. |
| Content | English ebooks with matching, unabridged English audiobooks. |
| Initial preparation | Prepare the full pair before synchronized use; measure the actual wait before optimizing it. |
| Inputs | One EPUB plus one MP3 or M4B selected from the phone's file system. |
| Immediate development priority | One-book experimental reading/listening demonstration using Alice and its completed transcription; approved 2026-11-16. Park the benchmark/controller detour. |
| Next development sequence | After the working Alice demo, check the supplied long private book on the native phone reader/player; then build durable storage, import, preparation and their UI as an experimental app, followed by full long-book preparation and reader/player improvements. Approved 2026-11-16; full accuracy acceptance remains separate. |

### Proposed defaults for this initial spec

- Playback speed defaults to1× and retains a supported R04 preset app-wide in
  local preferences, separately from per-book progress. This is the T10
  implementation default, not an owner-confirmed new requirement.

- T11 initially enables the shared session only for ready/readyWithGaps pairs
  with a compatible published map and no library integrity issue. Retry,
  interrupted/failed preparation and needsAttention retain independent use,
  including when previous timing is retained. This is an implementation default.
- Remember the first synchronized-position choice per published map generation.
  A replacement map or inconsistent saved synchronization state asks again while
  preserving both independent raw positions. This T11 conservative default does
  not promote experimental alignment into accepted accuracy.

These make the first version concrete and can be revised during review:

- Native Swift app with SwiftUI screens and an embedded EPUB navigator.
- Minimum deployment target iOS 26.0, subject to SDK/dependency validation in
  T01. No compatibility work for older iOS releases. Verify installation and
  behavior on the owner's reported device/OS; do not assume SDK compatibility.
- DRM-free, reflowable EPUB 2/3; decodable, unencrypted MP3/M4B. Files requiring
  vendor authorization or DRM handling are unsupported.
- A persistent local library can hold multiple pairs; one pair plays and one
  preparation job runs at a time.
- Copy selected files into app storage so the app works after their source is
  moved or deleted. Originals remain unchanged.
- Use a paginated reader initially. Record the first fully visible sentence on a
  settled page; if scroll mode is later enabled, apply the same rule after the
  scroll settles. Offer an explicit sentence action for a more precise position.
- Include background playback, lock-screen controls, playback speed, chapter
  navigation, text size, and light/dark reading themes.
- Reader appearance defaults to System and100% text. Initial controls offer
  80–200% in10% steps and System/Light/Dark; save these choices locally across
  books, separately from per-book reading progress. These are T09 implementation
  defaults to validate on the phone, not new owner-confirmed choices.
- After a one-time speech-model download and any Files-provider download needed
  for import, preparation and use work offline.

## 3. Scope

### Included

1. Select, validate, copy, and pair the two source files.
2. Read the EPUB and play the audio independently, even before alignment is ready.
3. Perform local text extraction, timestamped transcription, and text alignment.
4. Show preparation progress, pause/resume, cancellation, and recovery.
5. Switch both directions at the corresponding sentence and highlight narration.
6. Persist the library, preparation state, and positions across app restarts.
7. Clearly identify unmatched content and allow independent use and retry.
8. Delete a pair and its app-owned data; show storage usage.

### Excluded

App Store/TestFlight work, accounts, billing, catalogs, remote streaming, external
reader/player integration, CloudKit/iCloud progress sync, multiple audio files per
book, PDF/Kindle formats, fixed-layout EPUB, DRM removal/support, translated or
abridged pair alignment, other languages, word-level highlighting, generated TTS,
annotations/bookmark collections, CarPlay, Watch, and dedicated iPad/macOS UIs.
Search and a full manual alignment editor are deferred. System Files can expose
iCloud Drive files, but importing one does not add cross-device app synchronization.

## 4. User journeys and requirements

Requirement IDs are referenced by the backlog and acceptance checks.

### R01 — Import and library

- Add a pair by selecting an EPUB and then one MP3/M4B through the system picker.
  Let the user review title, author, filenames, audio duration, and available
  chapter metadata before starting preparation. Metadata is editable only as a
  display title in v1; missing metadata falls back to filenames.
- Show file-copy/download progress and cancellation. Handle picker cancellation,
  permission loss, a provider failure, and insufficient space without a partial
  library entry presented as usable.
- Check content/container and decodability, not extensions alone. Detect protected
  or unsupported content as far as the platform allows and give an actionable
  error. Do not claim a pair matches based on its title.
  Supported M4B files may be identified by the native SDK as generic MPEG-4;
  retain the M4B filename requirement and native protection/decoding checks when
  accepting that container family.
  A generic opening failure must not be treated as proof of DRM. Investigate
  supplied files that other readers can open as compatibility cases; any
  recovery must preserve originals and existing archive/resource/security limits
  (see the Genefather compatibility assessment in T06A).
- Commit the pair after both copies validate. Clean abandoned import staging on
  failure or next launch. Never overwrite or delete the selected original files.
- Fingerprint source bytes while importing. Reimporting an identical pair offers
  opening the existing entry. A changed source is a new pair in v1, with a new
  alignment; in-place source replacement is deferred.
- Library entries show title/cover when available, last-used date, current mode,
  chapter/progress, preparation status, and consumed storage. Alignment coverage
  must be distinguished from book completion.

### R02 — Preparation lifecycle

- User explicitly starts preparation. Stages: extracting book text, preparing
  audio, transcribing, aligning, and validating. Show current stage, processed
  audio duration versus total where meaningful, elapsed time, and progress.
  Display an ETA only once enough measurements exist; it is an estimate.
- Full preparation is required before automatic synchronization. Reading and
  listening are independently usable in the meantime; their separate positions
  must not be mislabeled synchronized.
- Support pause/resume, cancel, and retry. Persist checkpoints per completed
  audio window and subsequent pipeline stage. Relaunch exposes resumable jobs;
  resume must not duplicate transcript spans or shift their timestamps.
- V1 prepares in the foreground. Leaving BookSync or locking the phone pauses
  preparation. On return, select Resume to continue from the last checkpoint.
  Offer an explicit keep-awake option and recommend charging for long jobs.
  Restore the idle timer after pause, completion, or failure.
- The iPhone probe demonstrated continued processing while locked and also
  received expiration before its first new checkpoint. V1 retains foreground
  preparation so the user can rely on the saved checkpoint and resume flow.
  [T16 background preparation](docs/reports/background-preparation.md)
- Respond to serious/critical thermal pressure, resource failures, and low storage
  with a safe pause or actionable failure. Do not run parallel preparation jobs
  or silently restart a full audiobook after a recoverable interruption.
- Publish a validated map atomically. Statuses are `ready`, `readyWithGaps`, or
  `needsAttention`; none imply that unmatched regions are safe to seek through.

### R03 — EPUB reading

- Render reflowable text, images, chapter structure, and a table of contents.
  Provide page turns, text sizing, and light/dark themes.
- Extract main reading-order prose with stable sentence identifiers and original
  source locators. Retain punctuation and display text; normalize only a separate
  alignment representation. Preserve mappings across Unicode, typographic
  quotes, whitespace, inline markup, and paragraphs spanning elements.
- Store locations independently of pagination, font size, theme, or orientation.
  Navigation and highlighting must resolve back into the actual publication.
- Preserve semantic letters supplied by inline image drop caps, with reversible
  source provenance and consistent rendering. Do not append ordinary illustration
  alt text to reading-order prose. Version extraction changes and invalidate
  incompatible derived indexes/maps. T02A uses actual before/after-image node
  boundaries and a conservative single-letter alternative at the first prose
  word; general CSS visibility is verified when WebKit resolves it. Index schema2
  retains the exact v1 text-anchor ID when sentence boundaries are unchanged.
  Original annotations remain immutable. T02A retains its strict whole-index
  bijection rule and explicit Pride rejection. T02B separately proves complete
  source lineage for seven unannotated merges and creates source-v2 views only
  for unchanged annotated identities/ranges. Every old/new row and all historical
  exclusions remain accounted for. A measured iPhone/Mac word-granularity
  difference uses one typed native-word→two-old-word proof at an actual internal
  apostrophe, with raw DOM piece/quote ranges and complete word-list hashes.
  The actual current semantic index, annotation fields and accuracy targets are
  unchanged. The source-only Mac proof permits the next evaluation; it does not
  establish phone or alignment feasibility. See
  [drop-cap indexing](docs/decisions/drop-cap-indexing.md) and
  [source lineage](docs/decisions/source-lineage.md).
- A settled user page change while in read mode makes the first fully visible
  sentence the reading anchor. Opening a book, repagination, restoring a location,
  or programmatic movement must not create new reading progress by itself.
- If a verified reading page or chapter target has no fully visible indexed
  sentence, retain its validated raw locator for independent reading and leave
  the exact sentence unknown. Illustration/front matter and sentences longer
  than a page must not become invented precise anchors or unusable chapters.
- A selection action, **Continue from this sentence**, sets the anchor explicitly.
  The app infers a position from navigation, not eye movement or comprehension.
  Resolve the actual selected source range. Initial selection must fit within
  one indexed sentence; collapsed, stale, multi-sentence or unresolved selection
  prompts a narrower selection and leaves progress unchanged. Repeated quote
  text alone cannot establish which sentence the user chose.
  After the explicit sentence position is durably saved, briefly mark that exact
  sentence without moving the page and show an accessible saved-position
  confirmation. Failed/stale selections must not show success. This feedback
  leaves progress unchanged beyond the explicit selection event.

### R04 — Audio playback

- Play/pause; seek by time; skip backward/forward 15 seconds; select a chapter when
  metadata is available; and choose 0.75×, 1×, 1.25×, 1.5×, or 2× playback speed.
- MP3 without chapters remains usable through its timeline. M4B chapter metadata
  assists navigation but does not establish text correspondence.
- Continue audible playback when backgrounded/locked. Provide lock-screen and
  headset play/pause/seek controls and display title, duration, and elapsed time.
- Handle audio interruptions, route changes, and headphone removal. Do not
  unexpectedly resume after an interruption or after unplugging headphones.
- Store original-media timeline positions, not wall-clock listening duration.
  Playback speed does not change the alignment map.

### R05 — Alignment

- Transcribe audio locally with timing data, then align it to ordered EPUB text.
  Use unique textual anchors and constrained sequence matching to tolerate ASR
  errors, minor wording changes, and inserted front/back matter.
- Chapters and coarse progress may narrow candidates, but final correspondence
  requires text evidence. Repeated phrases must use surrounding context.
- Each mapping binds a sentence ID/source locator to an original audio interval,
  a confidence classification, and provenance. Distinguish matched,
  ambiguous/low-confidence, text-only, and audio-only regions.
- Map offsets remain on the source audio timeline through silence, decoding,
  resampling, and overlapping transcription windows. Do not remove silence and
  then use the shortened timeline for playback seeks.
- Reject backward/cross-chapter false matches and implausible jumps. Automatic
  matches progress monotonically through each corresponding region; gaps remain
  explicit. A sentence split across windows must not receive duplicate mappings.
- Do not extrapolate an exact sentence time over large gaps or use a global
  duration-to-text ratio. Local interpolation, if evaluated, stays within bounded
  verified anchors and must satisfy the same acceptance criteria.
- Local speech output is a replaceable evidence provider. The presence of word
  timestamp attributes does not establish exact voice boundaries; preparation
  may require a separately validated local timing/alignment engine. The tested
  Apple-timestamp route is not an accepted product route after T04's measured
  failure; the targets below remain unchanged. See the
  [feasibility record](docs/reports/alignment-feasibility.md). This measured
  constraint is not an owner decision to use a service or relax accuracy.
- The T04A local timing/continuity assessment also has no accepted route: its
  tested CTC policy fails development coverage, and typed internal continuity
  leaves all three pairs below95% on the unchanged-label comparison. Sentence
  continuity implements the clarified pause behavior but does not establish
  acoustic boundary accuracy. Any acoustic refinement needs separate bounded
  evidence, versioning, evaluation and physical-device validation. See the
  [local timing assessment](docs/decisions/local-timing-alternative.md).
- T04B's source-verified acoustic endpoint prototype also has no accepted route:
  the frozen full-book comparison reaches95% coverage for Oz while Alice/Pride
  remain below target. This motivated T04C's separate assessment of contextual
  ownership, bounded source/sequence rules and typed inferred continuity. No
  accuracy target or privacy requirement changed. See the
  [acoustic assessment](docs/decisions/acoustic-boundaries.md).
- T04C's bounded contextual-ownership/3-second continuity experiment also has no
  accepted route: its frozen current-source comparison reaches58/62 Alice and
  59/62 Oz/Pride; Alice remains below95%. Existing control lookups/seek times and
  all annotations remain unchanged. Additional quiet-point continuity lookups are
  reported separately. This numerical failure precedes app/phone integration;
  it does not prove that every on-device engine is infeasible. The next bounded
  assessment composes qualified source ownership with the unchanged acoustic-
  edge rule in one reviewed pipeline; an independent local English provider
  remains the fallback before a separately scoped service proposal. See
  [contextual association](docs/decisions/contextual-sentence-association.md).
- T04D's fixed source/acoustic composition reaches58/62 Alice and60/62 Oz/Pride;
  Alice still fails the unchanged strict fixed-moment95% gate. All eight remaining
  failures are leading timing edges, with first expected support74–351ms after
  manually marked sentence onset. No app/phone route is accepted. The owner
  confirmed accepting up to 0.5s highlight-transition delay on 2026-11-14. T04E's
  separately reviewed joint source/onset check reaches 56/62, 61/62 and 61/62 at
  1×, and 50/62, 58/62 and 61/62 at 0.75×. The current map remains a no-go:
  later exact checkpoints had hidden additional over-budget onsets. Original
  strict scores/annotations remain immutable. A new localized acoustic-onset
  policy evaluated in T04F also fails: strict development correspondence is
  9/11 Alice,5/6 Oz and8/11 Pride; joint source/onset at1× is7/11,3/6 and8/11.
  All36 cases completed, with all8 quiet checkpoints unmatched. These reused
  target-centered Mac excerpts do not establish held/full-book/phone behavior.
  T04G's upgraded compressed large-v3 Turbo/fresh-source experiment also fails:
  strict development is9/11 Alice,6/6 Oz and10/11 Pride; joint at1× is8/11,
  6/6 and9/11. All36 outcomes are available and all8 quiet checks unmatched;
  Alice has two premature next-sentence lookups. No complete route passes all
  rates; no app/phone route is accepted. T04H's public-only Mac phonetic
  assessment verifies its
  isolated runtime/assets but stops before any model/audio execution: a retained
  native raw-uncertain interval guarantees one of36 planned targets is unavailable
  under the intended policy, preventing the trial's zero-unavailable precondition.
  This prospective source-policy no-go is not phonetic accuracy or acoustic
  compatibility evidence. T04I replays all202 native seams with old-output byte
  identity:179 source-refined and23 unresolved. Its reviewed experimental derived
  rule keeps all raw provenance, with untimed + global unresolved seams absolute.
  Source refinement adds no timing/support and changes no qualification/admission;
  all original36 source-only prechecks clear the known availability blocker. The
  fixed public Mac phonetic trial executes/reproduces all36 cases, but only32
  are available. Strict development is10/11 Alice,5/6 Oz and5/11 Pride; joint
  source/onset at1x is6/11,5/6 and4/11, and no pair meets95% joint coverage at
  any supported rate. Four opaque targets and every original denominator remain.
  T04J's unchanged36-case support audit reproduces every closure/work result.
  All28 main anchors have qualified planned first-source representation and
  possible80% literal coverage, but inherited unqualified observation23 material
  blocks Pride003 until7204.78, beyond every supported-rate deadline (latest
  7201.114). This is an impossibility for the fixed source/admission recipe,
  independent of physical retiming, not evidence that all local engines fail.
  Other missing support traces to OOV/opaque projection or material/coverage
  cascades; causes of late physical estimates remain unresolved. A bounded
  source-replacement proof preflight precedes another candidate; raw owner or
  source mapping alone cannot qualify old material. No replacement rule or route
  is accepted. T04K's reproduced source inventory covers196694 original units,
  finding4476 source-corroborated literal correspondence candidates while
  preserving all native classifications/barriers. All20 old Pride003 blocker
  units have counterparts, yet the first fixed physical proposal begins110ms
  before its native admission. Correspondence alone is insufficient; a complete
  source/physical boundary and replacement relation, plus the separate known
  pronunciation/input blockers, must be assessed prospectively before another
  candidate. T04L's reproduced complete-transcript export preserves97347 words
  across105 observations, including5 words without timed origins. This establishes
  lexical exportability only; opaque context and original qualification/exclusions
  remain. Pinned public G2P assets are available for a prospectively reviewed
  pronunciation experiment. The frozen complete lexical preflight stops on4
  numeric words/10 incidences whose complete pronunciation sets exceed its
  256-alternative cap; no word is silently omitted. This is a preparation-capacity
  no-go, with no new model/audio run or accepted route. A general resource-bounded
  capacity/representation revision precedes G2P; operational source/physical proof
  constructors remain a separate prerequisite. T04M's reviewed experimental
  4096-per-number policy retains the global100000-record limit and clears the
  complete lexical preflight: all6303 words/97347 incidences,5880 numeric
  alternatives and82016 worst-case records. The reviewed pinned G2P worker
  produces all238 pending word outcomes and a complete82016-record lexicon; two
  fresh Mac runs and two exact checkpoint replays match all240 semantic artifacts.
  Independent complete-result review passes. This establishes bounded
  pronunciation preparation only, not spoken-pronunciation quality, acoustic accuracy, on-device
  cost or operational source proof. See the
  [pronunciation report](docs/reports/t04m-pronunciation-capacity.md) and the
  [joint source/physical assessment](docs/reports/t04l-joint-source-physical.md).
  The joint source/physical proof must retain the complete selected original ASR
  windows, every transcript word and transition frame, opaque identities and all
  original source alternatives. Native success alone cannot establish complete
  word/frame conservation or source correspondence. Branching paths with different
  lexical ownership partitions remain explicitly unavailable under the initial
  single-path importer; never select a favorable path or infer precise times.
  Decode/clock checks must account for original-timeline conversion and priming.
  Generated sample/relative-phase equality does not establish absolute player-clock
  identity or sentence-timing accuracy. The pinned compiler retains raw priors but
  inherits Kalpy0.10.5's0.01 probability floor in compiled costs; record and verify
  that effective behavior rather than claiming raw-value cost preservation. See
  [full-window intake](docs/decisions/full-window-physical-intake.md).
  Constructor reuse must preserve complete original predicates and alternatives,
  cancellation and the unchanged shared50-million-work-unit limit. Context indexes
  bind genuine immutable source/lexical graphs and complete-window uniqueness,
  including duplicates outside overlap, canonical barriers and opaque material.
  Measurement still reconstructs every fact; only validated performance accounting
  may differ. No caller flag, output admission or target time can qualify reuse.
  Completed source-plan validation may be reused only with constructor-issued
  bindings to the exact fully captured source, complete plan and catalog. Cover
  every reachable mutable record and container membership; caller hashes, copied
  dataclasses or flags cannot issue ownership. Keep first validation inputs stable,
  check bindings after the last callback before reuse, and fail closed for stale
  issued inputs. Unknown copies require full ordinary validation. Bound initial
  private input freezing by the current work limit, then check cancellation before
  normal validation; account for bounded startup cancellation latency. Charge real
  setup/current checks, expire ownership without retaining deleted book graphs,
  and preserve the original first-stage and shared limits. Initial setup overhead
  and actual-book capacity require separate evidence.
  Reproduced source catalogs may share immutable bytes only after both original
  files retain their expected fingerprints and complete exact byte equality is
  verified. A bounded streaming comparison must include all bytes, size and EOF;
  hash equality alone cannot replace it. Freeze expected bindings and limits
  before callbacks, recheck after the last callback, and return records from the
  verified immutable bytes. Keep complete source-plan parsing and all original
  predicates. Saving one buffer does not establish later preparation capacity.
  Fixed pairwise conflicts may be reused within one removal-only closure after a
  complete first sweep evaluates every initial claimant and all conflicting
  endpoints are removed simultaneously. Later deletion-only subsets cannot gain
  those conflicts. Dynamic coarse/absolute/unknown vetoes, restored geometry and
  relation dependencies must still follow every round's complete current state.
  Reuse must preserve every round's reasons, removals and final geometry with honest
  work accounting. Generated equivalence and new complete-book evidence are
  required; reuse alone does not establish fit within unchanged resource limits.
  Incremental dynamic state must begin with every original old-unit veto and
  modeled word, including unavailable, out-of-scope and opaque material. Qualified
  roots, native unit memberships and modeled word identities remain distinct.
  Losing the final supporting class restores unknown words; losing a relation
  restores the replaced old unit's geometry. Preserve exact merged unions and
  serialization, complete starting-snapshot reasons and simultaneous removals.
  Restore their effects for the next round, retaining the terminal stable round.
  Delta queries require a separate equivalence argument and validated exact-state
  checkpoint; no same-round propagation, output-based promotion or uncharged cache
  may replace those predicates. Final ledgers/maps still materialize completely.
  Implementation status, stopped scopes and measurements belong in the
  [T04N report](docs/reports/t04n-operational-joint-proof.md),
  [T04O capacity assessment](docs/reports/t04o-pride-preparation-capacity.md),
  [T04P retained-storage assessment](docs/reports/t04p-retained-plan-capacity.md)
  and task record. Generated representation measurements do not establish
  original-book or phone capacity. Releasing the obsolete source/plan probe
  earlier removes no probe live at the observed inventory stop. Earlier
  allocation and allocator reuse/retention may still affect later RSS; a capacity
  remedy is unestablished and a new complete proof scope is not justified by this
  evidence alone. Further retained-storage changes require separate equivalence
  and resource evidence; complete-book capacity requires new reproduction.
  No operational certificate/map/route is accepted. See the
  [source preflight](docs/reports/t04k-source-replacement.md) and
  [support audit](docs/reports/t04j-support-fates.md).
  The source/onset/seek targets and all annotations stay
  unchanged; deployment/private-transfer decisions remain separate. See the
  [source/phonetic result](docs/reports/t04i-source-uncertainty.md),
  [phonetic prerequisite](docs/reports/t04h-phonetic-timing.md),
  [upgraded-provider report](docs/reports/t04g-upgraded-local-provider.md),
  [localized-onset report](docs/reports/t04f-localized-acoustic-onsets.md) and
  [transition latency](docs/decisions/highlight-transition-latency.md).
- Confidence is evidence of correspondence, not a raw transcription probability.
  Calibrate thresholds on labeled development samples and evaluate separate
  held-out passages. Preserve timing resolution limitations in the report.

### R06 — Synchronization authority and switching

Maintain one progress coordinator with explicit event origin and revision/order.
There is one active authority, with independent raw reader/audio positions kept
for recovery. A canonical synchronized position exists only where a trusted map
supports it. Progress can move backward; it is not the maximum ever reached.

| Situation | Required behavior |
| --- | --- |
| Read mode, user settles on a page or chooses a sentence | Save that text anchor and its mapped audio resume target. Do not autoplay. |
| Tap **Listen** in a trusted mapped passage | Seek to the anchor sentence's start on the original audio timeline, then play. |
| Playback advances or the user seeks audio | Audio is authoritative. Save raw time and update its mapped reading sentence when trusted. |
| Tap **Read** | Pause audio, navigate to the mapped current sentence, and enter read mode. Retain exact paused audio time. |
| Resume listening after switching to Read without moving | Resume the retained exact audio time, avoiding replay of the sentence. |
| Read navigation occurs after the switch | The new text anchor supersedes that retained time. Listening starts at its mapped sentence start. |
| Reader follows audio programmatically | Update viewport/highlight without issuing an audio seek or a read-authority event. |
| Font/theme/layout changes | Preserve the logical anchor; do not infer a newly read passage. |

- Persist mode, raw positions, canonical sentence, pending resume target, and event
  revision together. Ignore stale async seek/navigation completions.
- While audio is paused in listen mode, browsing is an inspection preview and does
  not become authoritative until **Read** or **Continue from this sentence**.
- If preparation finishes after independent reading/listening, preserve both raw
  positions. Ask which position to adopt on the first synchronized switch; do not
  silently replace one with the other. Choosing the requested format's saved
  position opens that format directly, including at an unmapped position.
  Present synchronization recovery choices when the user requests a switch.
- In a gap or uncertain region, keep the actual active position and last trusted
  counterpart separately. Explain that synchronization is unavailable there.
  Do not silently resume at the last trusted counterpart or jump to the next match.
  Offer to stay in the current mode, open the other format at its separately saved
  position with a clear label, or explicitly choose a nearby trusted mapped passage.
- Automatic transcription/alignment retry is not a substitute for acknowledging a
  mismatched edition. A broadly incompatible pair enters `needsAttention`.

### R07 — Live sentence highlighting

- In listen mode with the reader visible, highlight the trusted current sentence
  and turn pages as necessary. Update from actual player time, including seeks,
  skips, and rate changes. Do not show word-level karaoke effects.
- Keep the current sentence highlighted through brief pauses within that sentence
  (owner-confirmed clarification). A versioned, bounded continuity rule may connect
  verified neighboring parts of the same sentence. Such continuity adds no source
  coverage or precise seek-start evidence and must remain distinguishable from
  original timed speech units. It must not bridge uncertain/excluded material,
  extra narration, or different sentences.
- Manual page browsing during playback temporarily suspends following, while
  audio retains authority. Show **Return to narration**. Choosing **Continue from
  this sentence** pauses playback and changes to read authority explicitly.
- Audio-only intros, silence outside a matched sentence, and uncertain spans have
  no live sentence highlight. Reacquire at the next verified mapping during
  ordinary playback without fabricating a reading location in the gap.
- Restore the correct position/highlight when returning from background audio.
  Do not render/update hidden reader pages for every playback tick.

### R08 — Persistence, deletion, and privacy

- Persist imports, raw progress, alignment metadata, job checkpoints, errors, and
  pipeline/schema versions locally. Store time with sufficient precision for
  sentence switching; never persist page number as the sole reading location.
- Save playback progress at least every five seconds while playing and immediately
  on pause, seek completion, mode switch, and lifecycle transitions when allowed.
  Save settled reading navigation promptly. Unexpected process death may lose at
  most the last periodic playback interval under normal writable-storage conditions.
- A bounded close result must retain ordering for accepted pending saves. If
  storage finishes later, a same-book reopen must respect that drain rather than
  allow an old write to overwrite a newer position. A close timeout must not
  fabricate the requested audio target as a completed native seek.
- Exclude regenerable decoded audio and scratch artifacts from device backup.
  Keep originals, essential state, and alignment data in app-owned persistent
  storage; document their actual backup policy. No app-level upload, analytics,
  accounts, or cross-device synchronization in v1. OS backup is a separate policy.
- Books/transcripts never enter routine logs or the repository. Diagnostics use
  local IDs, stage/error codes, durations, sizes, and aggregate metrics.
- Deletion stops active playback/work for that pair, removes all its app-owned
  media and derived data, and removes the library entry. Serialize deletion with
  worker commits so late callbacks cannot recreate artifacts. Preserve originals
  outside the app. Do not claim deletion erases existing OS backups.
- Changes to source fingerprints or incompatible processing versions invalidate
  derived maps. Reprocessing preserves user progress where it can be resolved;
  publish a replacement map only after validation.

### R09 — Usability, safety, and accessibility

- Main screens: Library; Add Pair/review; Preparation/status; Reader with compact
  player; full Player; and Pair Details for storage, retry, and deletion.
- Explain long preparation, missing models, unavailable synchronization, unsupported
  formats, corrupt data, low storage, and interrupted jobs with a recovery action.
- Label native controls for VoiceOver; support Dynamic Type in native screens,
  adjustable EPUB text size, adequate contrast, and non-color-only status cues.
  Avoid excessive VoiceOver announcements as live highlighting changes.
- Treat imported EPUB as untrusted content: bound extraction size/count and text
  processing, prevent archive path traversal, disable publication scripting and
  automatic remote resources, and constrain navigation to the publication.
  The current EPUB adapter serves the same canonical sanitized DOM to indexing
  and rendering, removing publication scripts/handlers and enforcing a restrictive
  content-security policy while trusted app navigator scripts remain available.
- Only request permissions required by the implemented file-based APIs. There is
  no microphone feature, so do not request microphone permission. Verify the exact
  Speech authorization behavior in the installed SDK/device rather than copying
  a live-recording sample's permission flow.

## 5. Architecture and alternatives

### Recommended: native app with local transcription and alignment

Use SwiftUI for the library/import/player UI, Readium Swift Toolkit as the
candidate EPUB parser/navigator, AVFoundation for playback and bounded decoding,
and Apple's SpeechAnalyzer/SpeechTranscriber as the first transcription candidate.
T05's initial storage implementation uses one versioned atomic Codable record
per pair behind a serial `LibraryRepository`, with separate persistent original
media and versioned index/transcript/map files. This is an implementation choice
for the small personal library, replacing the initial unvalidated SwiftData
candidate; SwiftData can remain a later repository implementation if needed.
The storage/recovery checks validate this choice independently of alignment
accuracy. [Durable library plan](docs/plans/2026-11-16-durable-library.md).

Readium offers publication parsing, locators, and navigator tools rather than a
complete app. Its locator and decoration facilities are candidates for durable
navigation and sentence highlighting; exact source-range fidelity is a spike
deliverable. [Readium getting started](https://readium.org/swift-toolkit/latest/documentation/readium/getting-started/),
[navigator highlights](https://github.com/readium/swift-toolkit/blob/develop/docs/Guides/Navigator/Highlights.md).

Apple documents on-device transcription, model downloads, file input, and timing
attributes. These establish useful primitives, not proven audiobook alignment
accuracy or throughput on the target phone. Check runtime hardware/locale support
and model availability. [SpeechAnalyzer overview](https://developer.apple.com/videos/play/wwdc2025/277/),
[file analysis API](https://developer.apple.com/documentation/speech/speechanalyzer).

### Alternatives

| Approach | Benefit | Cost / decision |
| --- | --- | --- |
| Another local speech engine behind the same adapter | Could improve accuracy or device behavior without content uploads. | Larger models, dependency/license, storage, and profiling work. Evaluate only if Apple's engine fails the evidence gate. |
| Local acoustic alignment after verified text correspondence | Could refine timing without replacing the entire transcription stage. | Bound model input and alignment work; validate acoustic support, silence, source identity and mismatch rejection separately. A forced text/audio fit alone is not proof of a correct book match. |
| Service-based transcription/alignment | Could remove phone compute limits and offer another model. | Upload time, private content handling, cost, retention, reliability, and a backend. Owner accepts a pivot in principle; scope it separately if justified. |
| Chapter anchors plus proportional estimates | Cheap baseline for experiments. | Insufficient for the required sentence precision; not an acceptable implementation. |

### Component boundaries and pipeline

Implementation sequence: T10 produces standalone full/compact transport sharing
one listening session. T11 composes that compact transport alongside the Reader
under its shared progress authority, preserving R09's final screen placement
without a second same-pair writer. T14 completes background/remote behavior.

```text
Files picker -> ImportService -> app-owned source files + library record
EPUB -> PublicationService -> original text/locators + normalized sentence index
Audio -> AudioDecoder -> bounded PCM windows -> TranscriptionProvider
Sentence index + timestamped transcript -> AlignmentEngine -> validated map
Map + user/player events -> ProgressCoordinator -> reader/player + persisted state
PreparationCoordinator -> cancellation, checkpoints, stage progress, map publication
```

- `PublicationService`: open/navigate publications; extract ordered text; resolve
  sentence source ranges; apply one live decoration. Wrap toolkit-specific APIs.
- `AudioPlayer`: playback, original timestamps, seeks, rate, route/remote events.
- `TranscriptionProvider`: consume bounded original-timeline audio ranges; emit
  finalized timed transcript segments and recoverable/fatal errors. Hide model APIs.
- `AlignmentEngine`: pure, deterministic matching over indexed sentences and timed
  segments; return map, gaps, confidence evidence, and validation diagnostics.
- `PreparationCoordinator`: serial work orchestration and atomic checkpoints.
- `ProgressCoordinator`: authority/event reduction and coordinated side effects;
  handle stale events and feedback suppression explicitly.
- `LibraryRepository`/artifact storage: transactional small records, versioned files,
  integrity checks, and recoverable cleanup. UI work stays on the main actor;
  expensive extraction, decoding, transcription, and matching do not.

Matching may use a separate compact projection containing the exact ordered
sentence IDs, resource hrefs and original words, plus the EPUB fingerprint and
current source-index identity. It must have its own explicit format kind/schema;
it is not a full source snapshot. Keep original rendering ranges and reversible
source mappings in the publication index/full snapshot. Preserve the existing
input size guard and matching semantics; reject incompatible provenance before
reuse. The Mac component assessment in [D05](docs/reports/d05-native-preparation-capacity.md)
measures this boundary separately from full transcription and phone capacity.

### Core stored concepts

| Concept | Required information |
| --- | --- |
| BookPair | ID, display metadata, relative source paths, source hashes, format/duration/chapters, job/map state, timestamps. |
| Sentence | Stable ID within an indexed publication, spine/resource order, original text, normalized tokens, reversible source ranges, locator/context. |
| TranscriptSegment | Original audio start/end, finalized text/token timings at available resolution, window ID and engine/model/locale provenance. |
| AlignmentMap | Source fingerprints, schema/pipeline versions, ordered sentence/audio spans, confidence evidence, explicit gaps, validation summary. |
| PreparationJob | Pair ID, stage, window checkpoints, elapsed work, last safe output, cancellation/pause state, structured error. |
| ReadingSession | Authority/mode, raw reader locator, raw audio time, last trusted synchronized sentence, pending resume target, event revision, updated time. |

Document exact interfaces and artifact schemas during the feasibility tasks; do
not freeze speculative API signatures in this initial product plan. Use bounded
audio windows with small overlap, deduplicate by source time, and incrementally
persist results. Avoid whole-book quadratic sequence alignment and whole-file PCM
materialization. Validate deterministic ordering, bounds, hashes, and versions
before exposing a map to the synchronization coordinator.

## 6. Preparation states and recovery

Import has separate `staging -> validating -> committed` states; cancellation or
failure cleans staging. A committed pair has a preparation state:

```text
notPrepared -> queued -> extracting -> preparingAudio -> transcribing
             -> aligning -> validating -> ready | readyWithGaps | needsAttention
active stage -> paused | interrupted | failed
paused/interrupted/failed -> resume/retry from last valid checkpoint
cancel -> notPrepared (source files and independent progress retained)
delete -> cancel work/playback -> remove artifacts -> remove entry
```

Cancel clears partial processing outputs for a new job. If an older valid map
exists during reprocessing, keep it usable until an atomic replacement succeeds.
Checkpoint manifests must distinguish a committed complete window from an
incomplete write; recovery discards only incomplete/corrupt work. Unsupported
content/model absence does not trigger endless retries. Resource or authorization
errors leave independent reading/listening available when those inputs are usable.

Apple's continued-processing tasks can be terminated by the system and require
progress reporting; any later integration must preserve foreground/resume
correctness. [Apple background task documentation](https://developer.apple.com/documentation/BackgroundTasks/BGContinuedProcessingTask).

## 7. Acceptance criteria and feasibility gate

These are proposed engineering targets, not measured results. The owner has not
specified a maximum preparation time; measure first and review the result.

### Alignment proof before full implementation

#### Approved one-book development demonstration

The owner approved a narrow development demonstration on 2026-11-16 to connect
the existing preparation, EPUB navigation and sentence mapping to actual audio
playback. It may proceed before the full feasibility gate below. Use Alice's
complete saved transcription; regenerate its map with the existing Swift pipeline
and the publication index from the same platform. No retranscription, label edits,
new alignment algorithm or Python benchmark/controller work is required.

The demonstration must display **Experimental alignment**, retain unmatched
lookups and real source/audio provenance, and never fill gaps with percentage
matching. Demonstrate actual playback, sentence highlighting and both-direction
switching with the authority rules in R06. User reading actions must be explicit;
programmatic following must not seek audio. A map opening successfully establishes
compatibility, not correspondence accuracy: the current algorithm has known
accuracy failures. This prototype does not establish a production-ready route or
waive the multi-book, accuracy, physical-device or resource targets below.

Keep this implementation small: reuse completed checkpoints, Readium, AVPlayer
and a pure progress coordinator. Full library/import/persistence polish, remote
controls and larger-book optimization remain later backlog work. Preserve the
unfinished feasibility evidence without making its test framework a prerequisite
for this demonstration.

#### Approved experimental app workflow after the demonstration

After confirming Alice playback, highlighting and both switches on the phone,
the owner approved checking the supplied long private pair first, then building
durable storage, two-file import, recoverable preparation and the library/UI
workflow. Full long-book preparation follows that recovery-capable workflow;
reader/player improvements follow. T05–T08 may proceed experimentally before the
full feasibility gate. Keep alignment labelled experimental and gaps explicit.
Do not interpret this sequencing exception as accuracy or production acceptance.

The initial long-book check covers complete native source/matching indexing,
reader navigation and audio playback/seeking, with numeric time/memory evidence.
It does not transcribe the whole audiobook, establish correspondence, or replace
the later physical long-run/accuracy/latency checks. Private media and source text
remain local and excluded from Git/logs. See the
[large-book check plan](docs/plans/2026-11-16-large-book-check.md).

During the owner’s subsequent phone absence, native long-book component capacity
work on the Mac may proceed after import-UI implementation/review while actual
Files-picker acceptance remains pending. This concerns the supplied private
pair, not the parked historical prototype. Component measurements/fixes do not
establish full transcription, phone resource fit or alignment accuracy.

#### Full feasibility gate (unchanged)

The owner-confirmed 0.5s highlight-transition delay is assessed separately from
strict fixed-moment accuracy. T04E reports exact mappings, permitted pending
onset transitions and map/render latency separately, with unchanged source-first,
literal word-coverage, seek, negative and adversarial checks. No timestamp padding or label
edits are permitted. The budget is wall-clock delay at each supported playback
rate; original-media maps remain unchanged. Actual phone display latency is still
required. Detailed rules: [transition latency](docs/decisions/highlight-transition-latency.md).

- Use at least three legally available matched English pairs, spanning both MP3
  and M4B. At least one is an 8+ hour audiobook. Include natural introductions,
  multiple chapters, silence, and repeated language.
- Label at least 60 held-out sentence anchors per pair spread across beginning,
  middle, end, and chapter boundaries. Keep threshold-tuning samples separate.
- On sampled main narration, at least 95% of anchors per pair at every supported
  rate must jointly have correct source correspondence and onset delay within
  0.5 wall-clock seconds, including rendering. Source correspondence is an exact
  trusted lookup or the narrowly defined pending-empty onset in T04E's contract;
  the latter remains distinct from an actual trusted mapping at that instant.
  Wrong, ambiguous, other unmatched and over-budget anchors count as failures.
  At least 95% of joint-success anchors have expected-sentence seek-start error
  of at most two original-media seconds against manual ground truth. Report
  denominators and distinct sentence counts. Preserve original strict fixed-moment
  accuracy and trusted-mapping timing scores separately; a later exact sample
  cannot hide a late onset, and withholding matches cannot conceal poor coverage.
- Include adversarial samples for repeated phrases, mismatched books, omitted
  prose, audio-only introductions, and transcription errors. No trusted
  wrong-chapter/wrong-book match in this fixture suite; document failures rather
  than weakening tests. This is a test criterion, not a universal accuracy claim.
- Complete the long pair on the physical target phone with bounded working data
  and without a resource crash. Measure transcription/matching time, total elapsed
  time, real-time factor, peak app memory (and available system observations),
  scratch/persistent storage, thermal state, and battery impact with charging
  conditions reported. Demonstrate one interrupted/resumed run.
- Verify exact sentence locator restoration and highlighting on EPUBs with inline
  markup, repeated text, Unicode, and a changed text size.

If targets fail, diagnose and attempt a bounded local improvement, then record a
go/no-go decision using the same held-out data. If local processing remains
inadequate, compare another local engine or prepare a service-pivot proposal with
data flow, privacy/retention, costs, and equivalent evaluation criteria. Do not
spend the main UI milestones assuming alignment will eventually work.
An unsupported provider or reproducible benchmark failure is valid evidence for
this decision: T03 may finish with a documented no-go result so that T04 can assess
alternatives. A failed experiment never establishes a feasible processing route
or unlocks the main app milestones.

### Functional and reliability acceptance

- **A01:** Import valid EPUB+MP3 and EPUB+M4B; reject invalid/protected content
  clearly; cancellation/space/provider errors leave no committed partial pair.
- **A02:** Complete preparation, pause/resume, cancel/retry, and resume after process
  termination; checkpoints retain original timestamps without duplicate spans.
- **A03:** Read, switch to Listen, advance playback, switch to Read, and reopen the
  app at corresponding sentences. Repeat backward and across chapter boundaries.
- **A04:** Resuming audio without intervening reading navigation retains its exact
  paused time. Page changes and explicit sentence anchors update the next seek.
- **A05:** During visible playback the correct sentence is highlighted and pages
  follow. Browsing suspends following; Return to narration restores it. No seek
  feedback loop occurs from a programmatic page change.
- **A06:** Gaps/mismatches show unavailable synchronization and never silently seek
  across them. Independent modes retain their actual positions.
- **A07:** Playback survives screen lock/backgrounding, responds to remote controls,
  and handles interruptions, headphone removal, and playback-rate changes.
- **A08:** Typography/orientation changes and app restart preserve logical anchors;
  late async events cannot overwrite a more recent position.
- **A09:** With models installed and imported files local, airplane-mode preparation,
  reading, playback, highlighting, and switching work without content uploads.
- **A10:** Delete during preparation/playback and relaunch: no resurrected artifacts
  or orphan active tasks; originals outside the app remain intact.
- **A11:** Large-file operation does not scale memory with decoded audio duration;
  low-space/thermal/system-expiration failures preserve valid progress.
- **A12:** Native screens pass accessibility checks; reader text sizing and live
  highlights remain usable in light/dark themes without excessive announcements.

## 8. Delivery and evidence

The implementation sequence and completion record live in [TASKS.md](TASKS.md).
T01 must establish the actual Xcode/SDK, dependency, signing, and device setup;
its evidence will be recorded in `docs/decisions/platform.md`. Later feasibility
reports must distinguish simulator/unit checks from physical-phone measurements.
The reported phone OS is owner-provided until verified on the connected device.
No accuracy or preparation-time result is established by this product spec.

The cited documentation supports candidate platform capabilities. The matching
algorithm, quality thresholds, reader-anchor behavior, storage design, and
architecture above are project proposals to validate, not claims made by those
sources. Preparation duration and energy cost remain unmeasured by design.
