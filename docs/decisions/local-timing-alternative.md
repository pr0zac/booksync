# T04 alternative local timing assessment

Status: completed isolated Mac development-excerpt experiment; this WhisperKit
configuration is not selected for app integration. The tested Apple route and its bounded
improvement failed the unchanged held-out coverage gate. See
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
