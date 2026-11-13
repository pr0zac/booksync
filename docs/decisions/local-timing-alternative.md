# T04 alternative local timing assessment

Status: T04A is a measured no-go for an accepted processing route. Neither the
tested WhisperKit nor CTC configuration is selected for app integration. Typed
same-sentence continuity implements the owner's clarified pause behavior as an
experimental contract, but does not repair the failed coverage gate. See
[alignment-feasibility.md](../reports/alignment-feasibility.md) for that decision.
The owner prefers on-device processing and has completed all requested labels.
No more listening work is requested for this comparison.

## Candidate and constraints

Assess WhisperKit's English `small.en` model first. The official Swift package
supports iOS and exposes word timing, local model folders and array-based input.
These APIs make it a candidate for the existing bounded-window adapter; they do
not establish audiobook accuracy or phone resource use. The repository formerly
named WhisperKit now resolves to Argmax's Swift SDK. Sources:
[SDK](https://github.com/argmaxinc/argmax-oss-swift),
[configuration](https://github.com/argmaxinc/argmax-oss-swift/blob/main/Sources/WhisperKit/Core/Configurations.swift),
[word timing implementation](https://github.com/argmaxinc/argmax-oss-swift/blob/main/Sources/WhisperKit/Core/Text/SegmentSeeker.swift).

The SDK's ordinary file-loading mode loads a whole file before inference. Its
batch file path can load multiple inputs before the configured worker limit
applies. This experiment therefore passes one already bounded 120-second CAF to
each serial CLI process. It does not pass a whole audiobook or a 36-file batch.
An app provider would instead consume a bounded original-time window, retain its
actual frame origin and checkpoint each finalized result. Incremental SDK loading
and VAD are separate policies and are not enabled in this comparison.

Do not add a service, upload book content, condition recognition on EPUB/label
text, pad timestamps, alter the human labels, or relax SPEC §7 thresholds. Word
timestamps remain estimates until independently evaluated. In particular, they
do not certify that every point inside a word interval contains voice.

## Pinned experiment inputs

Everything in this experiment is under ignored
`LocalReports/T04-AlternativeTiming/`. Root SwiftPM/Xcode dependencies and app
bundled notices have not been changed for this candidate. If app integration is
justified, pin and audit its transitive dependencies and bundle their notices.

| Input | Exact experiment identity | License / size |
| --- | --- | --- |
| Swift SDK | `argmaxinc/argmax-oss-swift` commit `9f99b5cb6a907730543823ad271b82532782a899` | MIT; locked dependency graph retained |
| Core ML model | `argmaxinc/whisperkit-coreml`, revision `0f63a7800b00dd0226abd051b906c246e1907482`, `openai_whisper-small.en` | MIT model card; 19 files,486510962 bytes |
| Tokenizer | `openai/whisper-small.en`, revision `e8727524f962ee844a7319d92be39ac1bd25655a` | Apache-2.0 repository metadata; three required JSON files retained |

Public model/tokenizer acquisition is separate from inference. Downloaded assets
were checked against LFS SHA-256 or Git blob identities, then recorded with their
local SHA-256 values and byte counts. Model source:
[WhisperKit Core ML models](https://huggingface.co/argmaxinc/whisperkit-coreml).
Tokenizer source:
[English small tokenizer](https://huggingface.co/openai/whisper-small.en).

Inference runs inside an OS sandbox denying network access. All required model
and tokenizer files must be present and pass hash checks first. SDK configuration
alone is insufficient evidence of offline behavior: the CLI leaves download
enabled by default, and tokenizer loading has a Hub fallback. A production
provider must explicitly control acquisition and validate local assets before
requesting inference, then pass a fresh offline device check.

## Development excerpt protocol

Use all 36 existing voice-reviewed development targets: twelve per pair,28 main
moments and eight audio-only/quiet moments. No held-out target selects an excerpt.
For each target T, decode from `max(0,floor(T-60))` to at most120 seconds later,
bounded by the original duration. The native decoder verifies the pinned public
source SHA/duration and records actual source-frame origin, sample rate, frame
count and CAF SHA. Every target must remain inside its decoded excerpt.

Force English transcription, temperature0, no temperature fallback, word timing,
one inference worker and no chunking/VAD. Use no source-text prompt or prefix.
The pinned CLI/default initializers supply all other effective values, recorded
in the run manifest alongside exact argv, binary and SDK/dependency identities,
model/tokenizer manifests, Mac OS, clip records and reviewed-label hashes.
Each successful clip receives an immutable completion record binding this
manifest, exact raw report and input CAF. Retain wall time including process/model
load separately from the engine's reported decoding/word-alignment timings.

Before scoring, validate all 36 completions and every frozen clip origin, not
just its audio hash. Bind native index and existing Apple raw observations to the
original candidate's pinned input manifest. Missing/corrupt files abort the
comparison; they cannot silently shrink the denominator. Retain per-clip original
timing units, token correspondences, maps and evaluation records for review.

Add the actual decoded frame origin to clip-relative word times. Never scale or
clamp them. Withhold invalid/out-of-bounds/nonpositive timing units with explicit
counts; reject reversed start order. Nonlexical punctuation is reported
separately. Use the unchanged v5 matcher, original-unit admission, source-first-word
requirement and80% source coverage rule. This calls the standalone window matcher
and accumulator; it does **not** run the full-book stitching resolver/pipeline.

A descriptive Apple control uses the one original raw observation whose nominal
ownership contains each target. Clip its complete units to the intersection of
the same120-second excerpt and that observation's decoded extent, retaining
untimed exclusions. This avoids selecting whichever overlapping observation
scores best. Its original ASR context remains300 seconds, and its admission may
be shorter near an observation edge. Thus it is not a controlled re-transcription
of identical120-second input.

Target-centered excerpts remove artificial full-book seams and change both ASR
and matcher context. Any gain here is excerpt/provider evidence; it cannot be
attributed solely to improved word timing or claimed as full-book coverage.

## Evidence so far

The pinned upstream CLI Release build passed. Three initial development-001
120-second pilots completed with network denied. Each mapped the expected native
sentence at its fixed target, with absolute start errors0.041/0.223/0.139 seconds
for Alice/Oz/Pride. No invalid timing units were withheld in these pilots.
Independent review reproduced these starts from the original word reports and
verified all 36 subsequently staged clip identities/origins and model/tokenizer
hashes. All three pilot points were already correct in the Apple baseline.
These are adapter/offline smoke checks, not an accuracy estimate.

Pilot engine-reported full-pipeline times were7.062/7.033/7.964 seconds for120
seconds of audio. Initial model load was26.713 seconds; the later pilot process
reported0.564 seconds after Core ML cache warmup. These Mac observations exclude
phone thermals/energy and cannot predict iPhone throughput.

### All 36 development excerpts

All 36 serial network-denied jobs completed with no temperature fallback. The
run manifest SHA-256 is
`82d2b2d0c8b51f73cc0da7c4698aaed35b948a745f91b5c67d8d975433da802f`;
the evaluator freeze is
`8e184eba85eac7fd2a88f466fbc2f05c3c0482a73ca0d47ce82e5f573273dc26`.
Retained raw reports, completion records, units/correspondences/maps and all72
provider/case evaluations are under `development-run-2/` and
`development-comparison-1/`. Run1 retains an argument-parsing failure before
inference, rather than being overwritten.

| Pair | WhisperKit correct / main | Unmatched / wrong | Trusted starts <=2s | Quiet false maps / negatives | Apple raw control correct / main |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alice | 9 / 11 | 2 / 0 | 9 / 9 | 0 / 1 | 9 / 11 |
| Oz | 4 / 6 | 2 / 0 | 4 / 4 | 1 / 6 | 6 / 6 |
| Pride | 10 / 11 | 1 / 0 | 10 / 10 | 0 / 1 | 11 / 11 |

WhisperKit recovers the two previously missed voiced Alice targets but loses five
previously correct points, resulting in23/28 correct and one quiet false map.
All23 trusted starts meet two seconds. The Apple control totals26/28 correct,
all26 trusted starts within two seconds and no false map on eight quiet checks.
Its differing context/admission limits above remain material.

The alternative withholds106 lexical timing units:78 have nonpositive duration
and28 extend beyond the original clip. It separately ignores65 nonlexical units.
No invalid interval is clamped into usable evidence. Four main misses have
original word gaps at the fixed target; the other lacks valid first-source-word
evidence after recognition differs from the EPUB. The Oz quiet false positive
lies inside an original word interval. These are not repaired by widening spans
or changing labels. Correct-start median/p95 errors are0.198/0.759,0.188/0.644,
0.187/0.456 seconds for Alice/Oz/Pride, separate from coverage.

| Pair | Input seconds (12 excerpts) | Sum process wall seconds | Sum engine full-pipeline seconds | Sum reported model-load seconds |
| --- | ---: | ---: | ---: | ---: |
| Alice | 1440 | 88.895 | 81.209 | 6.853 |
| Oz | 1440 | 82.787 | 75.368 | 6.661 |
| Pride | 1440 | 96.553 | 89.088 | 6.655 |

The serial process total is268.235 seconds, including repeated warm model loads.
These timings exclude prior decoding/downloads and time outside the36 child
processes; the initial cold pilot load is reported separately. No peak memory,
energy or iPhone performance estimate is inferred.

**Decision:** this configuration is insufficient even on the development
excerpts. Do not invest in its phone/full-book integration on the strength of
these results. This is not a statement that every Whisper model or all local
processing fails. T04 records a no-go for the tested route; a separately tracked
local acoustic-timing experiment must establish any next route.

## Required next evidence

1. Retain independent review of the36-case development excerpt comparison,
   including all main/negative denominators and failed/withheld units.
2. Assess local acoustic timing/forced alignment on bounded development excerpts;
   use source text only after independently verified book correspondence and
   report unsupported words, silence and mismatch failures explicitly. A candidate
   Core ML English CTC model has a fixed60-second input and20ms emission frames,
   according to its [publisher's model card](https://huggingface.co/chordai/wav2vec2-base960h-aligner-coreml).
   This is a candidate, not verified iPhone behavior. Pin/audit assets and bound
   dynamic-programming work before any use. Do not concatenate whole-book
   emissions or force an incompatible book into plausible timestamps.
3. If development results justify integration, implement a separate bounded native provider with explicit local
   asset lifecycle, cancellation, provider/model/tokenizer/version identity and
   immutable checkpoint handling. Keep the existing Apple evidence unchanged.
4. Verify on the physical iPhone: local model availability, fresh offline input,
   timing/source-offset correctness, memory, disk, thermals and interruption/resume.
5. Freeze an end-to-end window/overlap/admission policy before full-book evaluation.
   Reuse unchanged owner labels and report that they have already informed the
   prior-route diagnosis; do not describe the rerun as a fresh blind hold-out.
6. Meet the unchanged three-pair coverage/timing/adversarial/long-phone gates or
   document another no-go and a scoped next decision. T05 stays blocked until an
   acceptable processing route exists.

## T04A acoustic timing experiment

The public English CTC Core ML candidate is pinned to publisher revision
`a7b796f23585b48af9f21977412953680291f27d` of
`chordai/wav2vec2-base960h-aligner-coreml`. Publisher metadata declares Apache-2.0
lineage. All six downloaded files pass Git/LFS identity and local SHA-256 checks;
metadata/manifests and compilation output stay in ignored
`LocalReports/T04A-AcousticTiming/`. No app dependency or bundled asset is added.
Before any iOS integration, retain the appropriate model notices and verify the
actual physical-phone model lifecycle. The publisher's
[model card](https://huggingface.co/chordai/wav2vec2-base960h-aligner-coreml) and
installed compiler agree on a 60-second input (`1×960000`,16kHz Float32) and
`1×2999×29` emissions; compiler metadata permits iOS17/macOS14 and later.

The model's seven front-end convolutions have stride 320 and receptive field 400
samples. Freeze a nominal frame-start convention: source origin plus `k×0.020`
seconds, with half-open cells. Do not distribute 2999 frames across 60 seconds by
a duration ratio. The receptive field's center is approximately 12.469ms, and
normalization/attention use broader context. Neither the stride nor the 400-sample
field certifies acoustic boundary accuracy. The candidate accepts raw waveform
into convolution/group normalization; no extra input normalization is applied.

One public development-001 Alice excerpt used exactly 960000 CAF samples, frames
`[480000,1440000)` of the already verified120-second excerpt, with original origin
229 seconds. A single large AVAudioFile read returned 256 fewer frames than
requested; the corrected probe accumulates 4096-frame reads and requires the
exact final frame position. Failed attempts remain preserved. The successful
Swift6 probe ran with network denied and produced 2999×29 finite log-probabilities,
with maximum absolute log-sum-exp 0.001387. Model load took 6.302 seconds and
prediction 1.580 seconds. Process-lifetime maximum RSS was 986906624 bytes,
including preflight/model work. These are Mac smoke observations, not phone
resource results or isolated model memory. Independent review reproduced input/
emission hashes, dimensions, normalization and source-frame origin.

The pure bounded CTC Viterbi prototype first failed its authored support/blank
test, then passed after implementation. Two hundred exhaustive tiny-path cases
compare optimal score/infeasibility; separate cases cover repeated characters,
equal-score ambiguity, unsupported silence, malformed input, resource budgets and
cancellation. The oracle does not establish all path multiplicities or acoustic
confidence. Limits are 6000 frames, 3000 labels and 40 million traceback cells.

The first forced-timing pilot aligns only the existing Apple transcript's complete
units inside229–289 seconds, never the human expected source words. Its protocol
was frozen before scoring:
`0d6287c58078c1371220ef0419830b2280b7e0ede3638a7c366787f5516f7aa2`.
It uses nominal 20ms cells, an experimental minimum geometric character posterior
of 0.5 per word, and withholds a whole equal-score-ambiguous path. It accepts 149
of 151 word proposals and recovers 40/40 words of the expected source sentence,
with start 251.32 versus manual 251.059 (0.261-second error). The fixed target
259.520697 falls 0.697ms after “the” ends at 259.52 and before “right” begins at
259.56, so the unchanged lookup correctly scores0/1 unmatched. No clock adjustment
or padding was applied to make this pilot pass. Original artifacts remain intact.

**Unresolved span limitation:** first/last-character word ranges can bridge
internal CTC blanks, while the geometric posterior scores only character frames.
A high-scoring unique `A → nine blank frames → B` fixture reproduces this; the
word projection retains the separate character-support intervals and blank count.
Its nominal interval is not continuously verified speech. Exact Float32 path
uniqueness is also not calibrated confidence. This policy is an explicitly
unvalidated baseline, requiring separate voice evidence before any product claim.

The fixed development baseline contains all 36 existing120-second CAFs.
It runs 60-second model windows at offsets0/30/60, retaining frame slices
`[0,2250)`, `[750,2250)`, `[750,2999)`. Their nominal cells form 5999 consecutive
frames over `[0,119.98)` without scaling or padding. These are experimental
context joins, not acoustic-consensus guarantees. All36 serial model outputs
completed with network denied. Pre-scoring review covered frozen case origins,
exact assets/executable/configuration, per-case output hashes and unchanged
source/label identities. The run manifest SHA-256 is
`d46fb8f0281e6daa857021640f4174acd6a46f855235f025cf60c7fbe587c125`;
the evaluator freeze is
`df34bd91bd0f78a12337a63b2b4d05807cdfd12dca8d143c7dda92b04aa64f2a`.
All cases remain in their original denominators, including whole-case failures.

| Pair | CTC correct / main | Unmatched / wrong | Trusted starts <=2s | Failed cases (all roles) | Quiet false maps / negatives |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alice | 2 / 11 | 9 / 0 | 2 / 2 | 8 / 12 | 0 / 1 |
| Oz | 1 / 6 | 5 / 0 | 1 / 1 | 9 / 12 | 0 / 6 |
| Pride | 3 / 11 | 8 / 0 | 3 / 3 | 8 / 12 | 0 / 1 |

There are 14 ambiguous-path and 11 unsupported-character failures (digits in ASR
output are outside the declared dictionary). Six of the eight negative cases
failed before producing usable word proposals, so 0/8 quiet false maps is not evidence that the
model reliably rejects silence. Original labels, Apple control 26/28, first-word/
80% coverage rules and untimed exclusions remain unchanged. Frame-rounded CTC
admission omits one trailing Apple run in Oz011 and Pride009; this difference is
recorded and the selected text is not claimed identical to the control.

Model inference totals 149.533 seconds for 6480 overlapping input seconds
(4320 unique excerpt seconds), with 152.606 summed case-wall seconds and 5.998
model-load seconds. Maximum process-lifetime RSS is 1060372480 bytes on the Mac;
this includes model/preflight work and is not an iPhone memory measurement.
Independent recomputation reproduced scores, failure counts and provenance.
Frozen source/object snapshots are preserved before subsequent core changes.

**Decision:** do not integrate this CTC configuration into the app. Its character
dictionary/path policy and nominal word envelopes are insufficient. This result
does not establish that all CTC or on-device acoustic alignment is infeasible.
A future blank/voice policy requires a separate version and review.

## T04A same-sentence continuity

The owner confirmed that a brief pause within the current sentence should keep
that sentence highlighted. This does not make a quiet sample a voiced sample,
change saved labels, or establish how long a pause may be. The500ms limit below
is an experimental default, not an owner-selected threshold.

The pure accumulator adds a typed `sentenceContinuity` span only between two
original timed units after the sentence passes its original first-word and80%
coverage checks. Both neighbors must come from the same observation, map to
consecutive source words and consecutive original audio tokens, and leave a
positive gap no longer than 500ms. Final unresolved exclusions and complete
untimed ranges retained from every observation veto the bridge. A later
observation's uncertainty can therefore veto an earlier proposed bridge. No
continuity crosses sentences or contributes word coverage or seek-start evidence.
Undetected narration omitted by ASR remains a confidence limitation.

Map schema2 records the span kind and policy version
`same-observation-exact-adjacency-500ms-v1`. It rejects incompatible schema1 maps
and invalid/unbracketed continuity spans. `timedSentence(at:)` exposes original
timing-only lookup; `sentence(at:)` includes admitted continuity. Assembly is
`complete-unit-first-word-80pct-exclusions-continuity-v3`; pipeline is
`same-sentence-continuity-window-admission-v4`. Report schema3 separates timed
and continuity contributions while retaining the original combined formulas.
The native report decoder accepts historical reports whose new optional fields
are absent; old maps still require regeneration under the new map contract.

The reviewed development freeze SHA-256 is
`c08f1ded8aeacfb606fef20854b780dd436d4f1575cab32cf08390b0a9373bf7`.
It retains the executable, 103 source files and hashes of 220 source/media/raw
checkpoint/label inputs. Full-book maps from the unchanged 205 Apple windows add
212/117/336 continuity spans for Alice/Oz/Pride. Their original timed spans,
sentence starts and coverage exactly match the prior bounded route. Development
remains 26/28 correct, 0 wrong, 26/26 trusted starts within two seconds and 0/8 quiet
lookups. No sample point falls in an added continuity span.

The two remaining voiced development misses lie outside the trusted sentence's
timed edge, separated from a different sentence. The clarified internal-pause
policy correctly does not bridge them. Coarse Apple segment bounds also miss
both fixed targets; replacing words with entire segment intervals is insufficient.

### Unchanged-label diagnostic replay

Freeze SHA-256
`781ccbc92173fa14843a8e5a092e975ee66e9f9449551fa75dc855a523b23b38`
binds the reviewed development executable and original combined labels plus the
historical development-exclusion union. No thresholds, labels, denominators or
source inputs changed. These held-out labels were already used for prior-route
diagnosis; this is a comparison on reused data, not a fresh blind evaluation.
The three network-denied jobs completed successfully. An initial nested-sandbox
launch failed before evaluation; its logs are retained separately.

| Pair | Correct / main | Unmatched / wrong | Trusted starts <=2s | Timed-unit quiet lookups | Continuity-only quiet lookups |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alice | 56 / 62 (90.3%) | 5 / 1 | 56 / 57 | 3 / 20 | 1 / 20 |
| Oz | 58 / 62 (93.5%) | 4 / 0 | 58 / 58 | 7 / 31 | 0 / 31 |
| Pride | 57 / 62 (91.9%) | 5 / 0 | 57 / 57 | 6 / 15 | 0 / 15 |

Every main result is from an original timed unit; no sampled main point is
recovered by continuity. The combined legacy `falseAudioOnly` counts remain
4/20,7/31,6/15, including the one Alice continuity lookup. Those labels establish
voice absence at the fixed instant, without identifying whether it is an allowed
internal sentence pause. The new continuity lookup is not certified either a
correct sentence continuation or an outside-sentence error. This semantic limit
does not change the saved label, legacy count or coverage failure. No trusted
span overlaps a declared gap interval. Full map bytes decode/revalidate and are
semantically identical to their development-replay counterparts.

Artifacts remain in ignored `LocalReports/T04A-Continuity/`: both freezes,
`Development/`, `ReusedHeldOut/`, `development-results.json`,
`reused-held-results.json`, mutation/test/build logs and original launch failures.
The reused-results summary SHA-256 is
`f81060171ed2c8f471f6e221d797b2ec347bc51027525e69d88c6537a47b0873`.

### Verification and limits

The Mac SwiftPM suite passes 135 tests (8 publication, 29 core, 9 audio, 85 alignment,
4 CLI). Focused tests first demonstrated the missing pause lookup and missing
typed reporting. Tests cover serialization, source/audio adjacency, observation
identity,500ms boundary, missing source-first/coverage evidence, final exclusions,
late untimed vetoes and preserved original units. Six deliberate guard mutations
each fail the intended assertion; the exact source was restored and the full
suite passed again. The iOS unsigned Release build exits0. No new physical-phone
or simulator execution is claimed for v4; the generic simulator app/hosted-test
build also exits0 and establishes compilation only. T04's earlier device results remain
historical evidence for their tested versions.

Reproduce with the README SwiftPM command and unsigned iOS Release command, then
run the retained frozen CLI against each frozen job. Job files reference the
ignored public inputs and manual labels, which must remain at their recorded
hashes. Reports bind exact label bytes and pipeline versions. This experiment
does not require any private acceptance-test media.

## Lightweight acoustic diagnostics

Two isolated probes assess whether a sentence-boundary experiment is worth
designing. Neither is integrated into the app, map admission or dependencies.
All36 canonical120-second public development excerpts are reused, with unchanged
origins and labels. Inference is local with network denied.

- [`libfvad`](https://github.com/dpirch/libfvad), commit
  `532ab666c20d3cfda38bca63abbb0f152706c369`, is built from its12 listed C files
  with the installed compiler, retaining BSD-3-Clause notices and upstream
  patent/AUTHORS files. Mode 3 receives 160-sample10ms Int16 frames at 16kHz. A fresh
  detector per excerpt processes all 12000 frames; PCM conversion, exact frame
  count and byte hashes are recorded. The public result includes hangover and
  cannot certify the end of voice. No fixed delay is subtracted.
- A tested bounded waveform scanner computes mean-square power in 64-sample4ms
  windows every 16 samples (1ms), without partial-tail padding. Threshold power is
  the excerpt's tenth percentile plus 12dB, clamped to −65…−40dBFS. This fixed
  experimental rule was recorded before comparison. Active support is the union
  of actual measurement windows; no additional time padding is applied. Noise,
  breath and transients can pass, and quiet speech can fail.

| Probe | Positive at main moments | Positive at voice-absence moments |
| --- | ---: | ---: |
| libfvad | 27 / 28 | 1 / 8 |
| Energy | 27 / 28 | 2 / 8 |

These are point diagnostics, not source-mapping accuracy or calibrated acoustic
ground truth. A main moment can include an owner-permitted internal pause. The
VAD misses Alice012 at the target, beginning its next positive 10ms cell about
20ms later. Energy support does include both Alice boundary misses but also two
quiet checks and misses a different main point. Neither mask alone is an accepted
highlight policy. Resets and per-excerpt noise distributions also differ from a
continuous audiobook; full-book context must be separately frozen and measured.

Local artifacts are in ignored `LocalReports/T04A-VoiceDetection/`, including
vendor/build manifests, smoke checks, raw decision bytes, energy measurements and
all 36-case comparisons. VAD run manifest SHA-256 is
`10f410a01304d9e3f16e4a8c0d382636d17a84fd2ffee8b393ee6934cd7ceff6`;
energy run manifest is
`61b72515a2839e8e3276d23a10aeb2e39610a16eb34b1ef6da901bc1ec55c736`.
Independent review reproduced these counts and frame clocks, finding no material
probe defect while emphasizing these interpretation limits.

## T04A decision and next proposal

**No accepted route.** CTC fails development coverage and typed continuity leaves
every pair below 95% in the unchanged-label comparison. Neither justifies a new
full-book phone run; that conditional integration stage is not attempted. T05
and synchronized product milestones stay blocked. The experimental continuity
contract is retained to implement the owner's confirmed behavior and distinguish
that behavior from acoustic timing evidence.

T04B should assess a narrowly scoped local acoustic boundary policy after unique
source correspondence: use independently measured waveform/voice cues anchored
to the actual first/last matched source words, preserve original timing evidence,
bound every proposed refinement and veto competing/untimed/uncertain material.
Preserve internal sentence pauses rather than blindly masking every quiet cell.
First freeze and review one development policy on all 36 cases, including every
negative and existing success. Cues alone must never create a source match or
hide a failed case. Integrate only if that result supports it; then measure the
physical phone and all unchanged three-pair criteria, explicitly acknowledging
prior label use. Do not widen thresholds based on old held-out misses. A service
pivot remains an alternative requiring a separate content-handling design;
no uploads or backend are authorized by these local experiments.

The independent exact16-file review found no material findings across code,
tests, native/CLI interfaces and documentation. It independently reproduced the
development/reused-label scores and acoustic probe summaries. A nonblocking
wording correction distinguishes failed CTC proposals from retained empty maps;
final completion/documentation edits receive follow-up review before commit.
