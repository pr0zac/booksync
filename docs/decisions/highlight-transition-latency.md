# T04E highlight-transition latency and route assessment

Status: completed bounded experiment, 2026-11-14. **No-go for the current map
under the owner-confirmed delay budget.** The owner explicitly accepts up to 0.5
seconds of highlight-transition delay. This is an owner-confirmed product budget;
it is not an observed phone result. Original strict results and labels remain
immutable. No processing route is yet accepted.

## One fixed candidate and evidence

Assess the already frozen T04D pipeline, manifest
`9046659ff21425079c270bd43d0fae82f8e8e1f1d3779874b11a91b13e4ac713`.
Do not change matching, first-source proof,80% literal coverage, canonical groups,
3-second internal continuity,500 ms acoustic projection or vetoes. Do not select
which prior candidate scores best. Do not extend a lookup, change a seek, add
word coverage, relabel a sample or reinterpret quiet as speech.

The old exact fixed-moment metric stays reported alongside the new product
measurement. These annotations have already informed diagnosis: neither this
comparison nor the owner's post-diagnosis requirement choice is fresh blind.

## Transition classification

Evaluate every original main/quiet/text-only/gap case, retaining original
counts and exclusions. Use the full priority-resolved candidate lookup and actual
source-v2 sentence order/hrefs. A main anchor has expected sentence E, manual
source-media onset S and fixed target T. Find E's actual first supported interval
start F from the complete frozen map; do not search for whichever future instant
happens to produce a favorable result.

At each supported playback rate R (0.75,1,1.25,1.5,2), the wall-clock onset lag is
max(0,F-S)/R. The 0.5s budget applies to the eventual visible highlight, including
map delay and scheduling/rendering latency. The offline comparison measures the
map contribution and remaining UI budget; it cannot establish visible latency.
The audio timeline and alignment map do not change with playback rate.

Classify each main target separately:

- **Exact:** the original lookup at T resolves to E. Preserve its original
  evidence kind; this is the unchanged strict result.
- **Permitted pending transition:** T is at/after S but strictly before F, and
  F is no later than S+0.5×R. E must already be a trusted, source-proven sentence
  with an existing seek start. For this version the original lookup at T must
  be empty. Any other nonempty lookup remains a strict wrong result. The frozen
  source index has hrefs but no positive chapter-membership proof; a shared href
  can contain multiple chapters. Therefore predecessor-pending is conservatively
  withheld rather than equating href with chapter. A future version would need
  native, hash-bound chapter-membership evidence before allowing that case.
  Keep pending separate from an actual trusted lookup.
- **Miss/wrong:** every other unmatched/wrong target, including any interior gap
  after first support, omitted/untrusted E, delay beyond budget or unsupported
  source jump. No nearest-neighbor/favorable-offset search.

Onset compliance is assessed for **every annotated main onset**, including
sentences whose fixed targets were already exact successes. A later correct
sample cannot hide an over-budget onset. Report signed first-support offsets,
early support, map lateness, seek error and remaining render budget separately.
The owner's delay budget does not authorize new anticipatory highlights.

Per pair/rate, retain a 95% target on the **joint** event: exact or permitted-
pending source correspondence AND map onset lag within 0.5s. Assess onset delay
for all main anchors, so separate good subsets cannot conceal each other's
failures. For every joint-success anchor, compare expected E's unchanged seek
start to S (never a displayed predecessor's seek). The new seek denominator is
exactly the number of joint-success anchors; its numerator counts errors<=2
original-media seconds. Require>=95%, and report null/failed eligibility for a
zero denominator. Original strict trusted/timing numerators/denominators remain
separately unchanged. A pending transition is not a new timestamp or trusted
moment. Report denominators, distinct sentence counts, exact/pending/miss/wrong
breakdown and unavailable books. All original quiet/text-only/gap metrics and
wrong-book/chapter adversarial rejection remain unchanged; grace never applies
to a negative case. Failed books retain main misses/negative unavailability.

## Presentation and progress

The trusted map and progress authority remain unchanged. A reader follows only
actual supported source IDs; it must not navigate early to E just because an
onset window might be pending. While waiting for a new supported mapping, a
brief absence of highlight or continued display of the immediately preceding
sentence may be a delayed transition. This display state is not precise source
mapping evidence. Explicit unknown passages stay unknown; no blanket gap filling.
Raw audio time and existing seek-start semantics stay authoritative. Measure
continuous-playback episodes at a fixed rate, after the reader is ready. Every
seek (forward or backward), mode/book change, rate change or interruption ends
the episode and invalidates pending/stale display state immediately. A new
episode starts from the actual lookup at its new raw position; it cannot borrow
a previous episode's highlight or grace. Programmatic reader following does not
become a seek/authority event. Fixed-rate offline analysis cannot establish these
runtime invalidation or UI scheduling behaviors.

Measure actual audio-clock to decoration-acknowledgement/display latency on the
phone before accepting the route, including 0.75× playback and real source locator
restoration. A map-delay pass merely supports building that native probe. It does
not prove that app scheduling, rendering or switching meets the budget.

## Execution and physical gate

1. Freeze/review this contract before new metric evaluation. Implement pure
   generated cases for exact success, nil pending/predecessor rejection, exact boundary,
   over-budget/slow-rate delay, unsupported first word, wrong chapter/book,
   nonadjacent/future source, interior gap, negatives and unavailable books.
2. Bind all unchanged T04D artifacts, actual source index and original labels.
   Reuse native label eligibility/source/split validation. Freeze/review one
   evaluator/source/input closure before the reused three-pair comparison; no
   tolerance sweep. Run all development cases before held scoring.
3. If the map contribution supports the budget at all rates, integrate native
   typed/versioned lookup/evaluation behind small interfaces. Preserve source
   mapping, provenance, unknowns and original strict metrics. Add meaningful
   codec/invalidation/cancellation/source/clock tests and build checks.
4. Build and independently review the concrete phone probe before requesting a
   connection if needed. Validate actual phone source signatures, offline use,
   long input, cancellation/resume, resource observations and sentence-locator/
   highlight timing. Reuse existing transcripts; no silent retranscription.
5. Record an accepted route only after the complete physical/adversarial gate,
   or explicit remaining blockers/no-go. Update SPEC/TASKS/report together and
   obtain independent exact review before the separate T04E task commit.

## Development evidence

The protocol was independently reviewed before metric implementation. Its
retained freeze is
`030408dfc766d633de84d99806edb226f7e0fb4a1045ef049825573320c77f12`.
The ignored pure evaluator and frozen-D adapter have 28 generated checks, passing
with normal Python and `python3 -O`. They cover source/onset joint success,
slow playback, pending-empty versus nonempty wrong lookups, untrusted words,
interior gaps, negatives, unavailable books, unchanged expected-sentence seeks,
zero timing denominators and native eligible/content-bound held-label intake.
Runner cases cover all-book capture, late corrupt/swapped outcomes and immutable
code/job/input identities. An isolated omitted-code/job-binding mutation fails
its intended test. Review found that executable identity must follow the modules
actually loaded, rather than nearby sibling files. The corrected binding and
focused regression pass; restoring the old binding in an isolated copy fails
that regression. Live inputs and sources remain unchanged.

The adapter checks the original D 22-artifact / 1009-input closure before importing
its executable modules, then validates its completed execution/source/job stamp,
all three prediction files and composed lookups before reading labels. Native
source-index/split/history checks are reused. Original strict evaluation fields,
typed quiet counts and gap overlap must exactly reproduce the old D reports.
The new metric never changes a map, seek, label or literal coverage count.

All 36 unchanged development cases were evaluated. Original strict results remain
28/28 main, 0 wrong, 28/28 seeks within 2 seconds and 0/8 quiet. The new joint onset
measurement is substantially less favorable than those later fixed checkpoints:

| Pair | Main | Joint at 0.75× | Joint at 1× | Joint at 1.25× | Joint at 1.5× | Joint at 2× |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Alice | 11 | 6 | 7 | 8 | 9 | 10 |
| Oz | 6 | 4 | 5 | 6 | 6 | 6 |
| Pride | 11 | 10 | 11 | 11 | 11 | 11 |

There are no pending-empty development recoveries: every main target was already
exact. Failures arise because actual first support arrives too late after the
annotated onset. At 1×, Alice004/010/006/002 lag by 0.743/0.575/0.922533/1.090798
seconds, and Oz005 by 0.622 seconds. At 0.75×, an additional Pride onset exceeds
the tighter original-media budget of0.375 seconds. Every joint-success seek still
meets the unchanged 2-second limit. No pair/rate subset can substitute for the
required per-pair result at all supported rates.

Three complete development runs produce byte-identical evaluation files after
adding the direct held-intake guard and loaded-module binding. Their 1042 consumed path/hash bindings and
4881/7168/19419 composed lookup-boundary/midpoint probes are retained under
ignored `LocalReports/T04E-Latency/`. These are Mac evaluator checks, not phone
source, inference, rendering or resource results. The map's development failures
already prevent accepting this route. The frozen reused held comparison below
retains the complete three-pair evidence without selecting another tolerance.

## Frozen reused held comparison

Independent source/development review approved freezing after the loaded-module
binding fix. Exact freeze review then approved the 13 archived files and 1060
distinct resolved path/hash bindings before held scoring. Manifest SHA-256:
`e27cc5ac854d43f0b17eb009be1e736bcace8c3ce1ff25afa3e1a333141d4352`.
It binds the four prototype Python files, fixed job, original reviewed protocol,
all five development evidence files and the complete unchanged D closure.

All three maps restore and validate before any held annotation is opened.
Native eligibility checks bind current source, original label bytes and both
development/history exclusion sets. All 1042 consumed bindings remain frozen;
there is no unavailable book or denominator reduction. The complete outputs are
under ignored `LocalReports/T04E-Latency/comparison-3/heldOut/`.

| Pair | Main | Joint at 0.75× | Joint at 1× | Joint at 1.25× | Joint at 1.5× | Joint at 2× |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Alice | 62 | 50 | 56 | 59 | 60 | 61 |
| Oz | 62 | 58 | 61 | 61 | 62 | 62 |
| Pride | 62 | 61 | 61 | 62 | 62 | 62 |

At every rate, pending-empty counts are 3/2/2 and wrong counts 1/0/0. Alice's
wrong predecessor remains wrong: href equality is not chapter-membership proof.
All main sentences are otherwise source-correspondent, but that does not excuse
late onsets. At 1× there are 5/1/1 late expected onsets; at 0.75× there are 11/4/1.
These include targets already correct in the original metric. Distinct expected
main sentences remain 62/62/61. Every joint-success expected-sentence seek is
within 2 seconds, with denominators exactly the joint counts in the table.

Original strict metrics exactly reproduce: correct 58/60/60 of 62, wrong 1/0/0,
unmatched 3/2/2 and starts 58/59, 60/60, 60/60 within 2 seconds. Quiet lookups remain
timed 3/7/7, continuity 2/1/0 and acoustic 0; denominators 20/31/15, all available.
No negative gets grace. Original typed case records, coverage, seeks and gap
overlap are preserved separately in each `strictOriginal` object.
Early-support counts are 4/22/22, separately reported rather than interpreted as
permission to anticipate narration. The strict wrong Alice lookup is retained
in its original timing denominator; it is never substituted for the expected
sentence in the new seek metric.

**Decision:** the current D map does not meet the budget at all supported rates.
Alice also fails at normal speed; faster-rate successes do not rescue that
result. No native E app integration, new model/dependency, phone processing,
offline, thermal/resource, cancellation/resume or visible-rendering result is
claimed. Native integration is withheld because the necessary map contribution
already fails before rendering. T05 remains blocked. Previous strict results,
the owner's delay budget and every annotation remain unchanged.

Reproduce the retained frozen comparison with the commands below. Output files
are create-only; the recorded held command rejects the existing result. Do not
delete a frozen run to rerun it.

```sh
python3 -B -m unittest discover \
  -s LocalReports/T04E-Latency/CandidateFreeze/prototype -p 'test_*.py'
python3 -O -B -m unittest discover \
  -s LocalReports/T04E-Latency/CandidateFreeze/prototype -p 'test_*.py'
python3 -B LocalReports/T04E-Latency/CandidateFreeze/prototype/latency_runner.py \
  heldOut LocalReports/T04E-Latency/CandidateFreeze/comparison.job.json \
  --freeze LocalReports/T04E-Latency/CandidateFreeze/manifest.json \
  --freeze-sha e27cc5ac854d43f0b17eb009be1e736bcace8c3ce1ff25afa3e1a333141d4352
```

Independent result/provenance review reproduced every held case and fixed-rate
counter without importing the candidate algorithms; all frozen/consumed bindings,
native intake and output stamps pass. Exact four-document staged review passes
without material findings. Final completion/review wording receives follow-up
review before the separate T04E task commit. No full app build is needed for this
documentation/ignored-evaluator change; it would not establish phone feasibility.

## Concrete next local proposal

If this map remains a no-go, track a separate T04F experiment: localized,
source-owned CTC onset estimation with forward/backward boundary uncertainty.
This changes the temporal policy, rather than rerunning the failed T04A
entire-excerpt, single-Viterbi-path uniqueness policy. That experiment remains
6/28 development with 14 ambiguous-path and 11 unsupported-character failures.
Neither that result nor WhisperKit `small.en`'s 23/28 becomes an accepted route.

Retain the existing source-proven literal/definite-canonical ownership; use only
the original ASR text and original observation/admission, never an expected label
or supplied EPUB sentence as an alignment prompt. A prospective reviewed contract
must define deterministic islands/context, whole-unit handling, unsupported-symbol
exclusions, repeated-word ambiguity, frame origins/clock, bounded work and
cancellation. Do not guess expansions of digits or silently drop unsupported
material. An unsupported island must retain its explicit failure/denominator.

The proposed acoustic authority estimates boundary uncertainty across compatible
paths, rather than declaring a whole excerpt unusable because two Float32 best
paths tie. This is not yet a calibrated confidence measure. Require complete
first-word audio/source evidence, explicit acoustic rejection and an uncertainty
budget before offering a timestamp; a posterior conditional on forced text alone
cannot prove that text was spoken. Retain character support and blank intervals
separately: blank occupancy is not voice and a word envelope is not continuous
speech evidence. Do not search for a favorable onset near a manual label.

The pinned model and 36 retained emissions may be reused only after the original
asset/run/clip/origin/completion hashes pass. Reuse avoids a model download or
fresh transcription, but target-centered excerpt evidence still does not prove
full-book seams or phone behavior. Test all 36 development cases, including all
failures and negatives, before freezing any full-book comparison. Stop that route
if development does not justify it. A promising result still needs versioned
native artifacts, the unchanged source/seek/adversarial gates, and actual phone
offline/long/resume/resource/locator/visible-latency checks. No service or upload
is selected or authorized by this proposal.
