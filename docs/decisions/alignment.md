# T04 sentence alignment plan

Status: current Apple-timestamp route assessed no-go; alternative on-device timing
comparison complete. Depends on committed T02 (`2558d89`) and T03 (`a521100`).
The approved product contract is SPEC §7. T04 closes as a measured no-go experiment;
its accuracy gate failed. T04A tracks acoustic timing; main UI work stays gated.

## Approach

Use unique text anchors to select a bounded book region, then sequence matching
between reliable anchors. Preserve T02 sentence IDs and T03 original audio times.
The alternatives are whole-book dynamic programming (unbounded work for long
books) and a new neural/embedding model (extra deployment/model requirements
before simple text matching has been evaluated). Start with anchored local matching.
A monotonic anchor chain is evidence of local correspondence, never permission to
interpolate audio times through missing text or skip unmatched narration.

Keep the matcher in a separate `BookSyncAlignment` package target. Its input is
source sentence IDs/normalized words and complete timed transcription runs. A
run may hold several words: tokenize its text for matching while retaining one
original timing/reference, without inventing separate word timestamps.

Execution within the single T04 task/commit:

- [x] Define versioned evaluation labels and alignment/map contracts. Labels bind
  exact source fingerprints, distinguish development/held-out data, and record
  human-listened sample time, expected source sentence ID and sentence start.
  Main-narration anchors remain the coverage denominator even when unmatched.
- [x] Add matching normalization and adapters retaining T02 IDs and T03 timing-run
  references. Check punctuation, Unicode, contractions, multiword timing runs,
  malformed input, and round-trip provenance validation.
- [x] Index unique fixed-length word anchors; verify full tokens after hash lookup.
  Select monotonic local chains with explicit ambiguity/resource limits. Use
  bounded sequence matching between anchors, retaining only evidenced word/run
  correspondences. Test repeated text, wrong books/chapters, ASR errors, omitted
  prose, introductions, silence, and long final-chapter positions.
- [x] Assemble immutable sentence/time records and lookups. Preserve gaps and
  uncertain output, prevent competing or reversed trusted locations, and test
  source IDs against actual indexed EPUB fixtures.
- [x] Add a reproducible local evaluation harness and independent annotation input.
  Evaluate at least three matched English pairs covering both audio formats, one
  complete 8+ hour pair, and at least 60 held-out main-narration anchors per pair.
  Never use the same ASR timings as their own manual timing ground truth.
- [x] Measure the Apple full pipeline on the target phone, including runtime/memory,
  recovery and source locator correctness. Assess unchanged SPEC thresholds:
  >=95% correct trusted sampled-main-narration mappings, >=95% of trusted anchors
  within two seconds, and no trusted wrong-book/chapter match in the adversarial
  suite. Tune on development labels only. If needed, perform one bounded local
  improvement and rerun held-out data before documenting go/no-go.
  Outcome: all three pairs fail the coverage target. The bounded improvement is
  a Mac rerun; no new phone result is claimed for it or for WhisperKit.
- [x] Run appropriate checks, update TASKS/report, obtain independent exact-change
  review, and make one detailed T04 commit only after acceptance.

## Evidence boundaries and experiment history

T03's eight-hour transcript is a development resource, not a labeled evaluation
set. It has 3.40% explicit overlap gaps; raw context remains available. Alignment
may use additional source context to resolve boundaries, but any refinement must
be separately versioned and verified. A synthetic pass cannot establish real-book
coverage, manual timing error, phone performance or a feasible route.

The owner selected public-domain samples. Alice (MP3), Oz (M4B), and Pride (M4B,
over ten hours) are staged, with actual phone-exported source sentence indexes.
All three raw transcripts completed on the phone (205 windows). V5 matching and
serialized-map reopening passed on the phone for all three. A fresh Pride
experiment completed after a thermal pause and agent-operated command-line
recovery: approximately 29 minutes 35 seconds by device completion versus host
start clocks, with completion collected after 34 minutes 27 seconds. This is
successful preparation/resume evidence, not proof of fully automatic recovery.
All three public mapped development anchors also restored their actual EPUB
highlights through font resizing and reopening on phone and simulator. Full
measurement limits are in the [interim report](../reports/alignment-feasibility.md).
Source identities and acquisition notes are in the fixture directory's SOURCES.md.

An ASR-independent local listening workspace has twelve development and 68
held-out moments per pair. All 36 development labels are complete. Independent
listening led the owner to correct five earlier-context selections; a subsequent
blind exact-target voice/quiet check classified six pauses. Original, corrected
and separately voice-reviewed snapshots and results remain preserved. The reviewed
v5/pipeline-v2 result is 26/28 main moments correct, two voiced Alice misses,
zero wrong sentences, and no false map on eight audio-only checks. All 26 trusted
starts satisfy two seconds. This development result is below 95%; it is not a
held-out feasibility result. See the [interim report](../reports/alignment-feasibility.md).

The conservative first held-out candidate preserved the two voiced edge misses
without padding. It was frozen at 2026-11-13 17:34:28 UTC in ignored
`LocalReports/T04-HeldOutCandidate1/manifest.json`, with exact source/executable/
configuration, raw checkpoint/source identities and sampling/exclusion inputs;
see the report for its manifest hash. That archived candidate remains unchanged.
Historical development exclusions include every formerly labeled
source sentence, even after corrections or role changes. Exact-target PCM preview
assets preserve pauses, and a prospective reserve pool is declared before labels
or scores so sixty distinct main sentences and two main boundary anchors remain
required. All base and reserve labels are now complete, with independently
reviewed minimal reserve prefixes. Combined Alice/Oz/Pride sets retain82/93/77
checks,62/62/61 distinct main sentences, and two main boundary sentences per pair.
Pride has62 main moments across61 distinct sentences; both moments of its repeated
sentence remain in the denominator. Every consumed negative is retained, and
historical development collisions remain excluded with provenance.

The first frozen candidate scores53/62,57/62,56/62 correct main moments. Its single
bounded seam improvement was separately frozen before the unchanged-label rerun
and scores56/62,58/62,57/62. All three still fail95% coverage. Trusted-start timing
passes separately, and the bounded improvement adds two Oz quiet false matches.
No product synchronization route is accepted. Original exports, immutable input/
source snapshots and both score sets remain preserved; private media stay outside
Git. See the report for exact hashes, timing/negative denominators and limitations.

The completed alternative timing-engine assessment used development-only public
excerpts on the Mac and did not justify that configuration. Its scope, pins,
results and the next T04A acoustic-timing experiment are recorded in
[local-timing-alternative.md](local-timing-alternative.md). This comparison does
not change SPEC targets or establish an on-device pass from Mac results.

## Interim checks (not task acceptance)

The token/index, versioned labels, bounded edit matcher and unique-context window
matcher have focused synthetic checks. The window matcher requires at least 15
unique-anchor words, including one contiguous 15-word verified run, a unique
monotonic chain and no competing substantial run.
It retains exact token correspondences; only a unique bounded edit path with at
most 25% edits can contribute additional words between anchors. These confidence choices were evaluated on development data only; the exact
versions and configuration are retained in the first-candidate freeze. V5 trims uncertain overlapping anchor edges only
when both source/audio coordinates are local (less than five words); it allows
up to 512-word gaps with imbalance at most max(64, audioGap/2). Inserted credits
receive no evidence when their edit alignment fails the separate 25% rule.

Sentence assembly admits complete original timing units inside stitched/media
bounds. The original v2 source-consensus resolver refined adjacent exclusions using at least
fifteen consecutive shared source/audio words, six complete timing units per
observation, context on both sides and <=125 ms timing agreement across all shared
context. Current v3's separate outer-context/local-cut rules are described in the
post-failure experiment below. Partial,
ambiguous, untimed or excessive context retains the raw fallback. Pipeline v2 and
assembly v2 preserve all unresolved raw exclusions globally, dropping complete
intersecting units before recomputing evidence. At least 80% of a sentence's source words and its first word must be
evidenced. A unit crossing source sentences cannot provide either sentence's
precise start. Spans retain original half-open times; gaps and unmatched source
IDs are explicit. Competing/reversed map assignments fail validation.

The public preparation harness passed three physical-phone tests: actual source
index identity, cancellation before source access, and cancellation after native
ASR output with interruption evidence and empty scratch storage. The latter
regression failed when its report write was deliberately omitted, then passed
when restored. Mac annotation checks initially covered four dataset-builder cases,
seven manual-label/export cases and three read-only HTTP range cases. Save-tool
recovery expanded the Node model/app suite to thirteen checks. Independent
review findings in browser persistence and atomic book switching were fixed and
re-reviewed. Automated browser layout/playback verification was initially unavailable
because the browser host was unavailable and the native browser bridge timed
out. The owner exercised playback and export in the three revised pilots. Native
Firefox automation later verified the synthetic save/retention/reload/correction
flow and restoration of the real unfinished form; see the interim report.

## Provisional artifact contracts

`AlignmentMap` payload schema 1 binds both file SHA-256 values, source index
signature, provider signature, exact raw checkpoint identity, duration,
normalization/stitching/matcher/assembly/pipeline versions, ordered sentence
starts with matched/total word counts, and original timed spans. Decode requires
expected provenance and the actual source index, validates IDs/order/bounds, and
derives gaps/unmatched IDs. Encode and decode share a 64 MiB publication limit.

Label schema 2 requires `annotationProtocol`: `fixed-moment-v2` for human
listening or `synthetic` for author-created fixtures. Human sample time is fixed;
the selected source sentence must contain that moment. Main narration also has
a manual sentence start. Audio-only/text-only anchors and explicit gaps remain
negative evidence. Declared eligibility checks metadata; it cannot prove that a
human listened. Held-out evaluation requires disjoint development IDs/timestamps.

The first Alice development export used the older context-first UI and produced
one correct target mapping out of twelve. Its original exports and result are
retained. Independent rechecking confirmed cue confusion for Alice001: the old
selection belonged to the earlier context. Other legacy answers were not promoted
as ground truth; the replacement development review is now complete. The revised default starts exactly at the target, separates earlier
context playback, and preserves legacy selections/start marks as unconfirmed.
Changing a label or unchecking confirmation removes export eligibility. Original
browser storage is preserved under a separate key; old label schemas are rejected.

The CLI hashes and snapshots exact evaluated label bytes with each staged map and
report. Reports distinguish development/held-out splits and do not turn a pilot
or a source-evidence count into a feasibility claim. Complete measurements and
remaining acceptance work: [alignment-feasibility.md](../reports/alignment-feasibility.md).

## Post-failure bounded experiment

All three unchanged held-out sets have now been evaluated with the first frozen
candidate. Correct coverage is53/62 Alice,57/62 Oz and56/62 Pride; timing passes
separately, and every pair fails95% coverage. The complete initial result is
preserved in the report and ignored first-candidate evaluation directory.

Execute the single bounded seam-resolver experiment described in the report:
shared exact source context with a new two-second outer context heuristic,
unchanged125ms agreement over the nearest2+2whole-unit closure at the actual cut,
original timestamp/ownership/gap safeguards, separately versioned/frozen candidate.
Retained development performance is unchanged26/28. Rerun every original held-out
positive and negative anchor once, without relabeling or relaxing criteria.
Afterward record the evidence-based local-route decision and compare a further
local-engine approach or scoped service proposal if still inadequate.

The single bounded rerun is complete:56/62Alice,58/62Oz,57/62Pride correct, still
below95% for every pair. Five main moments recovered and two new Oz quiet false
positives appeared. Timing passes separately. Current-route no-go is recorded;
The separate local-provider excerpt assessment is also complete: WhisperKit
small.en scores23/28 main and one quiet false map, with no adapter offset bug.
It does not justify phone/full-book integration of that configuration. No further
threshold tuning on these same results is planned. Source/map contracts remain
experimental; downstream product work requires an accepted feasible route through
T04A. Independent full exact-change review found no material findings; final
documentation corrections and review evidence are recorded with the task commit.
