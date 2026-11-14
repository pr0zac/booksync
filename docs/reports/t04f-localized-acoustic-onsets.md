# T04F localized acoustic-onset evaluation

Status: measured development no-go, 2026-11-14. No accepted application route.
The owner's0.5 wall-clock second transition budget remains unchanged. This
experiment replaces timing estimation only after existing native C source proof;
it does not relax sentence identity, literal coverage or human labels.

## Scope and prospective policy

[Contract](../decisions/localized-acoustic-onsets.md) and
[plan](../plans/2026-11-14-localized-acoustic-onsets.md). One selected original
observation per original target-centered development excerpt,36 cases total.
Strict CTC forward/backward uncertainty, native ASR-only text, complete literal/
canonical source units, independent greedy agreement, bounded source-clock islands
and a removal-only global veto closure. No timestamp fallback or threshold sweep.
This is reused development evidence, not a fresh blind or full-book comparison.

Revision3's same-owner non-conflict rule was reviewed before acoustic adaptation;
it supplies no timing, seek or coverage credit. Different-owner joint-retiming
exemptions remain confined to one surviving contiguous posterior component.
The earlier protocol revisions and source producers are retained unchanged.
A counts-only preflight of the reused development annotations observed12 anchors
and0 gap intervals per pair; no annotation values selected the preparation rules.
The preparation runner itself parses no annotation JSON.

## Source and verification evidence

Retained under ignored `LocalReports/T04F-Localized/`:

- `ProtocolFreeze3/manifest.json`:
  `c9dfa9e8e0ace8443c951c446bc2f149edcc39b3dfb1cc803f409f9c10975aa7`.
- Initial `CandidateFreeze/manifest.json`:52 archived files/1216 distinct input
  path bindings, SHA-256
  `7af860a3cf16edf9fa4958a0d4fd8e9ea1d0d9a7bc38ff3b92a61ada66994bcc`.
  Sources, executable, fixed job/config and actual loaded Python modules are bound.
- `source-preparation-complete-3.json`:1200 input bindings/9 outputs, SHA-256
  `cdade519df45f3c9441f1cf2ff0645b6c19a3e702cff8f0bdff82af26559cd96`.
  All205 native observations retain byte-identical original C maps/owned units
  and D source witnesses. Exported schema2 bounds come from the actual native
  normalized book index, with exact source IDs/order/hrefs.
- Original model/dictionary/compiled files,36 clips, source origins, completions,
  emissions and previous evaluator closure are verified before adaptation. The
  original clip-generation config binds each pair's audio hash/duration/origin.
  Historical code aliases cannot replace active media/emission inputs.
- Native source qualification:26204/27933 original units for Alice,
  38336/41902 for Oz,114517/126859 for Pride. These are source facts, not new
  acoustic timing successes or independent sentence-coverage scores.

The pure Swift core passes200 independently enumerated tiny path cases plus12
focused check groups in optimized and unoptimized builds. Separate native checks
cover original-unit/canonical eligibility, captured-byte integrity, quantile cell
boundaries and actual native book token counts.130 Python tests pass normally and
with `-O`, including native CLI crop/origin/prompt/emission binding, a generated
end-to-end timing map, greedy ambiguity/reuse, removal cascades, order independence,
positive work-budget exhaustion and cancellation after a removal round.

Independent review prompted fixes for cancellation during scalar validation,
canonical closure/membership, source string-work bounds, captured-byte decoding,
raw cross-sentence relations and rounded EOF, native book bounds, canonical
between-unit continuity, swapped source pairs, island/result ownership and final
consumed-output digest rechecks. Regression evidence is retained with each fix.
Source-only preparation was re-executed with the reviewed schema2 exporter.

Mac source/export resource measurements (no acoustic model inference):

| Pair | Wall seconds | Child high-water RSS bytes |
| --- | ---: | ---: |
| Alice |3.365 |345669632 |
| Oz |4.653 |500744192 |
| Pride |14.127 |1511014400 |

The generic measurement helper's scope string mentions model preflight, but these
commands performed source replay/serialization/media verification only. One
fresh worker/one native child per run; all exit0. These large full-export Mac
buffers are not a phone memory result or a native bounded-streaming integration.
An earlier `/usr/bin/time -l` wrapper failed on a restricted sysctl after its child
succeeded; it supplies no successful resource measurement.

## Reproduction

```sh
python3 -B -m unittest discover -s LocalReports/T04F-Localized/CandidateFreeze/prototype -p 'test_*.py'
python3 -O -B -m unittest discover -s LocalReports/T04F-Localized/CandidateFreeze/prototype -p 'test_*.py'
LocalReports/T04F-Localized/CandidateFreeze/bin/posterior-checks
LocalReports/T04F-Localized/CandidateFreeze/bin/posterior-debug-checks
LocalReports/T04F-Localized/CandidateFreeze/bin/unit-eligibility-checks
LocalReports/T04F-Localized/CandidateFreeze/bin/capture-checks
LocalReports/T04F-Localized/CandidateFreeze/bin/boundary-checks
LocalReports/T04F-Localized/CandidateFreeze/bin/native-bounds-checks
```

No root app source/dependency was changed. These checks make no new simulator or
physical-device claim.

## Frozen preparation and scoring

Exact preparation review approved the52-file/1216-input candidate before use.
All36 outcomes completed before scoring, with218 posterior islands and726 bound
output files. The preparation consumed1212 distinct input bindings; the archive
also retains the native CLI build/source bindings. Every case is available.

- `development-preparation-1/preparation-complete.json`:
  `828b086695b2605c7fb584fef162d32ee5fec95e7d81417e644070140e245344`.
- `PredictionFreeze/manifest.json`:
  `f682396c843b9872e31cac4450bfbe529957320e7af7942f6e4fdc967a913d17`.
- Separate scoring-only `EvaluationFreeze/manifest.json`:
  `e61d28de73da3c8b8382d039ed43680341c3afa4d586fde44c8647327a7df677`.
- `development-comparison-1/evaluation-complete.json`:
  `6d97653b8cd921998ae8d0c15eab5a878e2ebaec6b986642bbe04bb6509d7d86`.

The first archived scorer was not used. Review required restoration of all36
MappingSnapshots before annotation intake, exact equality of preparation code
bindings and binding the actual executing evaluator. A separate immutable scorer
implements those fixes and handles a text-only anchor without an audio time.
Its11 tests pass normally and with `-O`; the130 preparation tests remain unchanged.
The exact scorer and actual prepared outputs were independently reviewed before
scoring. No adapter, temporal rule, threshold, label or prepared map changed.

Native source-v2 closed decoding and unchanged eligible/split/history checks
validated the existing annotations. That intake also decodes the retained held/
history sets; it computes no new F held result. Both development comparison runs
produce byte-identical reports and completion stamps. Every original case and
negative denominator is retained; no timestamp padding or threshold sweep.

```sh
python3 -B LocalReports/T04F-Localized/CandidateFreeze/prototype/run_localized.py prepare LocalReports/T04F-Localized/CandidateFreeze/manifest.json 7af860a3cf16edf9fa4958a0d4fd8e9ea1d0d9a7bc38ff3b92a61ada66994bcc
python3 -B -m unittest discover -s LocalReports/T04F-Localized/EvaluationFreeze -p 'test_*.py'
python3 -O -B -m unittest discover -s LocalReports/T04F-Localized/EvaluationFreeze -p 'test_*.py'
python3 -B LocalReports/T04F-Localized/EvaluationFreeze/evaluate_localized.py LocalReports/T04F-Localized/EvaluationFreeze/manifest.json e61d28de73da3c8b8382d039ed43680341c3afa4d586fde44c8647327a7df677 LocalReports/T04F-Localized/development-preparation-1 828b086695b2605c7fb584fef162d32ee5fec95e7d81417e644070140e245344 LocalReports/T04F-Localized/development-comparison-1
```

Output directories are create-only. For repeat preparation, supply a fresh
`--output` directory; for repeat scoring, use a fresh final output argument.
The original directories remain immutable.

## Results and decision

| Pair | Strict correct / main | Wrong | Unmatched | Correct trusted seeks within2s | Quiet lookups / checks |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alice |9/11 |0 |2 |9/9 |0/1 |
| Oz |5/6 |0 |1 |5/5 |0/6 |
| Pride |8/11 |0 |3 |8/8 |0/1 |

Joint source/onset successes with the owner's0.5 wall-clock second budget:

| Pair |0.75× |1× |1.25× |1.5× |2× |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alice /11 |4 |7 |7 |8 |10 |
| Oz /6 |3 |3 |5 |5 |5 |
| Pride /11 |5 |8 |8 |8 |8 |

All joint-success expected seeks are within2 original-media seconds, including
Alice's one pending-empty onset. That pending case is distinct from an exact
trusted fixed-point lookup. No early support or wrong-sentence lookup occurred in
these36 cases. All8 quiet checkpoints are available and unmatched. There are0
text-only anchors and0 gap intervals in this development split; those behaviors
have no new measured acoustic result here. The separate generated text-only test
is not a replacement for corpus coverage.

At1×, three mapped Alice onsets are0.678–0.999s late and two mapped Oz onsets
are0.539–0.624s late. At0.75× there are6/2/3 over-budget onsets; these remain
failures even where a later fixed checkpoint looks correct. Acoustic uncertainty,
independent-word rejection and original-material vetoes also leave gaps. Alice002,
Oz006 and Pride003/012 have no new expected-sentence seek. Pride010 has a seek but
is unmatched at its checkpoint. All remain in the original denominator.

**No-go:** every pair fails95% at every required rate, before any new phone work.
Strict correspondence is22/28 versus the unchanged D control's28/28 and C's26/28.
The original full-context E development joint counts remain6/4/10 at0.75× and
7/5/11 at1× (Alice/Oz/Pride), and its held results remain unchanged. These controls
have different timing context; the F target-centered clips do not prove a causal
full-book provider comparison. No posterior certainty, low quiet count or correct
seek timing rescues the missing/late narration coverage.

Closure survivors across the12 clips are3032/2964/3470 original units, with
21/27/33 sentence instances withheld for missing new first timing. Counts repeat
source material across clips and are not distinct-book coverage. Compute-only
case totals are5.073/4.942/8.407s on this Mac, excluding model inference and
source/input preflight. Retained CTC emissions were reused. No peak memory,
battery, thermal, locked-screen, offline phone or visible-rendering result follows.

The conditional full-book policy, reused held comparison and native integration
were not taken after this development failure. T05 remains blocked. The failure
does not establish that all on-device engines are infeasible.

## Concrete next local proposal

T04G should test one genuinely different independent local provider:
WhisperKit's compressed large-v3 Turbo model, with its native word timestamps. This
changes model weights/tokenizer and timing estimation; it does not rerun the
unchanged failed `small.en` or CTC routes. The SDK documents word timestamp
output and recommends `large-v3-v20240930_626MB` for iOS/macOS; that recommendation
is external context, not BookSync accuracy or device-resource evidence.
[Official SDK](https://github.com/argmaxinc/argmax-oss-swift),
[official Core ML model repository](https://huggingface.co/argmaxinc/whisperkit-coreml).

Before inference, verify compatibility against the already installed/pinned SDK,
pin exact model/tokenizer revisions/files/bytes/licenses, and reject implicit model
fallbacks. Keep the experiment isolated, English-only, audio-only prompting and
fully local. Freeze and independently review the executable, model, deterministic
configuration and complete input closure before the first audio inference;
prepare all36 original development outcomes before scoring unchanged source-v2 labels under the same
source-first/literal-coverage, onset/seek, quiet and uncertainty rules. New ASR
units require fresh native source association; ownership cannot migrate by equal
word strings from Apple's original units. Report all failures and compare the
old controls separately. A promising result still requires a reviewed full-book
policy and actual phone gate before T05.

The distinction matters: a CTC character-emission boundary is not automatically
a physical speech onset. A recent independent study documents that limitation;
it does not diagnose every BookSync error or predict the new model's outcome.
[Where Words Begin and End](https://arxiv.org/abs/2610.17782).
If the upgraded local provider is insufficient, scope an off-device boundary-
trained/phonetic alternative separately, including compatibility, privacy,
retention, cost and explicit transfer consent before private-content upload.
[MFA's distinct phonetic alignment workflow](https://montreal-forced-aligner.readthedocs.io/en/latest/user_guide/workflows/alignment.html)
is a concrete evaluation option, not an iOS integration or service already chosen.

## Independent review outcome

Exact preparation and scoring/source-output reviews passed after the documented
fixes. Independent final numerical recomputation (without importing scorer
algorithms) reproduces every case/metric and all2000 evaluation bindings, with
unchanged annotations/C/D/E controls and byte-identical repeated reports. The
exact five-document staged review and follow-ups pass after correcting historical
baseline numbers and stale progress wording. Completion records this reproducible
no-go in T04F's separate detailed commit; it accepts no application/phone route.
