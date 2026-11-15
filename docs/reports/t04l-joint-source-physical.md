# T04L joint source/physical assessment

Status: reproduced prerequisite stop before model/audio execution, 2026-11-14. [Contract](../decisions/joint-source-physical.md),
[plan](../plans/2026-11-14-joint-source-physical.md).

**Outcome:** the frozen complete-ASR pronunciation policy stops on4 numeric words
with10 incidences. Their complete phone alternatives number795,795,1590 and2383,
exceeding the prospective256-alternative per-word cap. The same complete lexical
plan reproduces in both fresh namespaces and both cached recomputations. No word
is dropped and no pronunciation/G2P or acoustic model is loaded. This is a bounded
preparation-policy no-go, not an acoustic result or evidence that local alignment
cannot work. T05 remains blocked. General capacity/representation work is the next
prerequisite; operational source/physical constructors remain unimplemented.

T04K commit `1d049c1` establishes source-correspondence candidates and an unresolved
physical/admission relation. No replacement authority is inherited. The proposed
recipe separates qualified native source origin, whole physical origin and every
old-material retirement/residual relation; exact selection, occurrence and boundary
proof still need independent design review before implementation.

Read-only installed-source/official-documentation inspection confirms the existing
14 local English assets omit G2P. The prior pinned upstream49-entry tree
`05ffd3f32ce96d8dc6474239b967ee72c3eaf28261557520161282bada4c4a11` lists six
US G2P files at revision `1009e3c6c689f10875146a5e4e5c2233f8eaf922`, including
model.fst LFS SHA256 `001bc21fe1934f3b1e86ae006aca9673c6be60de33698101396bec8545b3f7f3`.
The source-only transcript assessment and pinned public G2P asset intake now
complete and reproduce. No G2P/phonetic model execution, fixture conversion,
candidate map/scoring or phone work has run. The precise stopped preflight is
the T04L deliverable; executed-result review passes, with exact whole-change
review recorded below before commit.

Independent design review finds the layered direction defensible as an experiment,
not universal word-identity proof, and permits source-only planning/API inspection/
abstract guards. Exact occurrence, carrier, boundary, residual and dependency
semantics remain pending before operational implementation or model execution.
Intrinsic facts must not depend on admitted maps or cleared vetoes; every retirement
needs its own complete ledger. A removed/OOV middle unit must not create adjacency
or a hull that erases its material; late boundary failure restores exclusions.

Native checkpoint inspection shows full segment text and timed runs are separate;
F's timed-unit export can omit untimed lexical context. Full-window planning must
bind complete original segment lexical order and preserve opaque unknown identities,
with native run/audio ordinals distinct from decoder-word ordinals. It must not
call the concatenated timed export a complete observation. Evidence-only anchors
receive no map/seek/coverage credit, and cannot independently authorize retirement.

## Source-only complete transcript adapter

The preparation notes below retain the successive pre-run states. Current executed
results are recorded at the end of this section.

`BookSync/Alignment/FullTranscriptProjection.swift` uses the existing native
`MatchingTokens.words` profile for complete segment text and ordered whole timed
runs. Earliest/latest embeddings agree only for unique placement; ambiguity makes
the entire segment opaque, unmatched words retain untimed identities, and impossible
embeddings fail closed. Original run ranges are metadata, not invented word times.
Native indices/audio offsets and complete decoder ordinals are separate and local
to the exact captured checkpoint. The output is Encodable-only; importing it needs
checkpoint revalidation, not trust in headers or retained run metadata.

Ten generated Swift tests pass debug and optimized builds. They cover untimed
middle words, whole multiword runs, repeated ambiguity/unique repetition, full
opaque text, nonrepresentable runs, cross-segment ordinals, bounded comparison/text/
complete-token budgets and cancellation at entry. Retained missing-implementation
red log precedes implementation. Independent read-only review approves the unused
projection/fixes and separately checks16317 exhaustive tiny embedding cases; that
is an independent algorithm check, not extra compiled-test coverage. No source
qualification or model/operational replacement behavior is approved.

A read-only checkpoint command is under generated IO verification. It captures
bounded bytes, verifies manifest/checkpoint/payload/expected timed bindings and
original ordinals, publishes create-only deterministic JSON outside checkpoint
storage, and prints structured metadata only. The new SwiftPM target is developer
tooling; it does not activate synchronized reading or change phone preparation.
No real-checkpoint preflight has run yet. Foundation bounded-read/synchronization
APIs were checked against installed compilation and Apple's official
[read documentation](https://developer.apple.com/documentation/foundation/filehandle/read(uptocount:).md)
and [synchronize documentation](https://developer.apple.com/documentation/foundation/filehandle/synchronize().md).

The checkpoint command's6 generated IO tests now pass debug and release; independent
read-only review finds no material issue. Its supplied native-source hash remains
an artifact reference: the parent must bind the original F artifact, slice producer
and actual binary before real-checkpoint use. The full SwiftPM regression run
passes all7 test products (171 tests reported by Swift Testing), with no physical
phone or phonetic-model claim. The optimized binary SHA256 is
`70167845618964569bd36a79724a7e677bf284a1fad1647f0c8deb3d952faa87`.

A finite source-only parent assessment is being prepared. It uses original selected
observations plus immediate valid neighbors, complete original input windows and
all timed native units irrespective of qualification. It will run every source
job twice against the same output, exercising exact cached recomputation, in two
fresh namespaces. Captured checkpoints/transcripts remain unchanged. This metadata
phase deliberately restarts after an interruption, preserving the abandoned run;
no audio/transcription work is discarded. It does not replace the durable model/
app preparation orchestration required before accepting a product route.
No complete real-checkpoint assessment or new asset/model/audio work has run.

The source-only parent now has6 generated Python scope/controller guards passing
host/pinned restricted normal/optimized. They retain all36 identities, ignore
manual/crop values when fixing selected+adjacent observations, retain every timed
unit regardless of eligibility, reject stale checkpoint/decoder identities, and
exercise the actual finalizer with an earlier log changed by a later job. Native
stdout, stderr, metrics and projection hashes are derived from captured/computed
bytes before the final full output recheck. Supervision reuses the exact I v2
membership-aware implementation; metadata children are limited to60s/512MiB.
The compiled binary, original F/source/checkpoints, slice producer, current native
sources, SDK and complete runtime closure are being frozen for independent review.
No real-checkpoint child, model, asset download or audio conversion has run.

The first TranscriptPlanFreeze `75eb94ad0f9176aab267114ce9e97529ad2dee19a0cc9c55ef343c97009ded65`
(230 files/30530 bindings) passed metadata/runtime/sandbox preflight only. Independent
review verifies the105-observation scope, all checkpoint/envelope identities and
97318 timed bindings directly against F raw units, including unqualified units,
plus the exact I v2 supervision code. It requests that the two Swift guard source
files be archived/bound along with their already-bound logs before full execution.
No checkpoint child has run. A bounded-memory implementation refinement also
loads one book at a time; it changes no scope, projection or source criterion.
A new exact freeze/follow-up review is required.

TranscriptPlanFreeze2 `d551eca064d9f59f2f46414b8dba7fbe1a66b3dcb24a2c656052cfeefaa523d9`
was prepared with both Swift guard sources archived/bound and one-book-at-a-time
source loading; it remains unexecuted. Before final review, root found that the
parent entry also needed the existing I SIGTERM-cancellation context so a stop
reaches owned-child cleanup. That integration is now wired; a generated entry
check proves installation, structured cancellation and handler restoration. All7
Python guards pass four modes. The native binary and source criteria are unchanged.
A final exact freeze/fix review precedes any real-checkpoint child.

`available`/`allRequiredInputsProjectable` in this source phase means only that the
complete lexical projection was exported. An ambiguous segment can remain wholly
opaque; native placement, source qualification and operational prerequisites are
not implied by lexical exportability.


Final TranscriptPlanFreeze3
`b630f8227f8f015dac7b49004c0d4a7b8de3f0517507c72bc64ec9196376c0d7`
contains232 archived files/30541 prior input bindings. Independent exact follow-up
review approves two complete105-job source-only runs with a cached recomputation
of each export. The parent extends this to30774 run-input bindings. Both runs
finish successfully; all105 fresh/cache pairs match. Completions:

- Run1 `fa5d40b3020276a0eea87e76adedc13616ff7590b4c92760714aedc8ecec7d32`.
- Run2 `b9a7732ea4afc9a5d8581e4f36e037101e037aba2a4ec33b61a999965f91adb7`.
- Shared summary `bef39c7b3ce5266bf0b7e07411dd6224ced8d3f80d1312a054df3263cc74bf79`.
- Comparison receipt `dc24c33143abb2d456717d980ec1186e840def934ed9e7cffa866e88294b420c`
  binds1895 files, rechecks every run input and output, and compares211 outcome,
  projection and summary artifacts byte-for-byte with no normalization.

| Public pair | Observations | Complete words | Native timed runs | Opaque words |
| --- | ---: | ---: | ---: | ---: |
| Alice |33|27530|27528|1|
| Oz |36|33557|33536|1|
| Pride |36|36260|36254|3|
| Total |105|97347|97318|5|

The97342 timed words include24 additional words inside multiword native runs;
5 complete-text words have no timed origin. There are5506 uniquely embedded and
2 empty segments, no ambiguous segments in this assessment, and33 untimed
characters retained. This resolves the bounded lexical-export prerequisite only.
All opaque identities, original untimed exclusions and qualification distinctions
remain. Native source/physical replacement, G2P, audio, model, map and score gates
are unchanged. Independent read-only recomputation verifies all30774 inputs,946 outputs per
run,1895 reproduction bindings, the runtime inventory and all420 clean process
receipts. It confirms every count and exact reproduction; no material finding.


## Public pronunciation asset intake and native checks

Exact reviewed public-byte intake `G2PAssetIntake1`
`fdccddeffb88bdbd83dc7ce3cb9bf43cb7315d33063857d97872ab5859a4e41a`
archives12 files, including producer, unchanged bounded asset helper, pinned
metadata/legal files and21 generated guards passing normal/optimized host Python.
Six CC-BY-4.0 US G2P assets totaling38950204 bytes download from the same pinned revision;
every Git/LFS identity and the copied legal-file Git identities are verified.
The receipt `2db78ec15f16c385dcc7640dcb8affbc8cda373319c9d094599442afe6f44686`
and stdout reproduce exactly on verified-cache replay. H's14 assets and pinned
runtime are unchanged. This is asset intake only, with zero model loads/jobs.

Read-only metadata confirms Phonetisaurus architecture, grapheme order2,
separator`|` and unicode decomposition disabled. All78 metadata phones and all69
non-epsilon output symbols map to the existing acoustic phone inventory. No model
has been loaded; this is a declared-inventory compatibility check only.
The complete ASR vocabulary has6303 unique words:6021 present in the existing
lexicon,238 alphabetic unknowns,43 integers and1 ordinal. A proposed general
[pronunciation policy](../decisions/english-pronunciation-policy.md) preserves all
original words and enumerates bounded letter/number phone hypotheses before audio.
Eight generated lexical/hypothesis guards pass host normal/optimized, with red
missing-implementation logs retained. Exact complete vocabulary planning and any
model producer/run still require independent review; no EPUB word list is used.

The unsigned iPhone Release app build passes using existing Xcode/SDK. The full
iOS27.2 simulator run on iPhone18Pro `4218EBC6-856E-448B-865D-58BC8EA81360`
passes76 test methods, including all10 new projection methods;132 leaf executions
pass,0 fail,10 intentional methods skip. This is simulator/compiler evidence,
not physical-iPhone timing, thermals, transcription or visible-latency evidence.
Commands/logs: `ios-release-build-1.log`, `ios-simulator-test-1.log`,
`ios-simulator-summary-1.json`, `ios-simulator-tests-1.json` and
`SimulatorFull.xcresult` under the ignored L root. A premature result-bundle read
before the test process finished failed because its Info.plist was not ready;
the final completed bundle and process exit0 are the evidence above.


Independent asset-result review verifies all6 files,38950204 bytes,12 input/legal
bindings, exact stdout reproduction and empty stderr. It independently confirms
the declared phone inventories and6303-word vocabulary split. Source-only lexical
policy review permits complete vocabulary planning; before any model freeze,
exact n-best/dedup/tie semantics and new-entry priors must be explicit. The draft
now fixes the pinned API's3 unique output strings, minimum-cost deduplication,
cost/phone ordering, exact two-run reproduction and uniform`1/N` new-entry priors,
while preserving existing dictionary values. Model execution remains unapproved.

The source-only lexical planner has16 generated methods passing host/pinned Python,
normal/optimized; its guards include complete opaque incidence, deterministic
vocabulary without reordering decoder words, whole numeric alternatives, strict
G2P spelling, phone/score/overflow failures, corrupt cache and stale final inputs.
VocabularyPlanFreeze1 was prepared but not executed or submitted for execution
approval: root found that the freeze producer itself was not archived. A new freeze
archives the producer before exact review. No model/audio work is involved.


## Complete lexical result and stop evidence

VocabularyPlanFreeze1 `ed8c21404e03068e92e5a0356836c90218d64e5ce986e49f4867dd5ea3cd70ed`
was prepared but never executed; the omitted freeze-producer archive was corrected
before review. Final VocabularyPlanFreeze2
`9476a95b0d5280450e65eb45849ed296f215d74560b59b4b60413bbe1cdf6131`
contains16 archived files/32724 external bindings. Exact independent review
approves two complete source-only plans and cached recomputation only, verifying
canonical33/36/36 observation scope, all5 opaque incidences and the unchanged
27727-file/1818-raw-link runtime. It grants no model/audio/operational authority.

Both fresh runs and both exact cache recomputations finish, preserving6303 unique
words and97347 incidences. Outcomes:6021 existing dictionary words,238 pending
alphabetic G2P items,40 complete numeric entries,4 unresolved numeric entries.
`readyForG2P=false` is the required stop, not a missing job or hidden denominator.

- Shared plan SHA256 `359eea40d6c3bfb27096ced6ff7c5356ab7cadbe0c21d220e5d32703be7cce6a`.
- Run1 completion `814414b5611d397ff61ded8e653dc6fc0c404f0d9a2ae030bebb27539b56f57d`.
- Run2 completion `33bbd8e03ec2cdab32e2257515959213e8d3112bf14703a6f5d17c19915e77db`.
- Reproduction receipt `b5f32e059c092ac129024ef67d2eaa03b83fe909b2dfb49211825b9bfffcb5ec`
  binds18 artifacts, verifies all32741 run inputs and complete output/marker sets,
  and compares full plan bytes plus each run/cache stdout pair, with empty stderr.

The separate count-only audit
`a47537907c34c4865483024644eed8a87f5405121e81f60dee7e341a5cb3b4ae`
checks every one of44 numeric words using the exact frozen phrase policy and all
existing component pronunciations. It publishes counts only, not a usable expanded
lexicon. It confirms40 complete within-capacity sets and4 genuine over-capacity
sets:795/795/1590/2383 distinct alternatives,30/29/32/32 maximum phones and
2/3/4/1 incidences respectively. No component is missing. Every blocked set exceeds
256; silently choosing a subset would violate the frozen policy.

All44 sets together contain5880 distinct per-word alternatives. With the75422
unchanged original dictionary records and at most714 future G2P records, the
arithmetic upper bound is82016 records, below the original100000 global lexicon
limit. This suggests a general capacity or graph-representation revision is worth
reviewing next. It is not evidence of prepared G2P compatibility, memory cost,
acoustic accuracy or a passed resource limit. Do not raise the frozen L cap or
rewrite its failed outcomes. T04M will define the next general policy first.

The proposed operational contract incorporates reviewed own-carrier-only and
transitively intrinsic proof-DAG rules, immediate original lexical neighbors,
actual two-sided boundary domains, explicit evidence-only anchor lifecycle and
occurrence-class frame uniqueness. Six abstract generated graph guards pass host
normal/optimized, including a bootstrap cycle with independent roots. The helper
only checks node types/acyclicity; real source/path/context/boundary certificate
constructors and their required dependency signatures remain unimplemented and
unapproved. No raw neighbor is promoted by a qualified-counterpart label. The
known lexical stop precedes that operational stage, so no claim of a complete
operational recipe, changed source qualification, timing map or acoustic score is
made. A later task must settle/verify those constructors before fixture audio runs.


Independent read-only result review rehashes all32741 run inputs and18 reproduction
bindings (32756 distinct paths in their union), all completion/output dictionaries,
both exact plan/cache pairs and empty stderr. A separate stdlib implementation
rebuilds all6303 entries/97347 incidences from the105 original projections,
including all5 opaque identities, and independently rebuilds the English numeric
grammar and complete Cartesian/deduplicated products for all44 branches. Every
outcome/count above matches, with no material finding. It confirms that the frozen
capacity stop satisfies T04L's explicit stopped/no-go acceptance while leaving
model/acoustic/operational/route claims unestablished.


## Final independent change review

Independent read-only review approves the exact13-file code/test/configuration/
documentation patch `22aa3476357061225cfd0de95c5425187cc2623bc269889b1263fbc2732c4832`
and detailed commit message `77c0fc3806d6088291e514a72a4bb8a66959b34d7b771e07efde6c5466ca73f0`,
with no unresolved material findings. It confirms all four native implementation/
test file hashes, Package changes, the10-test-only Xcode membership, simulator
method/leaf counts,171 reported SwiftPM tests,71 relative Markdown links and staged
whitespace. The projection has no production consumer; no model/operational/route
acceptance is implied. Conditional plan stages stay unchecked. The final evidence
entry/status wording receives a narrow exact follow-up before this task's commit.
