# T04C contextual sentence-association protocol

Status: completed bounded development experiment,2026-11-14. **No-go:** Alice
remains below the unchanged95% main-coverage gate.
This is not an accepted synchronization route. Reused held-out cases informed
the diagnosis; every future comparison must disclose that it is not fresh blind.

## Control and evidence boundaries

Freeze747d125's executable/source and current source-v2 inputs before any matcher
change. The control retains the original exact-token matcher, stitched admission,
whole-unit rules, first-word/80% gate and500ms continuity. Original media,205 raw
windows and all nine proven annotation/history views remain immutable.

Current-source control: development26/28 correct,0 wrong,0/8 quiet lookups.
Held main Alice56/62 (one wrong), Oz58/62, Pride58/62; trusted timing56/57,
58/58,58/58. Quiet lookups are timed3/7/7 plus continuity1/0/0. Pride's source
correction changes both its main result and one quiet lookup relative to the old
source-v1 control; do not attribute those differences to this new experiment.

## One bounded qualification policy

Keep every original exact pair unchanged. Require the original window to have
passed unique-anchor/context/competing-chain checks. Inspect only gaps between
consecutive original exact pairs, never unsupported prefixes/suffixes. Associate
only one source sentence per relation; true insertions/deletions stay unknown.

1. **Isolated spelling variant:** exactly one source/audio token in the gap,
   both normalized ASCII-letter-only words of5…128 bytes, exactly one ASCII
   letter insertion/deletion/substitution (Levenshtein distance1, no
   transposition), and both exact
   flanks belong to that same sentence. This supplies sentence ownership of an
   original ASR unit, never an exact word pair or first-word seek proof.
2. **Definite English expansion:** a closed bidirectional1↔2 contraction table
   below, or two one-token forms with the identical declared expansion. The
   complete canonical group must be admitted/accounted for. Ambiguous `'s`/`'d`
   and unsupported/multiple contractions remain unknown. This may establish a
   first-source-word start only at the group's actual first complete ASR unit.
3. **Literal hyphen join:** exactly two source tokens versus one audio token,
   with equal concatenated spelling and independently proven internal source
   hyphen (`-`,U+2010,U+2011). Require actual native source spelling or exact
   raw sentence/DOM-address evidence; do not join words across plain whitespace.
   The source range must belong to one sentence. No unrestricted concatenation.

Canonical expansion table (normalized English):

```text
I'm→I am; you're→you are; we're→we are; they're→they are;
I've→I have; you've→you have; we've→we have; they've→they have;
I'll→I will; you'll→you will; he'll→he will; she'll→she will;
it'll→it will; we'll→we will; they'll→they will;
can't/cannot→can not; won't→will not; shan't→shall not;
don't→do not; doesn't→does not; didn't→did not;
isn't→is not; aren't→are not; wasn't→was not; weren't→were not;
hasn't→has not; haven't→have not; hadn't→had not;
couldn't→could not; shouldn't→should not; wouldn't→would not;
mustn't→must not; needn't→need not.
```

The ASCII-letter restriction is global to the spelling branch: contractions
containing an apostrophe never enter it, so `she’s`↔`she’d`/`that’s`↔`that’d`
cannot bypass the ambiguous-form veto. Canonical first-word proof requires
sentence-relative source position0 and the actual first complete owned ASR unit.
Recompute literal coverage after every final unit/group veto.

These are generic language/spelling rules, not sample-specific word exceptions.
No threshold search or annotation/time edits are permitted. Every remaining
gap is explicit unknown material and vetoes unsupported continuity.

## Original-unit ownership and progress

Every lexical token in an original ASR unit must be accounted for by an original
exact pair or a qualified relation, and every source position must have the same
sentence owner. Admit whole original timing units only inside unchanged stitched
bounds. Reject partial canonical groups, mixed/foreign owners, ambiguity and
overlap with final unresolved/untimed exclusions; preserve late vetoes.

Retain the control's trusted sentences, seek starts and all original lookup
spans unchanged. New units carry literal/contextual kinds separately. Original
exact pairs contribute literal coverage; the three nonliteral relations above
contribute zero exact-word coverage. A new sentence needs the unchanged80% exact
source-word gate and an actual first-word literal/canonical start. Spelling
variants never invent first-word timing. Preserve existing trusted timing/counts.

Reject newly admitted units conflicting with an existing different sentence or
outside the source/time envelope established by neighboring trusted control
sentences. Canonical groups must remain complete after all filtering. A reversed
or competing source/time result fails explicitly rather than choosing a favorable
observation. New sentence timing cannot retime an existing control sentence.

## Typed internal continuity

The owner confirmed keeping a sentence highlighted through brief internal pauses.
The experiment proposes a3-second hard ceiling; this is an engineering default,
not an owner-selected duration or a calibrated acoustic boundary. Require the
same sentence/observation, consecutive original ASR units and audio-token order,
and adjacent verified source positions (or consecutive parts of the same
canonical group). Permit ASR-segment boundaries; do not use a whole segment's
envelope as sentence evidence.

Whole-unit unknown/foreign material, untimed or unresolved ranges veto a bridge,
including later overlapping context. A new bridge may not override any control
lookup span. No leading/trailing padding, seek-start inference or coverage credit.
Report unchanged timed-unit, contextual-unit and inferred-continuity lookups
separately for every main/quiet sample; saved voice-absence labels remain intact.

## Experiment, freeze and route decision

Start with ignored local native prototypes and focused generated regressions.
Reconstruct the control map semantically before adding associations. Bound work
by existing window/token/unit limits; gaps require only1/2-token checks and one
character comparison, not another global alignment. Use a registry/projection
with actual source proof for hyphens; uncertainty stays explicit.

Evaluate every unchanged development main/negative case. Freeze one reviewed
source/configuration/executable/input closure, then run the full original window
context before inspecting unchanged reused held/reserve results. Failed books
remain unavailable with all main/negative denominators, not quietly omitted.

If promising, integrate separately versioned typed native map contracts and verify
the actual phone route: source signature, offline, long audio, cancellation/resume,
source highlighting and resource use. Mac/simulator output cannot establish those
checks. Preserve all prior results and explicitly record go/no-go. T05 stays
blocked without the unchanged full feasibility gate; no service upload is implied.

## Development implementation evidence (2026-11-14)

The ignored native prototype is under `LocalReports/T04C-Context/Prototype/`.
It keeps the production matcher/pipeline unchanged at747d125. Its runner streams
all205 raw observations, reconstructs the complete v4 map and verifies identical
sentences, spans, gaps, unmatched IDs, exact-pair counts, window reasons and
boundary counts before publishing any candidate. Preparation never reads labels.

Generated native checks:19 qualification,7 source-hyphen,7 contextual relation
and18 original-unit/group/coverage/continuity/cancellation checks pass. A
late-known-foreign regression first failed; a prefix top-two interval-end index
now makes coherent foreign ownership from even unadmitted observations veto new
units and bridges. Unknown/untimed material also remains a whole-range veto.
Original nonlexical runs are rejected by the unchanged matcher rather than
silently discarded. New evidence never changes a control lookup or seek start.

Ten Python evaluator checks pass normally and with `python3 -O`. Validation
uses unconditional checks, exact captured-byte hashes, unioned overlapping gaps
and exclusive output creation. The held comparison
requires the production native annotation decoder, unchanged eligibility rules,
both development/history split exclusions, complete source ID membership and
hash-bound native intake; the frozen comparison below retains every original denominator.

All36 development cases retain26/28 main successes,0 wrong mappings and0/8 quiet
lookups: Alice9/11, Oz6/6, Pride11/11. All26 trusted starts remain within two
seconds. Alice's two unsupported boundary moments remain explicit misses; this
policy does not add leading/trailing acoustic padding. This development result justified one frozen diagnostic comparison; it did not
establish feasibility.

Mac preparation adds1 trusted source sentence per book, with24/37/268 contextual
spans and176/82/149 extra continuity spans for Alice/Oz/Pride. These full-map
counts do not measure correctness. The executable/source/input closure was independently reviewed and frozen before
candidate held scoring. No new phone verification or accepted product route is
claimed.

## Frozen full-context result

The independent reviewer approved all12 prototype source files, bound by
`Prototype/review-source-hashes.json` SHA-256
`a17eda8511457ee43e2a340a6be3bb62d601d11131d611ae5e74c0fc79457080`.
The retained `CandidateFreeze/manifest.json` is
`ad06bf132ad2b33b73bcc623e6ca93354c9f11138b8837ec43029620e9e1cf0c`:
112 source/object/module/executable/policy artifacts,476 input/control/development
pins, including455 immutable current/historical path-hash bindings resolving241 distinct
files. The476 total input/control/development bindings resolve262 distinct files;
absolute/relative aliases remain preserved in the original frozen manifest.
The separate three-job `FrozenRuns/manifest.json` is
`16bab524d85785a6b55c7e967d8b69e78d556e96c8c1c2240e1a7229b3d740ad`.

Each frozen runner completed all original observations before any candidate
held/reserve label was read. Its candidate map is byte-identical to its complete
pre-freeze development map. Every old control timing/span/gap/unmatched ID,
exact pair count, reason and source boundary reproduces exactly. Every current
control lookup retains priority; new evidence cannot repair its existing wrong
mapping. Original annotations and historical source/time exclusions are intact.
These labels were reused and informed diagnosis; this is **not fresh blind**.

| Pair | Current-source control correct | Frozen candidate correct | Wrong / unmatched | Trusted starts within2s | Main evidence: literal / contextual / continuity |
| --- | --- | --- | --- | --- | --- |
| Alice |56/62|58/62 (93.55%)|1 /3|58/59 (98.31%)|56 /1 /1 correct;1 additional wrong literal|
| Oz |58/62|59/62 (95.16%)|0 /3|59/59 (100%)|58 /1 /0|
| Pride |58/62|59/62 (95.16%)|0 /3|59/59 (100%)|58 /1 /0|

Alice remains below95%; Oz/Pride meet the numerical main/timing targets. That
partial result does not unlock product implementation or establish a phone route.
Source-v2 Pride's extra success and quiet timed lookup already exist in the
control; they are not new contextual gains.

Saved voice-absence cases remain20/31/15 for Alice/Oz/Pride. Their candidate
lookups are timed3/7/7, contextual0/0/0 and inferred continuity2/1/0. The control
had continuity1/0/0, so the3-second policy adds one quiet-point lookup in each of
Alice/Oz. These are reported as inferred continuity, without changing the labels
or calling them measured voice timing. The owner's brief-pause preference does
not validate a3-second acoustic boundary.

All remaining main failures are retained: Alice040 (the existing wrong literal
lookup),051,054,063; Oz015,050,reserve-boundary-32-1;
Pride020,025,reserve-boundary-16-2. No failed/unavailable book or annotation is
removed. No numerical cutoff, exception word, label or timing was changed after
this comparison.

## Mac resource observations and reproducibility

Fresh frozen runs were serial on this Mac, using the existing timed transcripts;
no audio was retranscribed. `FrozenRuns/*-resource.log` records actual exit0 for
the candidate plus `/usr/bin/time -l`. An earlier sandboxed `time -l` attempt
completed Alice preparation but its resource wrapper exited1 because `sysctl`
was unavailable; it is retained as `Prototype/alice-run-1.log` and is not used for
the following resource figures.

| Pair | Preparation command wall time | Timed loop + final assembly | Maximum RSS bytes | Peak footprint bytes |
| --- | --- | --- | --- | --- |
| Alice |2.32s|1.114s|234045440|224002840|
| Oz |3.18s|1.725s|294502400|284001096|
| Pride |9.61s|5.217s|822640640|791758048|

The loop timer includes subsequent window reads/matching, boundary/admission work,
control reconstruction and final assembly; it excludes initial matching and
hyphen-hint construction. Complete-command wall/RSS/footprint figures include
those stages and are unaffected by this timer distinction.

These are complete Mac prototype command observations, including source decoding,
indexing, native ownership and audit-artifact serialization. They are not
transcription cost, iPhone memory/thermal/battery measurements or a phone budget.
The prototype does not decode an entire audiobook. Its explicit unit/token/range
caps bound working data, but these Mac figures do not demonstrate acceptable
phone memory. Because the numerical route fails first, no app integration or new
physical-device run is justified for this candidate.

The retained ignored root is `LocalReports/T04C-Context/`. To reproduce locally,
verify every `CandidateFreeze/manifest.json` file/input hash and the three run-plan
job hashes first. All six frozen binaries are retained; source, linked object and
module hashes are included. Source/SDK are the installed Swift6.4.2/macOS27.2.1
baseline, with native arm64 macOS15 target; no new runtime dependency is installed.

```sh
# Run from repository root. Existing output directories are never overwritten.
# Copy a frozen job to a new job file and change only its output to a fresh path.
LocalReports/T04C-Context/CandidateFreeze/bin/context-runner <fresh-job.json>

# Complete all three preparations before running a reused held comparison.
python3 LocalReports/T04C-Context/CandidateFreeze/prototype/evaluate_context.py \
  <candidate/context-map.json> <baseline/map.json> <heldOut.source-v2.json> \
  <new-evaluation.json> \
  --label-validator "$PWD/LocalReports/T04C-Context/CandidateFreeze/bin/context-label-check" \
  --source-index <index-v2.json> --development <development.source-v2.json> \
  --history <historicalDevelopmentExclusions.source-v2.json>
```

Run each frozen `gap-tests`, `hyphen-tests`, `relation-tests`, `assembly-tests`
binary for the51 generated native checks. Run Python tests with:

```sh
python3 -m unittest discover \
  -s LocalReports/T04C-Context/CandidateFreeze/prototype -p 'test_*.py'
python3 -O -m unittest discover \
  -s LocalReports/T04C-Context/CandidateFreeze/prototype -p 'test_*.py'
```

Both modes pass all10 evaluator checks. These tests include wrong/nil/typed
lookups, start counts, quiet/text-only cases, control priority, provenance/retime
rejection, captured-label replacement and overlapping gap union. Post-comparison
verification confirms all112 retained artifacts and476 bindings unchanged. The
prototype and full per-unit audits remain ignored; this task commits the protocol,
results, route decision and next backlog item. Production app/dependencies are
unchanged, so no new simulator, app build or physical-phone result is claimed.

## Decision and next bounded comparison

**No-go for this configuration.** Keep T05 and synchronization UI work blocked.
Do not widen continuity, relax the80% literal/source-first gate or add held-case
word exceptions. The remaining timing edges justify one fixed composition of independently qualified source
ownership and the already measured acoustic-boundary stage before introducing
another speech model.

Proposed T04D: compose source-qualified sentence ownership with the existing T04B
acoustic-edge rule, retaining both frozen configurations. Run one complete staged
pipeline for every book; do not choose the best old/new result per sample. Retain
all control lookups and seek starts, and keep contextual, continuity and acoustic
support separate. Reconstruct source-v2 witnesses from the actual observations;
never transfer old source-v1 token offsets by word value or assume identical
source ranges after the seven merges.

Source-edge eligibility may use complete literal first/final source positions or
one complete definite canonical group at the actual first/final source positions.
The canonical group must remain wholly admitted/owned after every late veto; an
individual expansion unit is not independently sufficient. Spelling variants or
unproven hyphen joins cannot establish an acoustic source edge. Do not relax the
500ms extension ceiling, connected-energy/positive-VAD support, observation-local
features/admission, complete-cell support, all-observation lexical/untimed/raw-gap
vetoes, competing-proposal rejection or original lookup priority. No seek retiming,
leading/trailing padding, new source coverage or per-label policy selection.
This compositional proposal has not yet been implemented or evaluated.

The independent diagnosis shows why ownership alone cannot finish this route:
Alice063 now has6/7 literal words plus a complete canonical first-word group. The
original `You` unit starts9810.64,129.796ms after its fixed target9810.510204;
source association succeeds, but no supported interval reaches that target. All
ten remaining failures are edges: eight leading (1.667–197.551ms) and two trailing
(Oz050325.203ms; Pride02519.444ms). Full per-case source IDs, original unit keys,
proof types and ranges are retained in `frozen-preparation-*/remaining-diagnosis.json`.
The existing wrong Alice040 lookup also precedes the expected sentence's support
and must not be silently overwritten.

Begin with all36 unchanged development cases and generated canonical-edge/late-
veto tests; freeze/review the complete composition before the reused full-book
comparison. If promising, integrate separately versioned evidence and validate
actual phone offline, long-input, cancellation/resume, source locations and
resources. A promising Mac score does not itself select the app route.

If this fixed composition also fails, compare one pinned independent local
English transcription configuration. T04A already assessed WhisperKit `small.en`
(23/28 development) and the pinned CTC route (6/28), both no-go; a new comparison
must identify a materially different configuration or timing authority rather
than repeat those unchanged candidates. See the
[earlier assessment](local-timing-alternative.md). The open-source WhisperKit
[source/configuration](https://github.com/argmaxinc/argmax-oss-swift/blob/main/Sources/WhisperKit/Core/Configurations.swift)
exposes word timestamps; its official
[SDK package](https://github.com/argmaxinc/argmax-oss-swift/blob/main/Package.swift)
supports iOS16/macOS13. These are candidate capabilities, not installed dependency
or accuracy evidence. Inspect/pin the actual release, model revision, licenses,
local-only loading, logging and cancellation before implementation. Use bounded
input and durable original-media checkpoints; the official
[incremental-loading announcement](https://github.com/argmaxinc/argmax-oss-swift/discussions/522)
explains why whole-file decoding is unsuitable for long audio. Preserve Apple's
completed checkpoints and isolate any new provider namespace. A later service
comparison must cover explicit data flow, retention/deletion, cost and owner
authorization before content upload. No new model or service is selected here.

Independent review reproduced all main/quiet/start metrics, preserved control
lookups, map-byte equality, intake hashes, source identities and both split
exclusions without discrepancies. It corrected the distinction between path-hash
bindings and distinct files in this report. Exact four-document staged review
passed without material findings; final timer/completion-status wording receives
follow-up review before the separate task commit.
