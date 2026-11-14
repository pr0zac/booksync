# T04H public Mac phonetic timing assessment

Status: prospective source-policy no-go before acoustic execution, 2026-11-14.
No H audio processing, model acceptance, backend or deployment/private-transfer
choice. T04G's measured no-go is committed
as `651eb28`; the original source/0.5s gate and all labels remain unchanged.

The source-only prerequisite audit finds one of36 targets inside a retained fixed
raw-uncertain interval. A correct implementation of the intended fixed-opaque
policy must mark that target unavailable, so this trial cannot pass its declared
zero-unavailable precondition. Stop before acoustic work and carry the unassessed
provider/remaining acoustic checks into T04I after an uncertainty-provenance audit.
The candidate1 implementation has a separate availability bug; it was never run
and did not produce the audit's result. Preserve its review findings and the
unapproved follow-up snapshot. Nothing here rejects MFA's acoustic quality or
changes the product's allowance for explicit uncertain/unmatched passages.

## Bounded direction

Assess native Apple Silicon MFA in an isolated repository-owned prefix. The
question is whether a pronunciation/phone-based acoustic aligner can provide
useful physical timing while native C qualification remains the independent
source proof. Native MFA is preferred over starting a Docker daemon or choosing
a cloud service: the initial experiment needs public files and a local command,
not an application backend. Nothing here establishes that MFA will succeed.

The current host is arm64/macOS27.2.1. Captured official release metadata selects
MFA3.4.3 and lists Apple Silicon builds of its Kalpy dependency; these facts are
catalog evidence only. No existing Conda/Mamba executable is installed on PATH.
Use one verified standalone micromamba2.10.0-0 osx-arm64 executable to resolve
MFA3.4.3 with Python3.12 and Kalpy0.10.5. Freeze the actual solved package versions/builds/hashes
and licenses before relying on the environment. Do not silently switch platform,
provider, model, environment version or use a machine-wide install.

Micromamba's retained official release record lists the standalone binary as
15635200 bytes, SHA-256
`c547639f5caf742236641c362746abb4a3505774753ecd08fe341643670c4c01`.
Capture its exact release record and downloaded bytes before execution. Download
only public tooling/models into ignored `LocalReports/T04H-Phonetic/`; never
send books, transcripts, source IDs, labels or listening history to package APIs.

## Runtime stage and constraints

Use absolute repository-owned root/environment/cache/state/temp paths. Do not
change shell startup files, HOME, system Python, Homebrew, developer tools or
user Conda/MFA configuration. Disable external rc loading. Use an OS file-write
policy limiting executable writes to the owned experiment/temp paths; reject
unavoidable outside writes rather than silently allowing them. Retain exact
commands, environment overrides, outputs, failures and resource observations.
Install only from the pinned offline explicit package set, with link scripts and
bytecode compilation disabled and copies instead of cache hardlinks. Precheck
every archive SHA-256/size plus job/profile/tool/explicit/manifest identities.
The first installer attempt exited1 before linking any package: default cache
and environment registration touched user paths, and the OS policy blocked them.
Retain that failure/prefix unchanged. Captured2.10.0 source shows `create`
registers globally, while `install` into an existing environment does not.
A revised, reviewed attempt bootstraps an empty owned `conda-meta/history`, uses
`install` and an explicit owned rc file containing only owned package/environment
directories. Source and an effective-config probe establish that explicit rc
paths replace external rc discovery; environment configuration remains disabled.
The same OS policy still denies user Mamba/Conda cache reads and outside writes.
Do not override HOME, enable global access or overwrite the failed attempt.
No PostgreSQL/background server: MFA must use its supported SQLite mode. Its
package may include PostgreSQL dependency binaries; no database service may be
initialized or started.

The first stage may download verified public tooling/package metadata, solve and
install the isolated environment, inspect version/help/API/license records and
pin one compatible English acoustic model/dictionary. It may test installation
and inspect schemas without processing audio. Successful help/import/catalog
checks do not prove acoustic compatibility, accuracy or iPhone behavior.

Before any H audio processing, complete and independently review a separate
immutable acoustic protocol/config/input closure. That protocol must specify
actual native C-qualified units, recognition text including unmatched context,
original clock/ordinal mapping, connected admissions, pronunciation/OOV handling,
word/phone projection, source/time confidence, unknown/foreign exclusions,
whole-unit/canonical closure, order and durable failure/resume policy. A phonetic
timestamp must never create a missing source word or first-source proof. Do not
run a permissive pilot and select boundaries against the already known labels.

## Evaluation and decision boundary

Retain one frozen provider/configuration and all36 original public outcomes
before unchanged native source-v2 closed intake and E joint scoring at every
supported rate. Keep strict metrics, trusted and expected-seek denominators,
quiet/text-only/gap/unavailable counts and all controls separate. No timestamp
fallback, label edits, favorable crop/path, model sweep or source proof inferred
from forced timing. Public development remains reused data, not a blind result.

A failed or unsupported experiment ends with reproducible evidence and a concrete
next decision. A promising result requires a reviewed full-context policy and
equivalent product/phone/locator/visible-latency gates. The public experiment
selects neither a Mac companion nor a cloud deployment. Any later private data
flow must first make destination, payload, encryption, retention/deletion,
offline/network behavior, storage and costs concrete for the owner. No partial
Mac result unlocks T05.

Sources: official [installation](https://montreal-forced-aligner.readthedocs.io/en/latest/installation.html),
[alignment](https://montreal-forced-aligner.readthedocs.io/en/latest/user_guide/workflows/alignment.html),
[model versions](https://montreal-forced-aligner.readthedocs.io/en/v3.4.3/user_guide/models/model_versions.html),
[MFA releases](https://github.com/MontrealCorpusTools/Montreal-Forced-Aligner/releases),
[Kalpy package](https://anaconda.org/conda-forge/kalpy), and
[micromamba releases](https://github.com/mamba-org/micromamba-releases/releases).

## Acoustic protocol — design reviewed, exact implementation review before audio

This section defines the reviewed fixed experiment, not an accepted processing route.
Runtime intake `6dbe005e…`, the additive raw-symlink manifest `cac43d3f…` and the
formal acoustic design were independently approved. No H acoustic model has
been instantiated or audio run; exact code/config/input review is still required.
The proposal uses the installed Kalpy API that MFA itself calls, with the same
single MFA acoustic model/US dictionary. It avoids the CLI corpus normalizer and
keeps explicit original-unit/word/phone identities. It is not a claim of equivalence
to all MFA corpus/speaker-adaptation workflows.

### Source and case intake

Use the existing native F source-only schema2 export of the frozen C source
qualification, completion
`cdade519df45f3c9441f1cf2ff0645b6c19a3e702cff8f0bdff82af26559cd96`.
It preserves all205 original ASR observations, raw units/native matching words,
literal/canonical mappings, native sentence bounds, admission intervals and
untimed/raw-uncertain exclusions. It is independent of F's failed acoustic
posterior policy. Pin source/index/C/D/witness provenance and verify the existing
native export/normalizer invariants; do not parse old timing scores or migrate
ownership from G recognition by equal strings.

Use all36 original public120s CAF cases in the original order, same fingerprints,
origins and pre-existing target times,1920000 frames at16kHz. Select observation
`floor(sampleTime/300)` exactly as F did; no expected sentence/text/onset enters
input planning. Preserve source confidence from the full original observation;
this reused, target-centered development is not a blind/full-context evaluation.

For each case, intersect its original clip with that observation's input interval
and actual book duration. Round inward to original16kHz samples, then trim only
the terminal residual to a multiple of160 samples (the fixed10ms feature step).
Record the resulting exact origin/frame count. Produce one PCM16 mono WAV with
the pinned FFmpeg; verify rate/channels/frame count and retain conversion/version/
input/output hashes. No resampling shift, dynamic/VAD crop, padded tail or crop
chosen from expected book text. At most120s of audio is decoded in a job.

The transcript consists of every complete original lexical unit wholly contained
in that input, in its original ordinal order, including source-unqualified words.
Retain an explicit map from each input word ordinal to original observation/unit/
native lexical offset. Never compact a missing/partial/nonlexical original unit
into a new source or canonical adjacency. Unrepresented edge/untimed material
remains an opaque barrier; no transcript word is invented from the EPUB.

Positive timing has a narrower admission than acoustic context: require the
whole original unit's new first-to-last support hull and every word/phone to lie
inside ONE actual native source-owned admission intersected with the input.
Subtract fixed untimed/uncertain, opaque and unknown/foreign veto components;
do not use a broad observation-input hull to join disconnected admissions.
Canonical members and joint old-geometry exemptions must share that same
connected admission. Recompute components as removal adds vetoes; never readmit.

### One dictionary and deterministic acoustic path

Use the14-file bundle already pinned in `model-assets-complete.json` at
`1009e3c6…`; no G2P or alternative dialect/model. A design-only dictionary audit
of actual native ASR words finds qualified OOV counts257/26204 Alice,
159/38336 Oz and732/114517 Pride. These counts use no listening labels/audio.
They do not justify replacing an OOV word with an expected book word.

Build the lexicon from the installed MFA parser's exact pronunciations, including
optional probability columns, and model phone table/dictionary/silence metadata.
Preserve dictionary word IDs and input word ordinals. Map an actual OOV input
word only to the model's explicit `<unk>`/`spn` path as acoustic context, never to
source support. Withhold its whole original unit and canonical group. No spelling
substitution, numeric expansion, semantic repair or new book-derived lexicon.

Feed the declared MFA pronunciation records explicitly to Kalpy construction;
do not silently substitute its separate parser/default case/special-word policy.
Assert compiled phone symbol IDs/labels equal the pinned acoustic table and the
selected transition-model phone inventory. Snapshot the deterministic compiled
word table and exact input word IDs, with every OOV position declared before
decoding. No implicit `to_int` fallback is permitted at an unmarked position.
Pin effective special words/silence/OOV phones, case behavior and all asset
silence probabilities/corrections; test their exact construction without audio.

Use pinned `kalpy.aligner.KalpyAligner`, beam10/retry40, transition scale1,
acoustic scale0.1, self-loop scale0.1, silence boost1, carefulFalse, one CPU job/
BLAS thread. Use the asset's MFCC settings and installed feature path, including
per-utterance CMVN and its supplied LDA transform; no external speaker adaptation,
fine-tuning, VAD boundary replacement or confidence-threshold search. Preserve
all effective settings and the exact chosen model/feature/lexicon identities.

Pin the actual installed branch, not just metadata flags: no fMLLR transform
means `_align_utterance` selects `final.alimdl` when present; use that selected
aligner's transition model for the raw path. Both final model files are retained
at their exact, different digests. The supplied `lda.mat` has a40×91 binary
matrix header and forces the
installed `Utterance.generate_features` path to3/3 splices plus LDA and disables
deltas, regardless of the metadata's `uses_splices`/`uses_deltas` values. Verify
the actual produced feature dimension against the selected GMM and exact feature
frame count against the cropped input; fail on any discrepancy. Do not silently
switch model file, use a metadata-only feature interpretation, or apply adaptation.
The graph compiler reads `final.mdl`, so independently require its complete
transition-state/ID/phone/pdf mapping and serialized HMM topology to match the
selected decoder's `final.alimdl`. Retain both full transition-model hashes and
the compatibility proof. Graph transition/self-loop scales remain zero; selected
decoder scales are the fixed values above. A compatibility failure is unavailable.

Call the pinned low-level `_align_utterance` path to obtain raw transition/word
paths. This private API is deliberately version-bound: fail on incompatibility.
Do not call the high-level `align_utterance`/TextGrid export path: installed
`HierarchicalCtm.update_utterance_boundaries` overwrites the terminal phone end
with the segment end. No successful returned interval may be padded or clamped.
Use raw phone transition counts and the native pronunciation grouping before
that update. Retain finite raw likelihoods as diagnostics, not calibrated source
probabilities or evidence of physical boundary precision.

### Word/phone projection

Retain complete native transition/frame path, phone IDs/symbols/frame spans,
word IDs/labels/phone membership and acoustic likelihood. The complete frame path
must cover exactly the expected input feature frames. Each positive phone has a
valid acoustic symbol and strictly positive duration; every raw phone occurrence
is consumed exactly once by a native lexical or explicit silence/unknown word.
No omissions, duplicated frames, reordering, unknown symbols or unconsumed tail
may become an apparently valid empty result.

For the fixed16kHz input and `snip_edges=False`, assert actual feature rows equal
`inputSamples/160` and actual feature columns equal40 and the selected GMM's
dimension. The engine's declared feature-edge reflection is distinct from PCM
padding or rewriting any returned timestamp; preserve that effective setting.

The non-silence output word sequence must correspond one-for-one to the recorded
input word ordinals/IDs, with `<unk>` permitted only at predeclared OOV positions.
Raw word/phone membership and native frame-grid conversion must agree. Convert
with `exactJobOrigin + frameIndex ×0.010`; do not infer starts from rendered text,
duration ratios, old timestamps, confidence quantiles or manual labels. Missing/
zero/out-of-range/nonfinite/time-order failures are explicit and never repaired.
An original unit needs all its words in order, no unknown/silence-only word and
complete phonetic frame ownership. Withhold boundary-touch lexical units as
cropped rather than trusting a forced edge. Do not split a partially valid unit.

For a cropped/OOV/unrepresented original unit, retain an opaque exclusion hull
of its original coarse interval, any valid returned word/phone endpoints and
the nearest retained preceding word end/following word start in original order,
intersected with the actual input. This expands exclusions only; it never creates
timing support. Propagate strict overlap through whole units/canonical groups,
without crossing merely touching endpoints. Unlocalizable or globally malformed
phone/word geometry makes the complete job unavailable. Valid timed context
whose source is unqualified remains an unknown/foreign veto, using both original
and new geometry; it is not a positive source claim or an acoustic process failure.
Source-gate misses alone stay distinct from opaque acoustic unavailability.

The raw phone path localizes an acoustic estimate, not independent transcription
or correspondence. Only the fixed native source-qualified unit can contribute
source evidence. Keep the original first-source proof and literal positions;
canonical groups require every original member/word in the same admitted input.

### Removal-only admission and map assembly

Use F's source/unknown/foreign exclusion semantics as the conservative baseline:
raw untimed/uncertain intervals remain fixed vetoes; unqualified/unknown material
is never exempted because the forced aligner produced a finite time. Qualified
same-owner old geometry may only be a source-proven non-conflict, never timing
support. Different-owner old geometry may be superseded only by one joint,
contiguous surviving original-unit component from this same acoustic job.
Unattempted/rejected selected-observation units remain vetoes. No old timestamp
or C/D/F map/seek is a fallback.

Generalize the pure removal-only closure to actual phonetic word/frame keys,
without fake CTC greedy witnesses or character/frame thresholds. Reject all new
time/source/frame conflicts symmetrically; preserve original ordinals and full
canonical closure; iterate to a fixed point with bounded work/cancellation.
Recheck first-source and at least80% native literal positions using surviving
complete units after exclusions; canonical mappings do not add literal credit.
A sentence losing either condition loses all proposed timing support, with
removal propagated through components/vetoes until stable. This is an additive
conservative source gate, not a relaxation of native C confidence.

Seek start is the first new supported word carrying the actual first-source
proof; it must equal that sentence's new global first support. No favorable future
lookup search. Keep physical word intervals as estimates and infer only typed
within-unit/same-sentence continuity up to3s, with source/lexical adjacency and
all unknown/foreign/new-word vetoes checked. Never infer across another owner,
source omission, removed unit/group or disconnected admission. Preserve backward
navigation/replay in the eventual app; this single-clip map remains ordered.

### Failure, freeze and acceptance

Use fresh serial processes/jobs with bounded≤6000 lexical words/10000 original
units/12000 feature frames per job, original source limits and a50million-step
closure budget. Preserve raw inputs/results and explicit resource/decode/path/
schema/OOV/crop/group/source reasons. No automatic retry of a completed failure;
interrupted owned attempts may be archived and resumed only with exact bindings.
All publication is create-only atomic. A model failure cannot be a successful
quiet lookup. If an opaque exclusion covers the fixed target, publish an empty
unavailable scoring snapshot and retain the diagnostic map. Prospectively treat
all fixed native untimed/raw-uncertain exclusions as opaque for target availability,
in both lexical and empty-input paths; valid timed source-unqualified context
remains a source veto. Legitimate empty recognition stays distinct from missing/
failed observations.

Supervise native work in separate process groups:300s hard wall limit and2GiB
sampled aggregate process-group RSS cap for each acoustic job,120s/512MiB for
each WAV conversion. Poll resource/time/cancellation at≤250ms. Send SIGTERM to
the group on timeout/resource/cancellation, wait at most5s, then SIGKILL and reap
it; never publish partial success. Sampling is a limit mechanism, not a claim
to measure every transient/system allocation. Record both sampled group peak
and measured child RSS scopes. If supervision cannot observe the group, fail
explicitly rather than silently running uncapped. These limits are fixed before
the first run; a completed limit failure is not automatically retried.
Use installed-SDK `libproc` process-group enumeration/task RSS directly. macOS
refused execution of `ps` under the existing sandbox during generated tests;
retain that failed probe and preserve the sandbox. Treat coordinator SIGTERM as
cancellation so its child group is terminated/reaped before exit. Stop the whole
preparation if cleanup cannot be verified, instead of starting another job.

Use an immutable outer sandbox/environment launcher, with actual runtime network
and prefix-write denial probes before any job. Capture each decoded JSON's exact
bytes/digest, recheck consumed artifacts before case publication, and revalidate
every earlier completed receipt/output before run completion. Preserve interrupted
empty/staging-only bootstrap attempts in owned quarantine directories before a
fresh attempt; reject unidentified residue. No completed failure is retried.

Before the first model/fixture audio run, independently review generated adapter/
closure/failure tests, this protocol, actual code, prefix/raw-link/model/lexicon/
config/clip/source/conversion input closure and exact executing commands. Keep
the installed prefix read-only, own all per-job state, deny runtime network and
external writes, disable user-site imports and external configuration. Do not
mutate the approved base runtime/asset/intake evidence.

Prepare every original prediction/failure before opening annotation values.
Freeze/review all36 outputs and the exact executing evaluator; restore every map,
identity, source gate and interval geometry before the unchanged native source-v2
eligible/split/history intake and E event. Report strict source/timing, all five
joint/expected-seek denominators, early/late/pending/wrong/miss and all negative/
unavailable counts. Reproduce unchanged results and obtain independent numerical
recomputation. Full-context/held/product/phone work remains conditional on this
gate and a separately reviewed policy; no Mac result accepts a deployment.
