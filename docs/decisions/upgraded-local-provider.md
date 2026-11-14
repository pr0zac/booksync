# T04G upgraded independent local provider

Status: completed development experiment, 2026-11-14. **Measured no-go.**
The prospective rules below were fixed before the final run. See the
[result and next decision](../reports/t04g-upgraded-local-provider.md).
T04F's no-go is committed as `2eb164c`. The owner's0.5 wall-clock second budget,
source-first/literal coverage, original labels and phone gate remain unchanged.
This task evaluated one fixed compressed large-v3 Turbo provider. No model sweep,
service, private upload, new app dependency or machine-wide tool change is selected.

## Pinned direction and scope

Use the existing isolated Argmax SDK checkout at
`9f99b5cb6a907730543823ad271b82532782a899` and existing CLI, whose hash is
`4706771f068030bccd9ed49441a4691e4c524cfbc68f815e0127480d529d97d6`.
The installed source lists `openai_whisper-large-v3-v20240930_626MB`, exposes
native `DecodingOptions.wordTimestamps`, and selects `openai/whisper-large-v3`
for that variant's tokenizer. This is source compatibility evidence, not successful
model loading, inference, accuracy or phone-resource proof.

Candidate model repository: `argmaxinc/whisperkit-coreml` at the already retained
revision `0f63a7800b00dd0226abd051b906c246e1907482`. The exact compressed Turbo
folder lists17 files totaling626718238 bytes, including the mel, encoder and
text-decoder compiled models. Tree metadata SHA-256 is
`8d2e86b30f966a6f2a92e64dd3ce7ba56144a3daf81ee31457acddf0866dc9a1`.
Pin file sizes and LFS SHA-256/non-LFS Git object hashes, then capture final
SHA-256 of every downloaded file. Verify alignment-head output, model shapes,
complete offline tokenizer assets and exact license records before use.
No fuzzy model search or fallback is allowed.

Use all36 retained120-second public development CAFs and exact source origins.
Retain the original case IDs/order/target times and pair audio hashes/durations.
Targets choose these pre-existing clips only; expected sentence IDs/text/starts
must never select input text, decoder paths or times. This is reused development,
not a fresh blind experiment. Old C/D/E/F and small.en reports remain immutable.
The fresh source pipeline/context differs from the old small.en comparison, so
old metrics alone cannot establish a causal model-only improvement.

## Deterministic decoding and file bounds

Keep the prior isolated CLI's options: English/transcribe, temperature0,
temperature increment0.2 with fallback count0, best-of5, word timestamps, `--skip-special-tokens`,
concurrency1, no VAD chunking, encoder/decoder `cpuAndNeuralEngine`, compression
ratio2.4, log-probability threshold-1 and no-speech threshold0.6. Retain explicit
CLI/default effective options, including mel compute, token sample cap, English/
task prefill and absent text prompt/prefix. No EPUB or manual transcript is a
recognition/timing prompt. One bounded CAF per serial process; do not load a
complete audiobook. Runtime network access is denied at OS level, as before.
Downloads contain public model/tokenizer files only and finish before inference.

Fresh immutable run directories and completion records bind source/config, CLI,
SDK/dependencies, model/tokenizer, clip/origin and raw recognition report bytes.
A rerun may reuse a completed case only with exact equality of all bindings.
Never overwrite prior files. Interrupted downloads use owned temporary files;
verify exact size/digest before exclusive publication, with bounded buffers and
safe paths. Cancellation/failure cannot publish a successful completion stamp.

The initial reviewed freeze (`395ed24b…`) omitted that output-format flag. Six
completed public recognitions exposed literal model control tokens in segment
text while word/top-level text was clean; all six were explicitly unavailable.
The run was stopped before annotations/scoring. Retain its exact files unchanged.
The installed SDK `SegmentSeeker.swift` removes token IDs at/above its native
special-token boundary when this flag is set; this is report serialization,
not an EPUB-derived filter. Freeze/review a fresh run with this single flag
change before rerunning all36 clips. No native projection/source threshold,
label, timestamp or model changes; no mixing or selecting prior outcomes.

## Native report projection and fresh source association

Consume raw SDK segment/word reports in their original order. Normalize words
only with the frozen native `MatchingTokens`; retain each complete original
word-timing unit. Clock conversion is `originalClipOrigin + reportedSeconds`.
There is no duration ratio, inferred first-word timestamp, output padding or
sorting/relabeling of source words. Record model word intervals as estimates,
not proof of continuous voice or calibrated source confidence.

Lexical word times must be finite with `0 <= start < end <= clipDuration`, and
nondecreasing by original word start. Genuine time-zero starts are valid.
Punctuation-only units are nonlexical.
Require each segment's native normalized lexical sequence to equal the flattened
native lexical sequence of its word-report units. A partial word array cannot
silently omit recognized text. Require supplied top-level text to equal the
concatenated segment lexical sequences; an unlocalizable discrepancy makes the
whole case unavailable. These are exact native normalization checks, not semantic
or fuzzy equivalence chosen from expected book text. The pinned report requires
top-level text and language; language must be English.
A segment with missing/invalid lexical word times is withheld as a whole:
retain a conservative untimed exclusion covering its finite coarse segment
range and all its finite word endpoints, intersected with actual clip bounds.
Include the nearest preceding retained word's end and following retained word's
start in original report order when available. These expand an exclusion only;
they never infer a missing word's timing. This makes an opaque lexical barrier
remain a temporal barrier even if its coarse segment time is displaced.
This hull is exclusion only, never timing support. If no valid positive in-clip
exclusion can be established, or global source/word order is malformed, the
complete case is unavailable. Resource/decode/identity failures remain explicit.
Never silently drop unsupported lexical material and reconnect its neighbors.

Preserve all untimed exclusions in matching/assembly. At the fixed target, a
case whose target intersects one is explicitly unavailable for scoring and cannot
count as a successful quiet lookup. Retain its full diagnostic map/evidence, but
publish an empty unavailable evaluation snapshot. Elsewhere, excluded material
remains unmatched; a missing expected first-source proof still produces a miss.
This availability rule uses the pre-existing target time alone, never its label
role or expected answer. A legitimate empty recognition with no malformed/untimed
segment is a completed empty map, with its narration misses retained.
Preserve original segment/word/lexical ordinals. Split matching into contiguous
valid original lexical runs inside connected components of clip-minus-untimed
exclusions; each run is a separate native observation. Withhold a whole unit
intersecting unknown material and keep that ordinal barrier. Compaction may not
form a new canonical group, source correspondence or continuity across removed
speech. No min/max admission hull may join disconnected valid components.
Unknown overlaps with a complete otherwise-valid original word withhold that
whole word and expand the unknown region to its complete interval. Apply this
removal-only overlap closure before splitting runs and assessing target availability;
strictly touching endpoints do not overlap. Sorted interval components bound the
work without rescanning all words against all exclusions.

Build a fresh `BookAnchorIndex` from the hash-bound current source-v2 snapshot.
Use the frozen native C `ContextRelations`/hyphen hints, original matcher and
`SentenceEvidenceAccumulator`, then `ContextAssembly`, all at their exact
existing versions. Rebuild the baseline from this provider's new original units;
no Apple/F unit ownership migrates by string equality. Recompute first-source
and80% literal coverage after exclusions; preserve canonical whole-group rules,
unknown/foreign vetoes, ambiguity, backward/repeated source order and typed3s
same-sentence continuity. No new semantic matching heuristic or threshold.

Record source/word/canonical evidence and native normalized sentence bounds;
Python must not approximate source token counts. Preserve layer priority, split
at every actual boundary and resolve a sorted nonoverlapping evaluation snapshot.
Keep native source-only/seek claims distinct from physical word/sound boundaries.
Use unchanged native C seek metadata and actual global first support from the
resolved map as separate quantities; do not retime either just to force equality.

## Review, scoring and conditional branches

Before the first audio inference, freeze and independently review executable,
source adapter, exact model/tokenizer/config and complete input closure. Use
meaningful generated tests for projection/origin/untimed rejection, native source
identity/first word/literal coverage, canonical closure, competing/repeated source,
model/clip/result binding, atomic publication and failure recovery.

Prepare every original prediction/failure before opening annotation values for
scoring. Freeze/review all36 outputs and the evaluator; restore all maps before
native closed source-v2/eligible/split/history intake. Reuse the unchanged E joint
source/onset event at0.75/1/1.25/1.5/2× and expected-seek2s criterion, with original
strict lookup/timing and available/unavailable quiet counts separately. No hidden
case, unsupported quiet success, best-of old/new time choice or threshold sweep.

If development fails, record reproducible no-go, preserve all controls/failures,
and scope a genuinely different off-device/phonetic or boundary-trained option
before private transfer. If promising, define/review a complete full-context,
window/admission/overlap/checkpoint policy before full-book maps and reused held
scoring. Then integrate versioned native artifacts and pass the actual phone
source/offline/long/resume/resources/locator/visible-latency gate before T05.
No Mac score, model recommendation or partial prototype accepts a route.

Sources consulted: [installed SDK's upstream](https://github.com/argmaxinc/argmax-oss-swift),
[official model repository](https://huggingface.co/argmaxinc/whisperkit-coreml),
[official tokenizer repository](https://huggingface.co/openai/whisper-large-v3).
