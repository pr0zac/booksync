# T04F localized source-owned acoustic onsets

Status: measured development no-go, 2026-11-14. Not an accepted route.
Protocol revision3 below was prospectively reviewed for the single-observation
development experiment; prior revisions remain retained. All36 cases completed
before scoring; all three pairs fail the unchanged numerical gate at every
required rate. [Results and next proposal](../reports/t04f-localized-acoustic-onsets.md).
No new full-book, held or phone assessment was run for this failed candidate.
T04E is committed as a no-go; the owner's 0.5 wall-clock second budget and all
labels remain unchanged. Root implements; independent reviewers read/recompute.

## Direction and alternatives

Use the pinned English CTC model as a timing authority for already source-owned
ASR units. T04A's unchanged full-excerpt configuration scored 6/28, including 14
whole-case best-path ties and 11 whole-case unsupported-character failures.
Replace those two global policies with localized islands and posterior boundary
uncertainty. This is a new algorithm/policy, not evidence that the old route passed.

Retaining D timestamps cannot meet the delay budget. Repeating unchanged
`small.en` loses five earlier development successes. A service would require a
separate scoped privacy/retention/cost decision before content upload. This local
experiment reuses existing assets/emissions first; it adds no dependency or model
to the app and makes no phone inference, resource or display claim.

## Pure posterior core, before any new label scoring

Implement a bounded CTC forward/backward calculation in Swift using Double log
probabilities. Expanded states alternate blank and transcript labels. Allowed
transitions are stay, advance one, or advance two into a nonblank label different
from the preceding label. Before frame zero only the initial blank is reachable;
after the final frame only the final label or final blank is terminal. A complete
path must consume every supplied label. Repeated labels require an intervening
blank. There are no wildcard, free-text, guessed-number or garbage states.

Sum all compatible paths with stable log-sum-exp. Return log partition mass,
per-label conditional occupancy-weighted acoustic log probability, and entry and
exclusive-exit distributions for requested labels. Entry excludes the state's
self-loop; exit excludes it too. Each label is entered/exited exactly once per
complete path. Thus each distribution should sum to one within numerical error;
do not normalize away an invalid computation. Exact tied best paths are not by
themselves failure or calibrated confidence. Infeasible inputs remain explicit.

Hard limits: 3000 frames,128 classes,1000 transcript labels,256 queried labels,
3 million forward cells and768000 queried-frame cells per call. Store one forward
table and rolling backward rows, rather than two whole tables. Check cancellation
before work and at least every32 frames. Reject malformed dimensions, duplicate/
invalid queries, invalid label IDs, NaN/+infinity, positive log probability beyond
Float32 tolerance and frame normalization error above0.01 log units. Finite input
values must remain within the Float32 source-emission range; this bounds sums
without accepting Double-scale overflow inputs. Negative
infinity is permitted. Never allocate from unchecked integer products.

Before real data, compare partition/entry/exit/occupancy against a separate tiny
path-enumerating oracle. Cover repeated labels, ties, nonuniform probabilities,
first/final-frame transitions, impossible paths, underflow, malformed inputs,
resource caps and cancellation. Conditional posterior certainty alone cannot
establish that a supplied word was spoken.

## Prospective development islands and acoustic rejection

Use all36 original120-second development excerpts and their retained emissions,
with exact original audio/frame origins. Select the one original observation
whose nominal ownership contains the target, as T04A did. Targets choose these
already retained clips only; manual sentence IDs/starts must never choose text,
islands, context, paths or timestamps. This is reused development evidence.

Verify complete C ownership and source-v2 provenance against the immutable C/D
closures. Read text only from original ASR units, normalized by the frozen native
tokenizer; never prompt alignment with an EPUB sentence or human expected text.
Only complete owned literal/definite-canonical units qualify. Spelling/hyphen-only
relations cannot establish a new timing boundary. Canonical groups require their
entire original unit closure in one observation and its actual admission.
Export sentence bounds from the actual native `AlignmentSentence` index. Verify
their contiguous order/IDs/hrefs against the hash-bound source index; a Python
count of its serialized word strings is not the native tokenizer. Preserve raw
T03 rounded EOF geometry (at most1ms beyond original duration) as raw material
only; admitted, qualified and new timing support must stay within original media.
Bind each fixed clip's original audio hash/duration/origin to the selected source
pair before acoustic work. Bind every resulting proposal/rejection to its exact
planned island, original unit and selected observation, with no missing outcomes.

Pin acoustic dictionary SHA-256
`ef41495ab958d4416ad2f81ea51a77d4a3c79cace96e92e978c443c7bfbdd2e5`:
blank `-` is0, separator `|` is1, and the remaining27 entries are ASCII A–Z and
apostrophe with their original IDs. Use frozen native `MatchingTokens.words`
(`english-matching-v1`, en_US_POSIX case/diacritic/width folding and its exact
curly-apostrophe replacements/word boundaries). The native exporter records this
result; Python must not approximate that tokenizer. Uppercase only surviving
ASCII a–z, preserve internal ASCII apostrophes, and reject the whole original
unit if any resulting character lacks an acoustic ID. Digits and remaining
Unicode letters fail rather than being expanded/deleted. Native punctuation/
whitespace delimiters retain their existing tokenizer behavior. Insert one `|`
between successive ASR words, including across unit boundaries, with no leading/
trailing separator. Separators supply no source-word or acoustic word credit.

Build maximal runs of consecutive original lexical tokens satisfying those
conditions. An unowned, foreign, unsupported-symbol, untimed or unresolved unit
cuts the run and retains an explicit exclusion. Reject a whole unsupported unit;
do not guess digits or silently delete characters. Partition runs greedily in
original unit order, at whole canonical-group boundaries, with at most26 seconds
between first unit start and last unit end,1000 labels and128 words. An indivisible
oversized unit/group fails explicitly. There is no label-based window selection.
The end of a run/block is the maximum of all its unit ends, including nested or
nonmonotonic ends; context must contain every complete unit. This is not a hull
across disconnected admissions. Enforce at most6000 total original lexical tokens
and exact per-unit token-span lengths before character work. Using string lengths
only, reject a whole unit exceeding128 words or1000 labels before scanning or
uppercasing its characters. The remaining working character count is bounded by
6000×1000 (6 million). Check group membership in both directions before closure.

Add two original-media seconds of input context on each side, bounded only by
the actual retained clip and observation/admission extent. These are inference
input bounds, not output padding. Record truncated context; withhold a boundary
whose uncertainty interval reaches an input endpoint. Require the resulting
grid extent to fit the30-second/1500-frame development-island cap. Preserve the
existing nominal20ms frame-start clock; no duration-ratio scaling. The old model
emissions are stitched from0/30/60-second windows exactly as their manifest
records; this limitation and their119.98-second nominal extent remain disclosed.

Admission is the actual intersection of one connected native C admission
component, original observation input extent and measured emission-cell extent.
All island units and canonical members must lie inside that same component;
disconnected admissions cannot be replaced with a min/max hull. For origin O and
20ms step d, crop indices are
`lo=ceil((max(admission.start,firstUnit.start-2)-O)/d)` and
`hi=floor((min(admission.end,runEnd+2)-O)/d)`, where runEnd is the maximum of all
unit ends; retain `[lo,hi)`, using ordinary
Double ceil/floor without epsilon or duration scaling. Only complete grid cells
inside actual input/admission are retained. Invalid/nonpositive/oversized crops
fail. This rounds inference input conservatively, never output timestamps.

For each distribution, quantile q(p) is the smallest index whose cumulative
unrenormalized mass is>=p. Entry cells use source time `O+(lo+q)*d`; exclusive
exit cells use `O+(lo+q+1)*d`. Medians use p=0.5;95% limits use0.025/0.975. Width
is `(q(.975)-q(.025)+1)*d`, including one full cell. Withhold a boundary if either
limit touches the first/last retained cell, or its complete uncertainty cells
leave the actual connected admission/input. Require original-media containment
for both uncertainty ranges and the final word/unit estimate, not just a rounded
point or hull. Invalid sums/quantiles fail without redistribution or clamping.

For each word, request first-character entry and final-character exclusive-exit
distributions. Freeze equal-tailed95% intervals and median cell boundaries;
require each interval's original-media width<=0.10s. Each complete word's geometric
mean acoustic probability must be>=0.5 (experimental, not calibrated voice
confidence). Independently greedy-collapse the same emissions without supplied
text; require the complete ASR word sequence of each admitted original unit to
match a contiguous greedy-word sequence at the corresponding posterior bounds.
Multiple compatible occurrences remain ambiguous; no favorable occurrence search.
Full canonical groups must survive this acoustic check before first/final proof.

The greedy path chooses the largest emission log probability per frame. Exact
ties choose the lowest ID deterministically but mark that frame ambiguous.
Collapse consecutive identical IDs before deleting blanks; `|` divides words,
and retain the original frame support of every surviving character. A complete
greedy word needs unambiguous separator support on both sides, and no ambiguous
frame from its first through final character. Edge-clipped/partial words fail.
Compare the complete unchanged uppercase ASR word sequence of one original unit
to contiguous complete greedy words; never skip a word or strip an apostrophe.
For each corresponding word, greedy first-character start cell must lie within
that character's inclusive entry quantile indices; final-character exclusive end
must lie within the inclusive exit indices after adding1. Exactly one sequence
may satisfy all words/bounds for the unit. Zero or multiple sequences reject it.
Build all proposals before assigning occurrences. If distinct original units
claim any same greedy word or overlapping greedy character support, reject every
claiming unit, then reapply canonical closure. A duplicate identical original
unit key is not a new claim. This rule also applies across partition contexts in
the same clip/grid; no earlier island wins. Separate target-centered excerpts
remain separate experiments, not a stitched full-book map.

The acoustic word score is the mean across its character labels of their
occupancy-weighted mean emission log probabilities, exponentiated. Its threshold
is the fixed experimental0.5 above; separator/blank probabilities are excluded
and reported separately. The two-second audio context includes speech absent
from the supplied island transcript. The strict lattice forces that context
into blanks/labels and can bias estimates. Narrow conditional posteriors or
greedy agreement do not remove that limitation or certify acoustic correctness;
the unchanged development/negative evaluation must test it.

Withhold a whole unit if any word fails. Reapply canonical closure after all
vetoes. Reject reversed/nonpositive/overlapping temporal outputs and all members
of competing cross-island/observation overlap clusters. Source/time order and all
observations' original unknown/foreign/untimed exclusions remain vetoes. An island
failure never removes its sample or negative denominator.

## Revision3 joint retiming and veto closure

Qualified units in one joint posterior island can replace their old timing
geometry together. This exemption concerns timing authority only: every source
assignment, complete-unit/canonical proof and independent greedy/acoustic check
must already pass. It cannot create source correspondence or source-word credit.
An exemption run is a contiguous survivor component inside **one** posterior
island/lattice, original observation and actual connected admission. Merely being
adjacent in the longer source run, or in independently partitioned islands, is
insufficient. Verify the complete new word/source order and nonoverlap.

Start from every acoustically qualified unit. Exempt only other complete
surviving units in the same component from old **different-owner** lexical geometry
when checking their jointly replaced timing. Never exempt old unknown, untimed,
raw-uncertain, unowned or rejected material. Different-owner geometry outside the
joint island/component or from another observation always remains a veto.
All new competing outputs remain vetoes. This permits a verified boundary between
jointly realigned neighbors to move; the old estimates cannot veto that correction
while also claiming to have been replaced. It does not authorize padding or a
winner chosen by a manual target, source occurrence or favorable timestamp.

Remove every failed/conflicting unit simultaneously, reapply canonical closure,
split components, revoke the removed/split exemptions and restore their old
vetoes. Repeat removals only; never readmit a unit or select a winning subset.
Require the same fixed point independent of processing order. Bound iterations
by original unit count plus one final audit, at most10000, and50 million interval
predicate checks per development case. Check cancellation at least every128
proposals and every removal round. A cap/cancellation fails explicitly; partial
survivors must not masquerade as a completed run. Audit every final veto again.
Persist original keys, island/component IDs, new ranges, removed-unit reasons and
exact exemption witnesses, so independent review can reproduce the decision.

Before use, author late-rejection cascade, rejected canonical group, partition-
island/other-observation, no-unknown exemption and iteration-order tests. This
revision is prospective; no F book score selected it. Revision1's original raw
veto wording is superseded only for this explicitly jointly replaced geometry.

Revision3 additionally distinguishes proven **same-owner** material from a
contradiction. A raw unit with native full literal/canonical qualification and
C-trusted ownership of the exact same source-bound sentence E supplies no foreign
source evidence. Its old word geometry is a `sameOwnerNonConflict`, even outside
the joint island or from another observation. This does not supply new timing,
support, seek, word coverage or first-source proof. Rejected, unattempted or
unqualified units of the selected observation remain vetoes even for E; so do all
unknown/untimed/raw-uncertain ranges. Different-owner exemptions remain as narrow
as above, and every new greedy/source/time conflict remains enforced.

Record each non-conflict's full `(observation,unit)` key, old range, native proof
reference and overlapping candidate word-estimate/uncertainty range. Preserve
same-owner outside-island/component/observation regression cases. This rule is
specific to the one-selected-observation development policy. A future full-book
policy must preserve failures from every attempted observation globally and be
reviewed separately. The clarification was reviewed before any F acoustic data
run; no score chooses it and all quiet/adversarial measurements remain unchanged.

## Timing map and evaluation boundaries

This candidate deliberately replaces qualified unit times with new acoustic
estimates; it is not D's extension-only policy. Keep all old maps/seeks/reports
immutable and compare them separately. No best-of old/new timestamp selection.
Only units passing the prospective acoustic checks contribute F timing support;
failed units remain gaps. The original C source association/first-word/literal
coverage gate is unchanged and reported separately from acoustic timed coverage.
A new sentence seek requires a surviving complete actual first-word/group unit.

Retain character support and blank occupancy separately. A median first-to-last
character envelope is an estimated word interval, not continuously verified
speech. Keep typed internal continuity under the frozen source-adjacency/3-second
policy only after its original vetoes; never bridge sentences or add word credit.
No D acoustic layer or unsupported old timing silently fills an F gap.
Rebuild continuity solely between surviving complete F-timed units after all
acoustic/canonical/global vetoes. Both neighbors must still satisfy the frozen
same-observation source/audio adjacency rules. Never copy old C continuity, skip
a rejected original unit, or bridge over its retained explicit exclusion.
For a surviving multiword original unit, emit its separately estimated word spans.
Its interior gaps may receive separately typed within-unit continuity only for
consecutive original audio words whose complete ordered literal/canonical source
projection is contiguous (including one complete canonical group's internal
members), within the same sentence and at most3 original-media seconds. Apply
the same final unknown/untimed/foreign/competition veto audit. This makes explicit
the continuity previously implicit inside a complete original-unit envelope;
word envelopes still retain their internal blank/support diagnostics and do not
certify continuous voice. Interior gaps beyond the cap remain unsupported.
As in frozen C, adjacent original units belonging to one complete canonical group
may share the same source span; this closed group permits between-unit continuity
under the same temporal/unknown/foreign vetoes, without duplicate source credit.

Intentional unsupported/unqualified source exclusions remain known gaps in an
otherwise completed case. A native posterior computation that returns unavailable
or exhausts the closure work cap makes the complete original case unavailable:
retain all island outcomes, use an empty unavailable map and retain every positive
and negative denominator. It cannot count as a successful quiet result. Identity
or malformed-input failures abort preparation for investigation/review/refreeze;
they are not silently converted into a completed empty result. These policies
were defined before any F book acoustic adaptation or label score.

After source/implementation review, freeze one development executable/config/input
closure and score every original case, including failed/quiet cases, with unchanged
native source/label validation. Report strict source/seek/negative metrics and
T04E's joint event at0.75/1/1.25/1.5/2×. No threshold sweep on these reused labels.
If development fails, stop and record no-go. If promising, prospectively define
and review a complete full-book emission/admission/overlap policy before held
comparison. Target-centered excerpts do not establish that policy.

An accepted route still requires separately versioned native maps/codecs and
physical phone source/offline/long/resume/resource/locator/visible-latency evidence.
No partial prototype, conditional posterior or Mac score unlocks T05.

## Implementation evidence

Independent phased review approved the pure core, then the complete prospective
adapter rules after clarifying greedy occurrence ownership, actual connected
admission/frame quantiles, native alphabet mapping and rebuilt F-only continuity.
The retained protocol/source freeze SHA-256 is
`a54e3230c9f5e61675811c7cce5b0213adc360959b076ef7a3051260cb4f9943`.

The stub compiles and fails its first positive oracle check. The implemented
core passes 200 exhaustive raw-symbol-path comparisons plus 12 focused groups,
including underflow, terminal transitions, repeated labels, zero-probability
symbols, malformed inputs, resource caps and cancellation. Both optimized and
unoptimized Swift 6.4.2 builds pass on this Mac. Independent review identified an
initial scalar scan without periodic cancellation; a late-NaN/early-cancellation
regression fails before the fix and passes afterward. Follow-up approves exact
core `490881ec4502b1eca9d3f7c78f3c1f19704a393d79c57e0ad2546bdcf57ee9dd`
and checks `537c5a7d19eae4250baffdc6239a981e55d750031ad72f4a6a2610060ed40db4`.
No adapter or new acoustic-accuracy result follows from this mathematical check.
The later native adapter, exact preparation and separate scorer freezes received
independent review before their respective use. Their all-case measurements,
reproduction commands and limitations are recorded in the linked report.
