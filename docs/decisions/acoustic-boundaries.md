# T04B acoustic sentence-boundary assessment

Status: T04B's bounded experiment is complete with a no-go result. Full-book
boundary proposals pass coverage for Oz, but Alice and Pride remain below 95%.
No accepted processing route. T05 is
blocked under the unchanged SPEC §7 criteria.

## Development policy and evidence

The candidate extends an already trusted sentence's first/last original timed
unit to a connected measured-energy component edge. It requires a complete
positive 10ms VAD cell inside both the original unit and that component, a positive
extension of at most 500ms, and no overlap with original lexical units, untimed
material, raw uncertain stitching or existing map spans. Competing proposals are
withheld together. It does not trim original units, pad time, change seek starts,
create source correspondence or fill arbitrary sentence gaps.

The source witness uses the actual original observation/unit and matched global
source-token positions from v4 matching/admission. All unit tokens must match
contiguous first/final positions of the trusted sentence. A word with the same
value as the final word is insufficient. All three source maps are independently
hash-pinned, validated under canonical source/provider identity and reproduced
exactly by the helper's matcher/resolver/accumulator reconstruction.

Pre-scoring review caught and corrected two draft weaknesses: repeated-suffix
value matching and self-declared map provenance. A focused regression first
fails for an earlier repeated word with the actual final word omitted, then all
12 source-position/unit checks pass. Thirteen pure acoustic proposal checks pass
after the initial stub fails six assertions. Drafts and failed preparation logs
are retained. The evaluator rejects optimized Python before task IO so its
identity checks cannot be disabled by `-O`.

The reviewed freeze is
`2dade0ec1c6929e73e1ed735fe3814496cfa9100c36d134ea333cb42743937e3`
at ignored `LocalReports/T04B-Boundary/development-run-1/manifest.json`:431 inputs,
eight archived sources/binary, exact original maps/labels and pinned VAD/energy
measurements from T04A. Metadata freeze is
`72c61da3aef74feb5e4c3bae1ea8446f9cff27357470b102538023406917a02d`.
All36 clips' eligible edges are processed before any label set is parsed.
Inference runs with network denied; source labels and maps remain unchanged.

| Pair | Correct / main | Original timed / new extension | Wrong | Trusted starts <=2s | Quiet lookups |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alice | 11 / 11 | 9 / 2 | 0 | 11 / 11 | 0 / 1 |
| Oz | 6 / 6 | 6 / 0 | 0 | 6 / 6 | 0 / 6 |
| Pride | 11 / 11 | 11 / 0 | 0 | 11 / 11 | 0 / 1 |

No case fails or leaves a negative unavailable. Alice009/012 are recovered;
the 26 previous successes remain correct. Timing uses the unchanged original
seek start. These are 28 development moments, not the three-pair held-out gate.
Independent review reproduced every score and all 577 retained proposals from
the frozen inputs. Summary SHA-256 is
`5e15a84126a32b99761c6538591416d4fc835147054f317cf1aafc98cbe4a7bc`.
Alice009 uses trailing `[6956.68,6957.05)`; Alice012 uses leading
`[9468.318,9468.46)`. The latter target is only 1.608ms inside the inferred edge,
so small context/timing differences can change its result. No padding is added.
VAD includes hangover; energy is not voice. Connected waveform support remains
an acoustic hypothesis rather than certification of every instant. Undetected
extra narration remains a limitation. Reset/noise context is 120 seconds here.

## Full-book native feature extraction

An isolated native Mac extractor uses the existing bounded decoder and pinned
VAD/energy algorithms over all 205 original observations: 34 Alice, 46 Oz, 125 Pride.
It records actual source-frame origin/count, whole 160-sample VAD cells and
complete 64-sample energy windows at 16-sample hops. Partial tails are never padded.
Each completed observation publishes an immutable checksummed directory; a
deliberate one-window stop/resume reuses the first checkpoint unchanged.

The first feature manifest is
`64d635b45fa93fd38cf008031fd027eb979f9cbb2bb826f413eb001521601166`.
It completes 205 observations, but the maximum recorded per-observation
process-lifetime RSS high-water mark reaches 1405009920 bytes on the Mac. These
snapshots occur before final validation/publication, so they are not an exact
whole-command peak and do not establish a leak.

A separately frozen cleanup variant uses one-MiB streaming SHA-256 with a pool
per read and an autorelease pool per observation. Its manifest is
`d49fc0e0ee87306e1973f2106c499d9d16d663b91673573f84bd45e367822c15`;
closure snapshot is
`edc531370a4a6b29f73c5fde5aa3b91f475ff1b6afbaf5bc79846cd2df0cea34`.
All 410 `support.json`/`decisions.u8` files, decoded CAF hashes, source origins and
sample counts are identical to the first run. The new first-window checkpoint
also survives stop/resume unchanged. This is a resource-only variant; no label
scores or acoustic parameters select the change.

The resumed command takes 68.47 seconds (first-window command 0.54 seconds),
including preflight/reuse checks, feature extraction, validation and publication,
excluding the gap between invocations. `/usr/bin/time` records 42237952-byte peak
RSS and 31883960-byte peak physical footprint. Post-pool self-task observations
record maximum RSS 42172416, maximum physical footprint 31818400, final
RSS 39878656 and final footprint 31818400 bytes. These are Mac measurements,
including loaded framework/allocator state; neither isolated model memory nor
iPhone behavior. The two cleanup changes do not isolate a `FileFingerprint` leak.

The205 observations consume 1007645460 samples (62977.84125 overlapping decoded
seconds). Persisted run files total 14339724 bytes, including manifest and 206
post-pool records (205 new plus one reused observation). Scratch is empty.
Independent review reproduces byte equality, checkpoint reuse, resource records
and timing logs. Both runs and every failed build remain in ignored
`LocalReports/T04B-Boundary/`; no app dependency or runtime behavior changes.

## Full-book comparison protocol

Freeze SHA-256
`3d79b3ef2a8a2983bff4b2a44d3bf923d88d88e771d66a04606c5cb9f44069cb`
binds 850 inputs and seven archived sources. All three books' proposals are
generated and globally finalized before any development or held/reserve label
set is parsed. Features come only from the source witness's own observation;
the whole extension stays within its actual admitted range. A component touching
the decoded start or last complete energy/VAD boundary is rejected, including
equality before an unmeasured tail. Every proposal in an overlap cluster is
withheld. Vetoes include all observations' original lexical/untimed/raw-uncertain
ranges and every original map span.

The full-book context is 300 seconds plus 5 seconds on either side, using that
observation's fresh detector/noise distribution. This differs from the earlier
120-second clips. Original starts, labels, counts and historical development
exclusions remain unchanged. A failed book stage makes its main anchors misses
and its negatives unavailable. Input-identity failure aborts the comparison.
The 21 focused projection/finalization checks pass after their authored failing
stubs. Independent source/protocol review found no remaining material blockers
before replay. All supplied gap lists are empty; a zero gap-overlap count cannot
establish interval-level rejection quality. These held-out labels were already
used diagnostically, so the result must not be called a fresh blind evaluation.

### Full-book results

The reviewed frozen replay completes with all books/negative cases available.
The full-book feature context preserves 28/28 correct development moments,
28/28 starts within two seconds and 0/8 quiet lookups. Reused-label results are:

| Pair | Correct / main | Unmatched / wrong | Trusted starts <=2s | Timed / continuity / acoustic quiet lookups | Correct-start median / p95 seconds |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alice | 56 / 62 (90.3%) | 5 / 1 | 56 / 57 | 3 / 1 / 0 of 20 | 0.260 / 0.705 |
| Oz | 59 / 62 (95.2%) | 3 / 0 | 59 / 59 | 7 / 0 / 0 of 31 | 0.182 / 0.889 |
| Pride | 58 / 62 (93.5%) | 4 / 0 | 58 / 58 | 6 / 0 / 0 of 15 | 0.124 / 0.430 |

The new trailing proposals recover one Oz and one Pride main moment; all previous
correct results remain correct. They add no sampled quiet lookup. Original seek
starts remain unchanged; wrong-sentence results fail timing as before. The final
proposal counts are 1632/2006/4213, without globally colliding retained proposals.
Every main label remains in its original denominator, including Pride's two
moments in one repeated source sentence. The legacy voice-absence lookup counts
remain 4/20,7/31,6/15; they do not identify a quiet instant's sentence semantics.
All gap lists are empty, so the reported zero overlap adds no gap-interval proof.

The summary SHA-256 is
`72bb106ace4929074e940374c8def15c301cc342035b73c425fa720f5b44b943`.
Independent review reproduced all counts and all 7851 retained proposals against
their actual source/feature witnesses and vetoes, without discrepancies.

The 13 remaining non-correct targets comprise four internal same-source gaps,
seven moments before the expected first supported edge (including Alice's one
existing wrong-sentence result), and two entirely unmatched source sentences.
The four internal gaps have different causes: Alice001 crosses two ASR segments
with a 2.16-second gap; Alice044 has ASR `chamomile` versus source `camomile`;
Oz029 has `popcorn` versus `pop-corn`; Pride034 has `suspicions` versus `suspicion`.
The last three contain recognized unmatched lexical units, not empty pauses.
Shared-segment membership alone cannot justify deleting their vetoes. These are
ASR/tokenization association hypotheses, not proof of extra narration or approved
word substitutions. No new policy is scored from this diagnostic classification.

Both fully unmatched examples fail mandatory literal-first-word evidence:
Alice063 starts with source `you're`, while ASR has separate `You are` units;
Pride reserve002 is indexed as `HEN`, while ASR has `When`. The original Pride
EPUB contains an image with `alt="W"` immediately before `HEN`, exposing a
drop-cap extraction discrepancy. Neither passage overlaps an untimed/raw-stitch
exclusion. Exact accepted pair coverage was not retained for unmatched sentences;
no additional coverage failure is inferred from this diagnosis. Correct source
extraction before treating the Pride difference as a transcription error.

Raw features, source witnesses, all proposals, records, unchanged labels and
freezes remain under ignored `LocalReports/T04B-Boundary/`. Exact commands:

```sh
python3 -m unittest discover -s LocalReports/T04B-Boundary -p 'test_*.py' -v
# SourceEdgeGateChecks.swift provides the separate 12 native source-position checks.
sandbox-exec -p '(version 1)(allow default)(deny network*)' \
  LocalReports/T04B-Boundary/fullbook-features-pooled run
sandbox-exec -p '(version 1)(allow default)(deny network*)' \
  python3 LocalReports/T04B-Boundary/run_fullbook.py run
```

The frozen feature runner verifies and reuses complete outputs. The evaluator
refuses overwriting an existing comparison; reproducing it requires an isolated
checkout preserving the recorded relative layout and fixed
`LocalReports/T04B-Boundary/fullbook-comparison-1` path. Restore the retained
pre-run freeze/source and recorded inputs there, without changing the evaluator's
identity checks or run-directory name. Existing results and owner originals in
this checkout must remain intact. Native
sources/binaries, Core/Audio object snapshots and model notices remain archived;
root application source and dependencies are unchanged in this task.

## Decision and next assessment

**No-go for app integration.** Endpoint-only acoustic refinement improves two
held-out moments but does not meet the three-pair coverage gate. No new iPhone,
offline, cooperative-cancellation, thermal or battery proof is claimed. The Mac
stop/resume and memory measurements do not substitute for those checks. A new
app-stage dependency/map contract is not justified by this result.

The next bounded assessment should distinguish contextual sentence association
from exact word correspondence. It needs explicit treatment of substitutions,
compound tokenization and true insertions, with independent source/sequence
evidence. A separately versioned qualified association may explain an ASR/text
difference; an unexplained lexical unit must remain uncertain. The owner confirmed
continuity during brief internal pauses, but shared-segment membership alone is
insufficient. Sentence intervals must stay bounded by verified source/observation
evidence, retain explicit untimed/uncertain/extra/foreign-content vetoes and
preserve original word evidence, source coverage and seek starts. Keep inferred
contributions typed and every existing label/count unchanged. This is a proposed
technical direction, not an owner decision to relax accuracy. Freeze/review it on
development evidence before the reused-data comparison. A feasible route still
needs the unchanged physical phone and three-pair criteria.
First correct inline image drop-cap extraction, preserve its actual source
mapping/rendering, and explicitly version the new index. Keep original labels
immutable; any evaluation compatibility view must prove sentence identity through
source locators and record both old/new identities, rather than reusing an
incompatible source signature or silently changing a human annotation.

## Deferred app integration design

The measured direction is a small waveform stage after source correspondence.
Blind time padding lacks acoustic evidence; replacing the recognizer adds model
cost and already fell short in the tested configuration. This prototype retains
the proven text matcher and measures a separate, explicitly typed timing cue.
The native Mac feature/proposal experiment above precedes this app design.
The following integration remains deferred after its no-go result; it is not
implemented or verified product behavior.

1. Keep C inference and AVFoundation decoding in the audio layer. Package the
   pinned BSD-3-Clause libfvad sources locally, retaining all required notices.
   Pure core/alignment types receive validated integer-sample features, without
   depending on C or playback. Preserve dependency pins and record the license.
2. Decode one bounded original-time window to 16kHz mono; consume 4096-frame
   buffers, process 160-sample VAD frames and 64-sample energy windows at 16-sample
   hops. Retain actual frame origin/count. Never pad a partial tail into support.
   Bound buffers, feature counts and sorting work; check cancellation between
   buffers and before publishing. Dispose scratch CAFs on every exit.
3. Persist features atomically per completed window, binding source SHA, decoder/
   VAD/energy versions, window/context plan and exact feature bytes. Resume must
   validate those identities and skip valid outputs; corrupt/incompatible outputs
   cannot be silently treated as completed. No full-book PCM or energy array.
4. Extract first/final actual source-position witnesses from the accumulator's
   final supported evidence, retaining original observation/unit IDs. Preserve
   source-first/80% coverage, final exclusions and all original timing. Build
   sorted/indexed veto unions once rather than repeatedly scanning a whole book.
5. Add separately typed leading/trailing acoustic spans in a new map schema and
   pipeline version. Validate bracketing, source identity, positive <=500ms extent,
   original-unit/feature provenance and nonoverlap. Preserve original seek starts;
   a leading extension must not redefine first-word evidence or coverage. Keep
   strict original-unit lookup and separate all three evidence categories in
   reports: original timing, internal continuity and acoustic boundary proposals.
6. Initially use the existing 300-second/5-second-context transcription plan for
   full-book feature observations, with a fresh detector per decoded observation
   and that observation's own noise distribution. This differs from 120-second
   development context and requires its own freeze/comparison. Reject a component
   truncated by a decoded-window edge; do not invent a seam continuation. Budgets
   must explicitly support310-second windows rather than copying120-second limits.
   Each source witness uses features from its own original admitted observation;
   never select a more favorable overlapping mask. The whole proposal must stay
   in that witness's actual admitted range. Reject components that touch a
   decoded-window edge or the unmeasured partial VAD/energy tail; retain exact
   integer-sample coverage. An unavailable/corrupt required observation fails the
   requested stage explicitly.
   Build all proposals and all-observation vetoes before final publication, then
   reject every member of any overlapping proposal cluster. Late observations
   cannot leave an earlier proposal trusted. Leading/trailing spans attach only
   to actual first/final original timing, never to another inferred span; their
   presence leaves the original first timed seek start unchanged.
7. Verify synthetic source ambiguity, omitted final words, invalid feature/frame
   clocks, overlap, vetoes, cancellation, checkpoint corruption/resume and map
   round-trip behavior. Repeat all36 development cases through native extraction
   before committing to phone integration. Preserve every failure and prior result.
8. If supported, build/review a concrete public benchmark for the physical phone:
   fresh offline input, deliberate interruption/resume, long-book preparation,
   bounded memory/disk/thermal measurements and exact source lookup. Freeze the
   full end-to-end policy before the unchanged-label three-pair comparison. Those
   labels were previously used diagnostically and are not a fresh blind test.

The original target remains at least95% correct main mappings per pair and at
least95% trusted starts within two seconds, plus adversarial/source-locator and
long physical-phone checks. Any no-go must be recorded explicitly. No service,
content uploads or distribution work is part of this prototype.
