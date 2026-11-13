# T04 alignment feasibility — no-go record

Status: **tested Apple-timestamp route is no-go under unchanged targets**.
T04's experiment and alternative local excerpt assessment are complete, with full
independent review. The first candidate and its single bounded improvement
both fail held-out coverage; this does not prove all local processing infeasible.
Main application milestones remain gated by SPEC §7. Physical preparation,
development calibration and the held-out results below have separate evidence
boundaries; timing success does not establish sufficient correct coverage.

The alternative local-engine assessment is isolated from the app and uses public
development excerpts on the Mac. Its23/28 main result and one quiet false map
do not justify integrating that configuration. Pins, offline controls, complete
results, comparison limitations and the next acoustic-timing experiment are in
[local-timing-alternative.md](../decisions/local-timing-alternative.md). It does
not establish a new feasible route or request additional owner listening labels.

This report preserves the experiment chronology. Early development/intake
sections describe their state at that stage, including pending labels, unconsumed
scores and not-yet-run jobs. They do not request further owner work or override
the completed results in **Bounded rerun and current-route decision**, the
alternative-engine decision record, or **Task closure and next gate** below.

## Inputs and preparation

The owner selected public-domain evaluation pairs. Sources, exact file hashes,
recording editions, MP3 concatenation and licensing notes are in
[SOURCES.md](../../BookSyncTests/Fixtures/Alignment/SOURCES.md). Full files and
transcripts stay under ignored `LocalReports/T04-PublicSamples/` and app-owned
storage. Phone sentence indexes use the same protected Readium resources and
sanitized source IDs as T02.

Device: iPhone 15 Pro, iOS 27.2. All 205 raw windows completed, covering both
formats and a complete recording over eight hours. These original-timeline
durations come from native source sample counts, and differ slightly from
container metadata.

| Pair | Format | Original seconds | Complete windows | Completed-window decode + analyzer seconds |
| --- | --- | ---: | ---: | ---: |
| Alice | MP3 | 10045.962449 | 34 | 218.426 |
| Oz | M4B | 13501.214000 | 46 | 353.094 |
| Pride | M4B | 37414.450794 | 125 | 1176.183 |

The last column sums measured successful-window work, excluding canceled work,
setup, cooling and user interaction. Initial fresh Alice and Oz benchmark
invocations took 219.566 and 354.824 seconds. Pride's retained invocation records
total 1216.166 active seconds across three thermal pauses (after 5, 30 and 69
windows), cancellation after 115 windows, and final completion. This is not total
wall time including cooling. Checkpoints were reused, with unchanged-prefix
validation; final raw scratch storage was empty.

The maximum recorded ASR test-process resident peak was 410.188 MiB across
retained invocations. It excludes the separate OS speech service. Battery readings
were 90% with charging state 2; this is not an energy/battery-drain measurement.
Raw overlap boundaries remain conservative explicit gaps, not fabricated timing.

## Physical matching baseline (assembly/pipeline v1)

`unique-context-bounded-v5`, complete-unit assembly v1, original-media window
admission v1. The physical `PublicAlignmentTests` suite passed all three tests
with no skips/failures, including complete raw inputs, actual EPUB source IDs,
serialized map reopening, hashes, early cancellation and unsupported-mode rejection.

| Pair | Matching seconds | Verify/index seconds | Evidence sentences / all source sentences | Map bytes |
| --- | ---: | ---: | ---: | ---: |
| Alice | 0.500 | 0.901 | 1566 / 1890 | 452841 |
| Oz | 0.750 | 1.027 | 2139 / 2528 | 599983 |
| Pride | 2.262 | 2.839 | 5446 / 6695 | 1575969 |

Matching includes validated checkpoint reads, stitching, matching and assembly.
Verification/indexing includes EPUB export, fingerprints and normalized source
index construction. Map encoding/reopening and publication are additional work.
The standalone matching test-process resident peak reached 617529344 bytes
(588.922 MiB), a process-lifetime maximum including preceding books and native
publication validation. It is not isolated matcher allocation. Thermals were
nominal during this run; battery remained 90% while charging.

Source evidence counts include non-narrated front/back matter and captions in
their denominator. **They are not correct-sentence coverage.** Oz had one tiny
final window wholly excluded by stitching; Pride retained three ambiguous
windows. These remain misses if independently sampled main narration lands there.

### Fresh foreground preparation with host recovery

A separate, initially empty Pride namespace completed all 125 windows and
published a validated map. The phone paused for thermal pressure after 103
checkpoints. After five minutes of cooling, the first command-line resume request
failed; its cause was not captured. The controller restored normal BookSync.
The agent repeated the launch from the Mac successfully, without owner or phone
screen interaction. The final invocation retained those 103 checkpoints and
verified 105 unchanged windows, including two processed before its deliberate
stop/resume probe. Collected scratch storage was empty. Replaying the collected
checkpoints through the Mac pipeline revalidated their checksums and map contract;
the single existing Pride development pilot still mapped correctly (0.339 seconds).

The device completion timestamp minus the original host start was about **29
minutes 35 seconds**, including cooling and host recovery. This is approximate:
host and phone wall clocks were not independently compared. The host detected
completion at **34 minutes 27 seconds**, including delayed collection while other
checks ran. Do not treat that detection delay as active preparation time or a
normal 15-second polling error. Completed-window decoding/analysis totaled
1164.447 seconds; final matching took 3.167 seconds. The maximum recorded app
process resident peak was 452.750 MiB; OS speech-service memory remains unmeasured.
Maximum decoded scratch storage was 19844096 bytes, checkpoints 18580080 bytes,
and the map 1575969 bytes. Battery readings moved from 90% to 80% with charging
state 2; this was not a controlled battery or energy test.

Exact inputs, source/build snapshots, original failure/timeline and collected
artifacts remain in ignored `LocalReports/T04-UnattendedPride/` and
`LocalReports/T04-UnattendedPride-Recovery/`. The latter's
`verified-observations.json` distinguishes raw-report facts from the prototype
controller's counters. This demonstrates successful preparation and checkpoint
recovery with agent help. **It does not establish fully automatic unattended
recovery.** Review found unexercised general recovery-controller limitations in
cooling, cumulative attempt budgets and prior-state/deadline validation. The
prototype is retained as experimental evidence and must not be reused as a
general recovery controller without fixing those findings. Its completed-job
attach/collection/restore branch was reviewed before use. The app's DEBUG-only
foreground awake lease is bounded to two hours; normal BookSync was restored
after testing with all experiment flags disabled and its idle timer enabled.

## Independent labels and development pilots

The annotation workspace uses only original audio, native EPUB text/IDs and
predeclared sample times. It contains twelve development and 68 held-out moments
per pair. The [annotation guide](alignment-annotation-guide.md) explains the
fixed-target protocol, backups and separation of development/held-out data.

The initial Alice schema-1 development set scored 1/12 correct target mappings,
with nine trusted predictions, three unmatched and eight wrong-sentence results.
This result and original files were retained. The context-first player began
twelve seconds before the target without a crossing cue. Independent rechecking
confirmed that Alice001 had been labeled from earlier context; the remaining
original selections have not been assumed correct or incorrect. They remain
pending individual target review. Legacy records are preserved, not silently
promoted or corrected using matcher predictions.

The revised player starts at the fixed target and separates earlier context.
The owner independently checked one schema-2 development anchor per pair:

| Pair | Correct target mapping | Absolute sentence-start error |
| --- | --- | ---: |
| Alice | 1 / 1 | 0.281 seconds |
| Oz | 1 / 1 | 0.363 seconds |
| Pride | 1 / 1 | 0.339 seconds |

These are three development pilots, not a feasibility estimate.

### First expanded development exports (November 13)

The owner reviewed the three development sets. The first expanded exports
contained 29 confirmed checks: Alice 9, Oz 8, Pride 12. The draft retained five
other selections as unconfirmed; Oz008 and Oz012 were absent. At that stage the outstanding
development IDs were Alice002/006/011 and Oz002/004/008/012. Subsequent exports
completed all 36 checks; the exact historical snapshot remains unchanged. Original
files were left unchanged; exact bytes, hashes, jobs and results were snapshotted
under ignored `LocalReports/T04-Development-20261113T142757Z/`.

All exported labels passed schema/protocol, native index/media identity and
predeclared sample-time checks. The freshly built CLI evaluated unchanged v5
maps against the exact label snapshots:

| Pair | Exported checks | Main narration | Correct trusted | Unmatched | Wrong sentence | Trusted starts within 2 seconds |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Alice | 9 | 9 | 7 | 2 | 0 | 7 / 7 |
| Oz | 8 | 7 | 6 | 1 | 0 | 6 / 6 |
| Pride | 12 | 11 | 10 | 1 | 0 | 10 / 10 |

The two audio-only checks correctly remained unmatched. No text-only or explicit
negative intervals were supplied in these exports. Correct-main coverage is
77.8%, 85.7% and 90.9%, keeping all four unmatched main anchors in the denominator.
Every trusted match was within one second of its manual start; maximum errors
were 0.756, 0.664 and 0.481 seconds respectively. These are incomplete development
observations, not held-out accuracy or a go/no-go result.

Three misses are near original ASR timing edges: Alice009 is 0.149 seconds after
its last evidence span; Alice012 and Oz011 are 0.140 and 0.767 seconds before
their first spans. Their source sentences have otherwise complete word evidence.
Pride003 falls inside the conservative raw-window overlap exclusion near 7200
seconds; its first-word evidence is withheld. These diagnostics identify current
withholding behavior, not grounds to change an owner's label. No timestamps,
label roles, evaluator tolerances or confidence thresholds were changed to turn
these misses into successes.

At that stage development diagnosis still preceded candidate selection. The
completed review and subsequent candidate freeze are recorded below; at least
sixty distinct held-out main-narration anchors per pair remain required. No
held-out labels or scores have been consumed.

### Subsequent Alice export and save-tool repair

The next Alice export contains all twelve development checks. Its exact
snapshot and unchanged-v5 evaluation are retained under ignored
`LocalReports/T04-Development-AliceComplete-Nov13/`: 7/12 correct trusted main
anchors, three unmatched and two wrong-sentence results; 7/9 trusted starts are
within two seconds. Newly confirmed Alice002/006/011 retained their previous
source selections/start marks. Those three discrepancies require independent
target checking; no annotation has been corrected using model predictions.

The owner then reported silent failures saving Oz008/Oz012. Native Firefox
inspection found the validation error at the top of the page, out of view from
Save. The current Oz008 start was 8224.522 seconds, after its fixed target by
approximately 32 milliseconds. The failed entry was not retained when navigating.
The raw start and selection were preserved unchanged as an unconfirmed draft;
34 already confirmed browser entries (Alice12/Oz10/Pride12) were backed up.

The revised client displays and focuses save errors beside Save, retains raw
unfinished selections/start fields/notes, and keeps them separate from verified
label exports. Draft schema/storage key 3 preserves existing v1/v2 backups;
exported label schema and all timing/coverage criteria remain unchanged. Marking
the playhead no longer rounds a valid boundary start beyond the fixed target.
Review also caught an invisible autosave-failure warning and source buttons
enabled during asynchronous restoration; focused regressions failed, then
passed after both fixes. The combined Node model/app checks pass all 13 tests;
Python builder/server checks pass all seven. Native Firefox synthetic checks
verified visible rejected-save feedback, retention through navigation/reload,
and successful corrected save. The real page was reloaded with its 34 confirmed
entries preserved and Oz008's original unfinished fields restored through the
UI. File-picker JSON import could not be completed by automation; raw-form and
legacy migration logic were checked separately. All client fixes received
independent follow-up review before copying assets to the live workspace.

At that stage Oz008/Oz012 still needed listening/confirmation and a fresh export;
the owner subsequently completed both. This repair is not T04 acceptance.

### Complete development inputs and bounded seam refinement

All three schema-2 development exports now contain twelve checks. The owner
independently reported words heard at five fixed targets, identified earlier
context selections, and updated Alice002/006/011 and Oz002/004. Original exports
and their original scores remain retained. Source selections/start marks were
changed by the owner, without proposed matcher answers. The comparison snapshot
is ignored `LocalReports/T04-SeamComparison-20261113T163535Z/`, including both
original/corrected label bytes, hashes, jobs and results.

The new source-consensus boundary resolver is a development experiment using
unchanged v5 matching confidence. It requires at least fifteen consecutive book
and audio tokens shared by both adjacent matches, complete timing units in both
observations, at least six distinct units per side, and sufficient complete
context on both sides of the nominal and chosen cut. The 125 ms per-unit timing
agreement bound was chosen on development evidence: Pride's seam had fourteen
consecutive shared words at 100 ms and twenty-six at 125 ms. Chosen boundaries
are original left-unit ends/right-unit starts. Partial units, unmatched inserted
tokens, wrong source regions, disagreement, untimed expanded context, excessive
work and tied best cuts retain the raw fallback. Every admitted unit must respect
the selected book cut; there is no timestamp shift, clipping or span padding.

Pipeline v2 caches adjacent matches. Assembly v2 retains original unit token
positions and filters the union of **all unresolved raw exclusions** before
recomputing coverage and first-word confidence. Independent review identified a
three-window case where a later refined seam could otherwise reclaim an earlier
expanded exclusion. The regression failed before this fix and passed afterward;
the reverse direction and removal of non-first words below 80% coverage also
pass. Retained work is bounded to one million units/two million token positions,
512 supporting context tokens per seam, and 100,000 supplied exclusions.

| Pair | Original labels, v1 correct/main | Same labels, v2 correct/main | Owner-corrected labels, v2 correct/main | Corrected v2 unmatched / wrong |
| --- | ---: | ---: | ---: | ---: |
| Alice | 7 / 12 | 7 / 12 | 9 / 12 | 3 / 0 |
| Oz | 6 / 11 | 6 / 11 | 6 / 11 | 5 / 0 |
| Pride | 10 / 11 | 11 / 11 | 11 / 11 | 0 / 0 |

The same-label comparison isolates the algorithm change: it recovers Pride003
and does not explain the separate label corrections. On the corrected but not
yet voice-reviewed exports there are 26/34 correct trusted main-labeled moments,
eight unmatched and zero wrong sentences. Both audio-only checks remain
unmatched. All 26 trusted starts are within two seconds. **Coverage is below the
unchanged 95% target.** These development files are not held-out gate evidence.

Physical v2 `PublicAlignmentTests`: three passed, no failures/skips. New native
maps were collected and checksummed; the original native baseline was archived
before replacing local copies.

| Pair | Source-consensus cuts selected | Matching seconds | Source evidence / all source sentences |
| --- | ---: | ---: | ---: |
| Alice | 11 | 0.628 | 1592 / 1890 |
| Oz | 12 | 0.932 | 2161 / 2528 |
| Pride | 52 | 2.984 | 5562 / 6695 |

Cuts selected and source evidence are diagnostics, not measured accuracy. The
standalone physical matching process resident peak was 626507776 bytes
(597.484 MiB), including earlier publication/index work; OS speech-service
memory is not measured. ASR was reused, not rerun for this comparison.

### Exact-moment listening diagnosis

Some unmatched labels may identify speech following a pause rather than speech
present at the exact target. A bounded Mac decoder check compared original
AudioDecoder windows with independently decoded FFmpeg excerpts. Best RMS-envelope
offsets in three 18-second comparisons were +30, -70 and -50 ms. This does not
establish iOS or browser seeking accuracy or prove any label wrong. The sandboxed
probe failed with an audio-format exception; the same binary succeeded with
authorized system access. No production decoder change was made, and the precise
system-service cause was not established.

A descriptive Oz008 pilot used two decode paths, each cut into 0.25-second and
one-second PCM WAVs at the unchanged target. Input/producer/clip hashes and exact
sample conversions were independently checked; starts were within one sample of
their declared target. The page showed no decoder identities, ASR or book text
and requested no label changes. The owner's answer: both short clips are silent,
and both longer clips have initial silence. This supports treating this one
moment as a pause in a separate reviewed set, while preserving its original
exported role and score. It is not evidence that all other unmatched points are
silent or that browser seeking is correct.

The owner completed the same blinded descriptive check for the other seven
unmatched moments. Both decode paths began with voice for Alice009 and Alice012;
both began quietly for Alice011 and Oz002/004/011/012. Together with Oz008,
this identifies six pauses independently of ASR predictions. Original and
owner-corrected exports remain unchanged. A separately hashed reviewed set changes
only those six roles to audio-only, preserving all other source selections,
manual starts and sample times. This is development data-quality review, not
held-out tuning or automatic relabeling from matcher output.

| Pair | Reviewed main moments | Correct trusted | Unmatched / wrong | Audio-only negatives / false matches | Trusted starts within 2 seconds |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alice | 11 | 9 | 2 / 0 | 1 / 0 | 9 / 9 |
| Oz | 6 | 6 | 0 / 0 | 6 / 0 | 6 / 6 |
| Pride | 11 | 11 | 0 / 0 | 1 / 0 | 11 / 11 |

The reviewed development result is **26/28 main moments (92.9%)**, with two
voiced Alice misses and no false match on eight audio-only moments. All 26 trusted
starts satisfy two seconds. Alice alone is 9/11; this does not meet the 95% target.
The two voiced edge misses remain misses. Padding spans by 150 ms would also
admit a confirmed quiet Oz moment, so no such padding or evaluator tolerance was
introduced. Reports retain original, corrected and independently voice-reviewed
results separately under ignored `T04-SeamComparison-20261113T163535Z/`.

### First held-out candidate and annotation safeguards

The conservative v5 matcher with source-consensus pipeline/assembly v2 is the
first candidate for held-out measurement. It preserves the known two development
misses; this selection is not a feasibility decision. The candidate was frozen
before consuming held-out labels at 2026-11-13 17:34:28 UTC. Ignored `LocalReports/T04-HeldOutCandidate1/manifest.json` records
exact source/configuration, executable, source/media/index/raw checkpoint hashes,
development snapshots and sampling plan. Its SHA-256 is
`71beb4fd52df68931f1c6c668ab44bfb785571d6356415642ffe20c182b92108`.
The source archive has 102 files, and the matching binary is copied alongside it.
Later task-status/annotation evidence updates do not retune this frozen candidate.
Independent read-only review verified the manifest hash, all 102 archived source
hashes, executable, input/media/evaluation/exclusion/checkpoint hashes and recorded
configuration; no material finding remained. Annotation tool fixes, historical
union, reserve rules and current task/report/guide evidence were also reviewed.
This is a candidate handoff review; final exact-change review before the eventual
T04 task commit remains required.
Matching and confidence choices must remain fixed during this evaluation. The one bounded
post-failure local improvement allowed by SPEC remains available.

All historically labeled development source IDs and times remain excluded,
including the original context-first Alice selections and later corrected or
silence-classified selections. Their union has 23 Alice, 13 Oz and 11 Pride
sentence IDs, and twelve sample times per pair. The exclusion-only schema-2
files are disjointness inputs, never accuracy ground truth. CLI held-out jobs
must snapshot those union files as `developmentLabels`; using just the reviewed
accuracy labels would lose earlier exposed sentence IDs. The listening UI also
uses the bound historical exclusion sidecar to reject overlapping exports.

The unchanged base plan contains 68 held-out moments per pair. A prospective
reserve pool is declared before any held-out labels or scores: 64 uniform offsets
at `(i + 0.81) / 64`, plus round-robin selected chapter starts +16/+32/+48 seconds.
Use only the shortest prefix needed to reach sixty distinct, disjoint main
sentences and at least two main chapter-boundary anchors. Include every eligible
main label in the consumed prefix; never select using matcher success. A quiet
moment may be a negative check, but does not satisfy the sixty-sentence minimum.

Exact-target PCM previews are generated from bounded original-media excerpts,
with initial quiet preserved and no normalization, silence removal or time shift.
Each first frame is at most one sample before its fixed target, with media,
producer, PCM and clip hashes recorded. Short 0.25-second clips distinguish a
pause from speech following it; five-second context identifies a voiced sentence.
The original player remains available for earlier context and manual start marks.
All 204 fixed targets have 408 WAV assets (34,289,952 bytes total); live HTTP
range/header checks passed for every asset. Three original-media excerpts and
short PCM crops were independently reproduced byte-for-byte. Native Firefox
loaded the updated page, retained twelve confirmed Alice development answers,
and showed Held out with 68 samples, zero confirmed labels and both exact players.
This verifies page restoration/rendering and media metadata, not listening accuracy
or audible playback. No answers were entered or changed by that check.
These assets show no ASR, predicted sentence or predicted start. Dataset and draft
IDs stay unchanged; previews are a separately bound sidecar. This reduces a
specific annotation ambiguity; it does not establish browser or iOS seek accuracy.


### Alice held-out intake and eligibility-only reserves

The owner supplied the complete 68-entry Alice held-out export. Its exact bytes
(SHA-256 `f4b4199ae51591e47f03c2dd37fb2ae462b26e10cd4752f443df9679a3199580`)
are retained under ignored
`LocalReports/T04-HeldOutAlice-Intake-20261113T182026Z/`. Independent read-only
review confirmed all frozen task IDs/times/strata, schema/protocol, source/media
identity and valid manual starts. It contains **52 distinct main sentences and
16 audio-only moments, with zero main chapter-boundary anchors**. No historical
development source IDs or times overlap. Every base task is present, but this
set does not yet satisfy sixty distinct main sentences and two main boundary
anchors. No Alice accuracy score or predicted match has been consulted.

A separate Alice reserve workspace uses the 76 targets in the frozen prospective
pool, unchanged and in their declared order. It does not alter the owner's
working Oz/Pride page, base dataset, draft storage or original exports. The page
shows the shortest uniform prefix needed to bring 52 distinct main sentences to
sixty, followed by the shortest boundary prefix needed to obtain two distinct
main boundary sentences. Initial quiet, duplicates and uncertain entries never
satisfy those minimums. Every eligible checked main anchor in a consumed prefix
stays in the eventual denominator. This requires at least eight new uniform
main sentences and two boundary sentences; quiet or duplicate targets can require
more fixed samples, selected solely by metadata eligibility.

Reserve drafts record a monotonic consumed-task history when playback begins,
fields are captured or an answer is saved, independently of current answers,
pending fields or Clear. Clearing an answer leaves an unanswered place
in the consumed prefix, including after reload. A sentence historically exposed
in development remains a checked raw selection, but does not count toward
eligibility; reserve exports retain it in `excludedDevelopmentAnchors`, outside
the scoring `anchors`, and keep it in the draft. It is never relabeled audio-only.
Optional `reserveProtocol` export metadata records the base-label hash, consumed
IDs and whether the eligible prefix is complete. Draft schema remains 3 with an
additive `reserveConsumed` field; original base-page drafts are unchanged.

Focused regressions failed before fixing historical-source collisions,
Clear/reload retention of saved and unfinished/played-only targets, and immediate
playback autosave-failure warnings; all 26 Node checks now pass. Python builder,
preview and server checks pass all eleven. Independent read-only follow-up review
found no remaining material issues, verified the staged source/asset hashes,
76 frozen targets and all 152 preview hashes/headers, and approved serving the
separate local workspace. Live HTTP checks passed for the custom page, distinct
dataset, reviewed scripts and all 152 WAV range/header requests. No reserve-page
browser/playback check is claimed.

The reserve UI is an annotation-only change after the first candidate freeze.
The frozen executable, matcher/configuration and source/checkpoint inputs remain
unchanged. All three base exports have now been received as recorded below.


### Oz held-out intake and reserves

The owner supplied all 68 Oz base labels (SHA-256
`fe024204ef82a0af8ce06f3321f4b8dea5a6c83eff5ad5d51e7dce9398465f77`).
The exact export and metadata checks are snapshotted under ignored
`LocalReports/T04-HeldOutOz-Intake-20261113T184710Z/`. All task IDs, sample times,
strata, media/native-index identities and start constraints match the frozen
plan. There are **46 distinct main sentences, 22 audio-only moments and zero
main chapter-boundary anchors**, with no duplicate main sources or historical
development source/time overlap. The base set is complete but does not yet meet
eligibility; no Oz accuracy score or predicted match has been consulted.

A separate Oz reserve workspace at `http://127.0.0.1:8771` uses the same reviewed
prefix UI and the exact 76 prospectively frozen targets, with 46/0 baseline counts
and unchanged 60/2 minimums. At least fourteen new distinct uniform main sentences
and two main boundary sentences are required; quiet, repeated or previously
exposed sentences can require more of the fixed prefix. Its separate dataset,
browser storage and export names preserve Alice's reserve page and the active
Pride base page. The frozen matcher, input hashes and original exports remain
unchanged. Independent read-only review verified the intake, provenance, pool
order, media/index/exclusion bindings and all 152 clip hashes/headers, with no
material findings. The unchanged annotation suite passed all 26 Node checks;
the actual Oz dataset starts at `reserve-001` with a 46/0 baseline. Live HTTP
checks passed for the page, scripts and all 152 WAV range/header requests. No
browser/audio playback verification is claimed. This is eligibility-only
preparation, not accuracy evidence.


### Pride held-out intake and reserve preparation

The complete 68-entry Pride base export is retained under ignored
`LocalReports/T04-HeldOutPride-Intake-20261113T193621Z/`, SHA-256
`a8f72dd7e6b11953071a8509642fdd231ce82e240abc3987d3f354020d8fd3dc`.
It contains **54 distinct main sentences, 14 audio-only moments and zero main
boundary anchors**. Frozen task IDs/times/strata, schema/protocol, source/media
identity and start bounds validate, with no duplicate main sentence or historical
development overlap. No Pride accuracy score or predicted match was consumed.

Its separate reserve page at `http://127.0.0.1:8772` uses the same reviewed UI,
54/0 baseline, unchanged 60/2 requirements and the exact 76 targets in the frozen
prospective pool. It requires at least six new distinct uniform main sentences
and two main boundary sentences, with more targets revealed only for eligibility.
All three original exports and existing pages remain unchanged; the candidate is
still frozen and T04 remains incomplete. Independent read-only review found no
material issues after verifying intake, corrected metadata, provenance, exact
pool order, media/index/exclusions, staged UI and all 152 clip hashes/headers.
The actual Pride dataset starts at `reserve-001` with a 54/0 baseline. Live HTTP
checks passed for its page/scripts and all 152 WAV range/header requests; all
three reserve-page URLs were reachable. No browser/playback check is claimed.
The annotation guide now collects all three reserve-page links. Matching accuracy is deferred until eligible label
sets and consumed-prefix checks are complete.


### Alice reserve completion and eligible combined snapshot

The owner completed fourteen reserve checks: twelve uniform targets followed by
the first two +16-second boundary targets. They contain ten main sentences and
four audio-only moments. The original reserve export SHA-256 is
`ec9f2b5bd3023d02f243163a4f43c0ba055549cae5eb30c0e456fa815e28b26b`.
The consumed-prefix metadata accounts for every saved target; no checked sample
or negative was discarded. No historical development selections were excluded.

The retained combined snapshot is ignored
`LocalReports/T04-HeldOutAlice-Eligible-20261113T195231Z/`, with 82 total samples:
**62 distinct main sentences, 20 audio-only checks and two distinct main
chapter-boundary sentences**. Required beginning/middle/end strata remain present.
Combined label SHA-256:
`ceece213d5245c1146ce14b624ecdee0ecb0f7b9a2461460ea77bca677bc06ef`.
Original base and reserve bytes are preserved alongside the combined labels,
intake report and complete historical development-exclusion file. Alice now
meets declared label-count/disjointness metadata requirements; this is not an
alignment accuracy result or acceptance decision. Its evaluation job is prepared
but not executed. All three initial candidate evaluations will use the frozen
executable and unchanged criteria before any bounded improvement is considered.
Independent read-only review verified every raw/base/combined hash, identity,
native source ID, time/start constraint, stratum, development exclusion and merge,
with no material findings. It also checked minimality: the sixtieth distinct main
sentence is first reached at uniform target twelve, and the second distinct main
boundary at boundary target two. The reviewed UI independently confirms 62/2
completion from the exported metadata, retaining all fourteen consumed samples.
No matcher was called. Oz and Pride reserve labeling remains in progress.

The ignored local intake helper rejects Python optimization before inputs or
writes, so its assertion checks cannot disappear under `-O`. Its automatic checks
cover prefix contiguity and final eligibility; independent prefix-minimality
review remains required for subsequent intakes. Already consumed samples must
never be silently discarded after edits.


### Oz reserve completion and eligible combined snapshot

The owner completed twenty-five Oz reserve checks: nineteen uniform targets and
six boundary targets (the four +16-second moments, then the first two +32-second
moments). These add sixteen main sentences and nine audio-only checks. The raw
reserve SHA-256 is
`5b07d955587665c2c37fd436ab60d49eacf94fdb2838ceae3fe0312646986342`.
Combined snapshot: ignored
`LocalReports/T04-HeldOutOz-Eligible-20261113T200351Z/`, combined labels SHA-256
`9dfe2a48fbe9a3fb6946724c1a8621640b2248a5f19681e98bce15ccc6cbc9e5`.

All 93 samples are retained: **62 distinct main sentences, 31 audio-only checks
and two distinct main boundary sentences**. Required strata, source/media/index
identity, exact predeclared times, valid starts and historical disjointness pass.
No historical selections were excluded. Independent read-only review confirmed
the hashes, complete merge and shortest nineteen-uniform/six-boundary prefixes,
with no material findings. The reviewed UI also confirms completion at 62/2,
retaining all twenty-five consumed samples. This establishes declared metadata
eligibility only; no matcher or accuracy comparison was invoked. The frozen
candidate evaluation job is prepared but not executed. Only Pride reserves remain
pending; original exports and live pages remain unchanged.


### Pride reserve completion and all-label intake

Pride's nine reserve checks contain eight main moments and one audio-only check,
using the minimal seven-uniform/two-boundary prefixes. The combined snapshot is
ignored `LocalReports/T04-HeldOutPride-Eligible-20261113T200848Z/`: 77 samples,
62 main moments across 61 distinct source sentences, fifteen audio-only moments,
and two distinct main boundary sentences. The repeated source sentence is
consistent with two targets 2.295 seconds apart and manual starts 69.6 ms apart;
both moments remain in the denominator. Independent read-only review verified
all input/merged hashes, source identities, manual constraints, disjointness,
strata and prefix minimality, with no material findings. Combined labels SHA-256:
`cd93d78657ec9b8183b6b2025604311b8779f646e1a20a45c8b5c6691965f350`.
All owner listening work is complete; no further labels are currently requested.

### First frozen held-out evaluation

The unchanged first-candidate executable evaluated all three exact combined
snapshots after full media, raw-checkpoint, source, executable, label and
historical-exclusion hash verification. All jobs exited zero and published exact
label/exclusion snapshots with immutable maps/reports under ignored
`LocalReports/T04-HeldOutCandidate1-Evaluation/`. `preflight.json` precedes scoring;
`initial-evaluation-summary.json` retains the complete initial result.

| Pair | Correct / main moments | Correct coverage | Unmatched / wrong | Trusted starts <=2s / trusted | False audio-only / negative moments |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alice | 53 / 62 | 85.5% | 8 / 1 | 53 / 54 | 3 / 20 |
| Oz | 57 / 62 | 91.9% | 5 / 0 | 57 / 57 | 5 / 31 |
| Pride | 56 / 62 | 90.3% | 6 / 0 | 56 / 56 | 6 / 15 |

**All three fail the unchanged 95% correct-coverage target.** Trusted-start timing
passes separately (98.1%,100%,100%). Correct-start median/p95 errors are
0.257/0.705 seconds,0.182/0.889 seconds and0.124/0.430 seconds respectively.
Matching took 1.033/1.342/3.917 seconds in concurrent Mac jobs, not new phone ASR
runs or isolated performance benchmarks. Independent read-only recomputation
matched every score, percentile, negative count, snapshot hash and version.
The frozen Mac maps are semantically identical to the previously collected
physical-phone maps for all three books. This connects the evaluated mapping
data to the native result without claiming a fresh phone run.

Failure diagnosis retains the labels unchanged. Eleven unmatched targets fall
outside spans of an already trusted source sentence. Six other withheld starts
sit inside unresolved raw-window exclusions. Two first-word differences are
`You’re` versus `You are`, and a missing image-alt dropcap `W` in the native source
text `HEN Jane...`; the latter is confirmed by the actual EPUB markup. Alice's
one wrong result selects the immediately preceding sentence in the same chapter
near its endpoint. Several negative targets lie inside coarse original ASR word
ranges. Neither a sentence-start metric nor a text match proves voice at an exact
quiet target. No label roles, target times, manual starts or scoring tolerances
were changed after scoring.

### Single bounded post-failure improvement

The one experiment changes source-consensus seam resolution only. Matcher,
normalization, first-word/80% assembly confidence, raw timestamps, labels and
lookup semantics stay fixed. Resolver `cut-local-source-consensus-125ms-v2` and
pipeline `cut-local-source-consensus-window-admission-v3` separate shared textual
context from timing agreement at a chosen cut. Context still needs fifteen
consecutive verified book/audio words, complete units and bounded work. A new
**experimental two-second outer context allowance** admits textual context with
moderate cross-window timing differences. This heuristic is not established as
safe by SPEC's separate manual sentence-start target.

The nearest two whole source-side units before and after the actual chosen cut
are selected before timing filtering, in both observations. Every touching whole
unit, including transitively connected different multiword partitions, must
retain the unchanged 125 ms timing agreement. A bounded queue visits each unit
once and each shared token at most twice per candidate cut. The selected cut can
lie on one side of the nominal clock boundary. Original unit ends/starts,
non-overlap/source ownership, untimed vetoes, ambiguity/tie fallbacks, cancellation,
resource caps and global unresolved exclusions remain enforced. No interval is
padded, shifted or inferred through silence.

Authored regressions reproduce remote context outliers, immediate-unit disagreement,
a cut after nominal, an excessive context outlier and staggered multiword
partitions. Removing transitive closure must make the new partition test fail.
The change is informed by initial held-out failure diagnosis; it is not fresh
blind calibration. Retained development labels remain26/28 correct, zero wrong,
all26 trusted starts within two seconds and no false map on eight negatives.
No threshold sweep or held-out candidate-2 evaluation occurs before a separate
source/configuration/executable freeze. Independent timing-edge, contraction and
source-image extraction limitations remain visible in the unchanged evaluation.


### Bounded rerun and current-route decision

Candidate 2 was frozen at2026-11-13 20:36:12 UTC in ignored
`LocalReports/T04-HeldOutCandidate2/manifest.json`, SHA-256
`82f0faaa1be0c632f332114b98655dccae915acf8ba2d7919421abe0cc38282f`.
It binds the102-file source archive, executable, configuration, unchanged
positive/negative labels, historical exclusions, raw inputs and development
results. Independent source/test review found no remaining material issue before
freeze. Full Mac verification passed123 tests; the iOS Release build passed.
The transitive-closure regression failed with discovery deliberately disabled,
then passed after exact source restoration. Candidate 2 was not rerun on the
physical phone; this is not claimed as a new native-device result.

All three unchanged jobs exited zero and published under ignored
`LocalReports/T04-HeldOutCandidate2-Evaluation/`. Independent recomputation
verified all configuration/provenance/hash bindings, byte-identical label and
exclusion snapshots, metrics and exact prediction changes.

| Pair | Correct / main moments | Correct coverage | Unmatched / wrong | Trusted starts <=2s / trusted | False audio-only / negative moments |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alice | 56 / 62 | 90.3% | 5 / 1 | 56 / 57 | 3 / 20 |
| Oz | 58 / 62 | 93.5% | 4 / 0 | 58 / 58 | 7 / 31 |
| Pride | 57 / 62 | 91.9% | 5 / 0 | 57 / 57 | 6 / 15 |

The change recovers five main moments without losing a previously correct main
moment: Alice held012/held033/reserve004, Oz held046 and Pride held039. It also
adds two Oz quiet false positives, held019 and reserve013, each inside an
original ASR word range. All other wrong/negative results remain unchanged.
Correct-start median/p95 errors are0.260/0.705,0.184/0.889 and0.127/0.430 seconds;
trusted timing success is98.2%,100%,100%. Matching took0.901/1.368/4.116 seconds
in concurrent Mac jobs. These timings are exploratory and exclude fresh ASR.

**Decision: no-go for the tested Apple transcription-timing route.** Every pair
still fails95% correct coverage, and additional quiet false positives prevent
presenting the seam experiment as a validated synchronized-product default.
V3 remains an explicit failed feasibility experiment with versioned artifacts;
neither candidate is accepted for product synchronization. No further threshold
sweep on these labels is planned. All local processing is not declared infeasible.
The subsequent WhisperKit development-excerpt assessment also failed to justify
that configuration:23/28 correct main moments, one quiet false map, and no
adapter offset error. Its complete scope and provenance are in the linked
alternative decision record. T04 closes as a documented experiment/no-go decision;
T04A tracks local acoustic timing, and the downstream feasible-route gate remains
unsatisfied. This decision does not claim that every local approach is infeasible.

## Regression and review evidence

- Pure tests cover token boundaries/Unicode, unique context, wrong/repeated
  chapters, sparse shared phrases in mismatched books, inserted credits,
  substitutions, omissions, duplicated ASR words, resource limits/cancellation,
  complete timing-unit admission, explicit gaps, map compatibility/order and
  evaluation denominators/negative intervals.
- Device/desktop Pride initially exposed sub-sample decoded EOF rounding
  (about 19 microseconds). A focused regression failed, then passed when admission
  was restricted to original media bounds. Original run timestamps are never
  shifted or clipped; crossing runs remain unmatched.
- Four synthetic CLI integration checks exercise exact label snapshots,
  immutable output, changed-source rejection and old-schema rejection. Omitting
  the label write caused the snapshot test to fail; restoring it passed.
- Independent read-only review caught material issues in overlapping-context
  confidence, sparse shared phrases, report byte limits, explicit gap scoring,
  browser persistence/book switching, confirmation invalidation and unattended
  ownership/cancellation/foreground handling. Fixes were checked in follow-up
  reviews. Those incremental reviews preceded the final full-change review below.
- Final full Mac checks:123 tests passed, covering publication, core, audio,
  alignment and CLI artifact publication. Latest Node label/export/app checks:
  26 passed; Python builder/server/preview checks: 11 passed, including exact-clip WAV
  transport and existing range/path protections. Project ownership and whitespace
  checks passed. Retained logs: `T04-FinalMac.log`, `T04-FinalNode.log` and
  `T04-FinalPython{Builder,Server,Preview}.log`. The final v3 Release build passed
  (`T04-BoundedReleaseBuild.log`, exit0). DEBUG experiments are excluded from that build.
- Latest complete physical suite: 55 tests passed (91 passing executions including
  parameterized cases),
  5 intentional private/model skips, no failures or runtime warnings. The public
  opt-in enabled source export, native cancellation and map checks. All three
  public map/label anchors also navigated to and highlighted the actual source
  text, retained it through font resizing, and restored it after reopening.
  No phone screen interaction was needed.
- Full simulator regression before the new composition test: 50 passed,
  9 intentional skips. The subsequent focused reader suite passed both methods
  (5 parameterized runs): EPUB 2/3 authored fixtures and all three mapped public
  sentences. The latter is a locator/highlight composition check using development
  pilots, not additional independent accuracy evidence. Retained bundles:
  `T04-PhoneFinalPublicSuite.xcresult` and `T04-MappedReaderSimulator2.xcresult`
  under ignored `LocalReports/`.
- With assembly/pipeline v2, the complete phone suite again passed 55 tests
  (91 passing executions), with five intentional private/model skips and no
  failures. The simulator reader suite passed both methods/all five parameterized
  runs with no skips. New native maps and unchanged, explicitly selected human
  development-001 pilots were used for locator/highlight composition; the full
  development accuracy set was not replaced by these subsets. Bundles:
  `T04-SeamPhoneFull.xcresult`, `T04-SeamSimulatorReader.xcresult`. The first phone
  attempt did not launch while locked/later unreachable; the retry passed after
  the owner unlocked it. Public/private/model flags were disabled afterward and
  the phone returned to normal BookSync with idle-timer suppression off.
- Browser automation was initially unavailable; owner pilots exercised the revised
  player/export flow. Native Firefox automation later verified the save-tool
  recovery flows above on synthetic data and restored the real unfinished form.
  Independent review found no material issues in the new
  map-driven reader check. Final independent read-only review covered all 63
  proposed code/test/configuration/documentation files with no material findings
  or unreviewed scope. Documentation status and server-restart corrections were
  checked in follow-up review before the task commit.

The adversarial suite is bounded evidence, not a universal guarantee that shared
quotations or arbitrary mismatched books can never produce a false match.
Initial confidence choices were selected using development evidence and recorded
in the first-candidate freeze. The single bounded improvement explicitly used
first held-out failure diagnosis, then reran unchanged labels and criteria; it
was not a fresh blind calibration. Both measured results remain failures.

## Task closure and next gate

All three eligible held-out sets, preserved candidate freezes, unchanged-label
rerun, negative/adversarial results, physical long/resumed preparation and source
locator checks have been evaluated. Correct coverage failed the product gate.
T04 acceptance is the reproducible experiment and explicit go/no-go decision;
its completion does not establish an accurate synchronized app.

Full exact-change review passed with no material findings; the documentation
corrections received follow-up review. The single detailed T04 task commit records
verification, review outcome and limitations. No further owner listening is
currently requested.

T04A assesses a local acoustic alignment stage after verified book correspondence.
Its configuration must be frozen before evaluating development inputs, and any
future end-to-end route still needs the unchanged three-pair accuracy/adversarial
gate and physical offline/long/resumed resource evidence. T05 stays blocked until
that route is established. The existing reader restoration/highlight evidence
remains a source-location result, not proof that unsuccessful timing maps are fit
for synchronization.
