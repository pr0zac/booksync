# T04M pronunciation capacity and lexicon preparation

Status: complete lexical capacity gate clears and reproduces. ModelFreeze3 has
independent execution approval; two fresh jobs and two checkpoint replays pass.
Complete independent result review passes. This report records stages chronologically;
statements about unexecuted models below describe those earlier stages.
Dependency T04L `a502cb9`. [Policy](../decisions/pronunciation-capacity-v2.md),
[plan](../plans/2026-11-14-pronunciation-capacity.md).

T04L's immutable complete source-only preflight stops on four numeric words with
795/795/1590/2383 alternatives under its256 cap. M proposes a general4096-per-word
cap and preserves the global100000-record limit, accounting for every original,
numeric, pending-G2P and implicit-unknown record. L's results/inputs are untouched.

Generated capacity tests retain the red baseline: the original implementation
rejects a289-alternative product and lacks the aggregate-budget guard. Real-data
planning and G2P model execution require separate exact independent review.


Prospective independent review accepts the general policy with an incremental
aggregate-allocation requirement and exact4096 positive boundary guard. The
integrated planner now reserves all existing records, worst-case pending G2P and
implicit unknown capacity before number expansion; each expansion receives only
its remaining budget and stops rather than retaining a partial set. Generated
actual-planner spies prove that exhausted budget prevents later construction.
All25 generated methods pass host/pinned Python normal/optimized. Earlier fixture
expectations omitted the implicit unknown in tiny test dictionaries; those
expectations were corrected, with the failed log retained. No source rule changed
in response to sample accuracy. L's inputs and outcomes are untouched.

Actual complete vocabulary planning still requires exact integrated freeze review;
model producer/config/runtime and G2P execution remain separate later gates.


Exact independent review approves VocabularyPlanFreeze2
`fc7f408cd52d26f8c098327e3fb78f764c0d6ffe1370993e0fd9ec9cd8efad7f`
for two pure lexical plans and exact cached recomputation only. It verifies all18
archives/32719 external bindings, unchanged105-source roster/assets/runtime, exact
4096 positive and aggregate-exhaustion guards, and incremental construction limits.
Freeze1 `64116b18f89d240a9c0b55fa17e0b99ee58e860b69697793eaecfaeba1fb9174`
was prepared but not executed: the generated-guard sandbox profile binding was
added before exact review. No model/audio/native/qualification/retirement/map or
scoring execution is approved by this pure planning gate.


The first complete plan and its exact cache recomputation finish with no unresolved
word:6021 existing words,44 complete numeric words and238 pending alphabetic G2P
items, retaining all6303 words/97347 incidences. Actual numeric records total5880;
the complete worst-case record forecast is82016, including714 pending G2P records
and0 implicit-unknown records because the original dictionary already has it.
Run1 completion `0a4265e9ea0ffbb3397f0249c334374add1d836d8f3242c3bb55fc61935f9cd3`,
plan `bc78492fe09a80ed774ba0aa42634e9b6317b9758165df17cab4b5cf1aa5fd83`.
This clears the new lexical capacity gate only, not actual model compatibility.

Pinned installed G2PModel source prefers `graphemes.txt`/`phones.txt` over legacy
`.sym` files when both exist. Read-only inspection finds the old/new tables are
not interchangeable:312 shared grapheme IDs and31 shared phone IDs differ; the
`.txt` output table also has one additional phone. Atomic grapheme membership is
identical and covers all ASCII letters/apostrophe, so the lexical precheck's
membership result is unchanged. Any actual model producer must use and validate
the API-selected `.txt` tables, check model/label compatibility and never load the
legacy tables merely because they are present. No FST/model has been loaded.


Both fresh plans and both exact cached recomputations now match byte-for-byte.
Run2 completion `b7f821f53d7fbf19f1a46d4402b63ecad59da656e813ffee788abbb4165fcfa9`.
The strong reproduction receipt
`7a44ab7d256be484009ce6bf9f398883d2366f6f4374dc3d5ad89f45e4dc12b1`
binds13 artifacts, verifies32738 run inputs/complete output-marker dictionaries
and asserts all count/budget fields in addition to exact full-plan/cache bytes.
The earlier byte-comparison-only receipt is retained; this complete receipt is
used for the result. No model or audio inference has run.

Independent stdlib-only review reconstructs all6303 entries/97347 incidences,
all44 number grammars/complete phone sets and the82016 forecast without importing
the producer. It verifies all5 opaque identities, every original-record reference,
32738 inputs/13 reproduction bindings,27727 runtime files/1818 raw links, complete
marker/output dictionaries and both cache pairs. Only the4 previously blocked
numeric entries change relative to frozen L; every other source/incidence/entry
is exact. No material result finding. The238 actual G2P outcomes and `.txt`/FST
compatibility remain unverified; `readyForG2P` is lexical eligibility only.

Static independent API review confirms explicit3-best Phonetisaurus construction
and `.txt` selection; all70 non-epsilon text-table phones map to the acoustic
inventory. It accepts precreated owned`b"{}\n"` scratch config with effective-path/
byte checks and no user-wide config or high-level workers. MFA import has broad
module/cache side effects and must not be described as side-effect-free. Actual
model-intake compatibility and IO/supervision remain separate exact pre-run gates.


## Generated model worker and pre-run review

The worker/parent/launcher is implemented but has not executed a pronunciation
model. Initial ModelFreeze1
`3277f9bec18affecdfec71acf1133215279fb449aac3c466e42e5682881bae28`
(28 archives/32803 external bindings) is unapproved and unexecuted. Full independent
review identifies three issues: parent restoration checked only old-prefix/counts,
actual imported native modules were not tied to the runtime inventory, and outer
bootstrap mkdir could follow an existing symlink before sandboxing. The immutable
archive is retained; current fixes require a fresh exact freeze/review.

The revised parent reconstructs the complete expected lexicon from frozen source
and original records plus validated word outcomes, comparing every payload byte,
variant/prior and raw/backend-planned count before accepting it. Actual native wrappers,
extensions, rewrite and MFA/config/generator/data modules are bound by canonical
runtime path/hash and exported-class identity before FST parsing. All bootstrap/
cache destinations are checked before creation/exec; inner directories use the
same check. Generated negatives cover rehashed tail omission/variant/prior edits,
preloaded wrong-path modules and symlink targets left untouched with no exec.

Earlier subset review also found sequential cache preflight, callback-object aliasing
and native verify before graph-budget checks. Red/green guards now require all
cached words to validate before model loading, accepted payloads/returned rows to
use canonical byte snapshots, and bounded graph scanning before native verify.
Full cached produce still loads/verifies the model; only word inference is skipped
unless explicit replay is requested. No model-free cache claim is made. Backend-planned
pronunciation count includes an implicit unknown when absent; raw count is reported
separately, and the backend-planned forecast/global bound has an absent-unknown guard.


Revised ModelFreeze2
`83fb665fa6efdde156c4432ed6204ba85674369f0baf43d576dd82d67404cf70`
archives30 files/32815 external bindings. All38 generated model/IO/checkpoint/
restoration/ownership guards pass host and pinned Python, normal and optimized,
with offline/write-restricted pinned runs. Exact full-fix/closure review is pending;
no native model job has run. The proposed execution remains two fresh238-word
pronunciation jobs plus two explicit replay verifications,300s/2GiB per process
group, and no audiobook/audio/acoustic/model-to-source qualification operation.


Exact independent ModelFreeze2 follow-up approves two fresh238-word G2P jobs and
two explicit cached replay verifications, including same-frozen-job interruption/
resumption. It rehashes all30 archives/32815 external bindings (32845 distinct),
canonical word scope,6 assets, source plan,27727 runtime files/1818 raw links and
unchanged I-v2 supervision, and resolves all3 full-freeze findings. No unresolved
material finding. Execution remains300s/2GiB sampled aggregate RSS per group,
offline/owned writes; no acoustic/audio/source-qualification/map/route approval.
Run1 has started. Result/reproduction/resource verification remains pending.


## First native attempt: outputs produced, strict verifier stops

ModelFreeze2 run1 attempt001 exits0 with all238 available word outcomes and an
82016-record raw/backend-planned lexicon. Graph/table compatibility checks pass:923621
states,1740812 arcs,349 input/71 output symbols, embedded tables present/matching.
Native group wall38.251353791s, maximum sampled RSS1023262720 bytes, reaped with
0 surviving members and2 empty post-reap snapshots. These are Mac observations.

The parent rejects the attempt because stderr is nonempty. No accepted global
completion marker exists. The exact64-byte OpenMP179 diagnostic has SHA256
`cac246557f41f69633f58d838e666821f128a69865a37bdf25e835258563db64` and one final
newline. All238 checkpoints and provisional outputs remain unaccepted/preserved;
this is a diagnostic-policy stop, not acoustic accuracy or a completed M result.
A read-only post-failure check verifies all32846 candidate/input/archive bindings
and unchanged prefix/raw links; receipt
`c14b3aa705daddba4bfe11290b7a16ad0f6d8557612cfc756e4e03967f754767`.

Independent static review permits implementing a new narrowly versioned diagnostic
policy, followed by fresh exact review before new model jobs. It keeps every data/
resource check and accepts only empty or the exact single observed warning. All
other/mixed/repeated/modified stderr rejects; warnings, duplicate detection and OS
restrictions remain enabled. A generated literal initially included the extra
newline added by console rendering; raw-byte inspection corrected it to the exact
64-byte file, with failed/green logs preserved.

The consulted current upstream LLVM source is retained as2151545-byte HTML,
SHA256`fc9b077e98362bcb797c8980398f1ddfcb84482779d323c4a19a15505445aec2`.
Its fixed/tmp→environment fallback is consistent with the warning. It is not source
identity proof for conda llvm-openmp23.1.5 or proof of the actual syscall/errno.
The next freeze binds that reference plus the existing package/libomp identities.


## Revised exact execution approval

ModelFreeze3 `e3a2033a217e8dd3940f84a5d6bea09618c25b0f924b46855f6987fab269f10c`
archives32 files/32830 external bindings. All40 unique generated guard methods
pass host/pinned normal/optimized. Exact independent follow-up rehashes the complete
closure and unchanged runtime/raw links, validates the exact64-byte classification
and retained acceptance checks, and approves two fresh238-word jobs plus two
explicit cached replays. Model2 remains unaccepted. No audio/acoustic, source
qualification, map, scoring or route approval. The stale prospective header is
corrected; earlier no-model statements above describe their historical stage.


## Complete pronunciation result and reproduction

Both fresh ModelFreeze3 runs and both explicit cached replays pass the unchanged
process/prefix/input/module/table/word/lexicon checks. All238 previously pending
words have3 validated alternatives,714 generated records total, with0 unresolved.
Maximum observed G2P length15 phones; complete numeric sets total5880 records,
maximum2383 alternatives/32 phones. The complete lexicon preserves all75422 old
records/values as its exact prefix, then every numeric/G2P variant with the fixed
uniform priors. Raw and backend-planned pronunciation counts both82016; the original contains the
unknown record, so0 implicit records are added. The schema field
`compiledPronunciationCount` is computed by pure
`backend_bindings.lexicon_plan()['pronunciations']`, including any implicit unknown.
It is a planned backend count: this job does not compile the prepared records into
a native Kalpy/acoustic lexicon FST or prove that graph's resource/compatibility
requirements. Loading the pinned Pynini G2P graph is a separate real native check.
All6303 scoped words/97347 original
incidences and5 opaque-word identities retain their lexical lineage.

The selected text tables match the model's embedded tables:349 input symbols,
71 output symbols; graph923621 states/1740812 arcs. All9 actual native module
bindings and owned import/config locations pass. Model/table compatibility and
structural phone validation do not prove that any generated pronunciation is what
the narrator says. No audio was used to choose or validate these alternatives.

| Run | Supervised worker wall seconds | Maximum sampled group RSS bytes |
| --- | ---: | ---: |
| Fresh1 | 36.710045583 | 1006026752 |
| Replay1 | 36.507514708 | 1036943360 |
| Fresh2 | 36.276397125 | 1000620032 |
| Replay2 | 36.874467917 | 1040351232 |

Each group exits0, is reaped, has0 survivors and2 empty post-reap snapshots, within
300s/2GiB. All4 retain the exact64-byte classified diagnostic; outer launcher
stderr is empty. These are sampled Mac worker measurements, excluding launcher/
parent verification time. They are not iPhone memory/time, battery, thermal,
full-book preparation or acoustic-accuracy results. Actual model interruption was
not exercised; generated checkpoint/cancellation guards and inherited supervisor
checks establish the tested recovery behavior. Replays recompute all238 words and
preserve original completion markers; they are not model-free cache hits.

Artifacts remain ignored under`LocalReports/T04M-PronunciationCapacity/`:

| Evidence | SHA256 |
| --- | --- |
| Fresh1 completion | `e7786d7288f453029cbf6c474b17a3d28e46ed9599d2d46fecb28252aa9fce89` |
| Fresh2 completion | `eb9ac86c58178e95350255de2979c0a735843916db18348ca77f4edb4a80b1f6` |
| Exact pronunciation output | `d3445f8d47f5bf3a0a42833511005f9573dc1b9376934b12c03fb0577b43663e` |
| Exact complete lexicon | `a9310c1f0a1afa11ebc3be69dde6e4107c90072cad8e6a9ef7138e8fa83b2ecc` |
| Complete reproduction receipt | `4bdaa83ff2c04df45978eee0438714af51cdb1d75b50a303fa01c533ab629081` |

The stdlib-only comparator`/private/tmp/booksync-compare-m-g2p.py` independently
reconstructs every expected record from the frozen source plan, original dictionary
and validated word outcomes. It verifies all32863 run inputs, every248-entry output
binding dictionary in all4 accepted/cache markers, complete process/diagnostic/
config proofs, and all240 byte-identical semantic artifacts:238 word envelopes,
pronunciation output and lexicon. Its receipt binds532 artifacts. Run-specific
scratch paths and process metrics are validated separately rather than normalized
into semantic equality. Execution evidence is namespace-specific as expected.

Commands (repository root; no bytecode/user-site):

```sh
python3 -B -s LocalReports/T04M-PronunciationCapacity/ModelPrototype/freeze_model.py 3
python3 -B -s LocalReports/T04M-PronunciationCapacity/ModelFreeze3/prototype/launch_model.py LocalReports/T04M-PronunciationCapacity/ModelFreeze3 e3a2033a217e8dd3940f84a5d6bea09618c25b0f924b46855f6987fab269f10c 1
python3 -B -s LocalReports/T04M-PronunciationCapacity/ModelFreeze3/prototype/launch_model.py LocalReports/T04M-PronunciationCapacity/ModelFreeze3 e3a2033a217e8dd3940f84a5d6bea09618c25b0f924b46855f6987fab269f10c 2
python3 -B -s LocalReports/T04M-PronunciationCapacity/ModelFreeze3/prototype/launch_model.py LocalReports/T04M-PronunciationCapacity/ModelFreeze3 e3a2033a217e8dd3940f84a5d6bea09618c25b0f924b46855f6987fab269f10c 1 --replay
python3 -B -s LocalReports/T04M-PronunciationCapacity/ModelFreeze3/prototype/launch_model.py LocalReports/T04M-PronunciationCapacity/ModelFreeze3 e3a2033a217e8dd3940f84a5d6bea09618c25b0f924b46855f6987fab269f10c 2 --replay
python3 -B -s /private/tmp/booksync-compare-m-g2p.py
```

Successful artifacts are create-only; do not rerun the freeze into its existing
namespace or edit bound source files. Guard logs`capacity-complete-guards-*-1.log`
record25 methods per host/pinned normal/optimized mode; model logs
`model-complete-guards-*-3.log` record40 unique methods per mode. No production
Swift/build configuration changed in M; no new simulator or physical-device build
is claimed. Complete independent result review passes; exact final-change review
is recorded below. T04N owns operational source/physical constructors and acoustic trials;
T05 remains blocked without an accepted complete route.


## Independent complete-result and final change review

The independent read-only reviewer reports no material mismatch after rebuilding
all238 word identities/714 distinct scored variants, all44 complete numeric phone
products and every82016-record value/default/prior without producer/native imports.
It verifies all240 semantic artifacts, the4 complete248-output markers,32863 run
inputs and532 reproduction bindings (33382 distinct union paths),9 actual module
bindings, all27727 runtime files/1818 raw links, diagnostics/config and process
proofs. A separate stdlib data parser consumes all38942770 OpenFST bytes using the
installed header layout and verifies every state/arc label/destination and both
embedded text tables; it invokes no native model or inference API. This supports
metadata/structural provenance, not pronunciation truth or optimality.

One replay2 terminal zero-RSS observation resolves with the child reaped within
the supervisor's0.3s grace (about0.1104s). All4 clean completion records remain
valid. Do not describe these jobs as having no terminal zero-RSS episode. No
survivor, resource breach or scope change is observed.

The reviewer requests precise backend-planned-count terminology; the report and
execution decision now explicitly distinguish that pure count from native acoustic
lexicon-FST compilation, which has not occurred. The stale prospective no-model
header is corrected. Frozen historical archives and the unaccepted Model2 attempt
remain unchanged. No other material result finding.

Exact staged patch and detailed commit message review passes with no unresolved
material finding. No production Swift or build configuration changed; appropriate checks are
the25/40-method generated suites in4 modes, complete fresh/replay verification,
independent reconstruction, local documentation links and`git diff --check`.


The independent reviewer approves the exact six-file staged patch
`71ef6592996f4a76afaf07d5f7d752ab677c0ec25408f1325ffd95db76fc63d2`
and detailed message
`be943fa9b57554c68871c0bbcabdd12f0482ccc0beecd7cbc3f02bcfbd9c9151`.
It verifies all61 local links, whitespace, unchanged approved artifact identities,
resource-unit conversion and task/spec proof limits. T04M satisfies complete
pronunciation-closure acceptance; T04N remains unchecked and T05 blocked. The
final evidence entry and literal scratch-config notation correction are included
in a narrow follow-up review before commit; neither changes code or results.
