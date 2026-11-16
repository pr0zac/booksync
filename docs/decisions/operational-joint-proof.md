# T04N operational constructor contract

Status: pure constructors and generated guards implemented and independently
reviewed; source-only and native batch results are recorded in the
[assessment report](../reports/t04n-operational-joint-proof.md). Whole-book proof/
map execution still needs its separate gates; this contract authorizes no job.
Dependency: T04M `5b23f9f` and the retained
[joint source/physical contract](joint-source-physical.md).

The original native qualification is an input fact only after reconstruction from
its captured source-index/unit/projection/admission/group/context provenance.
A raw owner, a matching word sequence, a supplied eligible boolean or a node named
qualifiedSource cannot create that fact. The existing Swift UnitSourceEligibility
predicate (including complete canonical-group membership and first-proof checks)
is the semantic reference. New candidate admission/coverage/retirement/map success
is never an intrinsic dependency.

The proposed module contracts must settle all of the following before code/model
execution: native-source reconstruction and byte capture; full decoder-word/native-
run binding; complete transition/phone/word-frame conservation; original media and
10ms grid; source-context and all-occurrence competition; mandatory independent
boundary witnesses; own-carrier-only unit domains; evidence-only anchor lifecycle;
complete per-old-unit/residual ledger; and terminating removal/restoration rules.

These are constructor obligations, not certificates established by this file.
Exact constructor signatures, generated counterexamples and actual-input custody
remain necessary; an abstract type/acyclicity helper is insufficient.

## Proposed concrete interfaces

All APIs consume immutable captured bytes or frozen value objects, not caller-owned
mutable dictionaries. Each serialized fact/certificate ID hashes its canonical
body and mandatory role-named dependency IDs. Verification recomputes the semantic
predicate from captured inputs; type tags and hashes alone never establish it.
Generic external `makeNode(kind, dependencies)` is not an admission API.

- `capture_source(refs, expected_provenance, limits) -> SourceSnapshot`: read bounded
  bytes once from manifest-bound native/normalized/context/index/seam inputs;
  verify exact hashes, producer provenance, source rows/bounds, all original unit/
  group/window identities and normalized/native equality. Pin I's exact derived
  source version `native-source-resolved-seam-context-phonetic-v1`, its descriptor/
  source-results/code/config/seam-validator identities and complete global seam
  provenance. Reconstruct the absolute union from ALL native untimed intervals
  plus the GLOBAL unresolved-source-seam union, including observations outside
  the105-job scope. Preserve raw/source-refined seam provenance and legacyFixed
  separately; do not revert to F's old blanket raw-gap exclusion or let a refined
  seam clear an overlapping unresolved contribution. Store immutable byte
  snapshots. It has no listening-label, target-time or candidate-map argument.
- `qualify_original(snapshot, unit_key) -> QualifiedSource | Withheld`: reconstruct
  the captured Swift UnitSourceEligibility predicate from original owned/raw/
  projection/admission/group facts; compare its exact key/group proof to the
  original native proof and context's trusted source IDs. A mismatch is an input
  failure, not an opportunity to newly qualify the record. Qualified output binds
  original book/index/transcript/audio/native/context identities and source range,
  first-proof kind and complete canonical closure. An originally unqualified unit
  remains unqualified. The existing native producer/index mapping is a captured
  provenance premise, not a newly inferred semantic identity theorem.
- `bind_full_projection(snapshot, observation, captured_projection) -> LexicalWindow`:
  validate L's exact input identity, complete ordered decoder words and every
  native run/word origin. Require whole-run equality against original native units,
  separate native and decoder ordinals, and retain all opaque tokens/exclusions.
  No hidden/unrepresented word may be removed to create adjacency.
- `validate_physical(lexical_window, frozen_job, captured_raw_path, prepared_lexicon,
  native_evidence) -> ObservationPath | Withheld`: reconstruct complete transition,
  frame, phone and word conservation for the unchanged full decoder sequence;
  verify actual native table/model/config identities, every transition/phone,
  all silence, exact ordered word IDs and each non-silence phone sequence's membership
  in that word's prepared alternatives. Complete paths are physical facts only.
  No OOV substitution or partial successful word subset is permitted.
- `whole_unit_path(snapshot, lexical_window, observation_path, unit_key) -> UnitPath
  | Withheld`: require all original unit words in consecutive decoder ordinals,
  exact native offsets, every phone/frame, positive actual interval and source
  media identity. A word at a forced input edge, opaque/missing word or invalid
  member withholds the whole unit. Keep every original exclusion independently.
  No old coarse unit interval serves as the new physical estimate.
- `source_context(snapshot, frozen_claim, lexical_windows) -> SourceContext | Withheld`:
  use only K's pre-enumerated source-corroborated whole-literal alternatives and
  complete original contiguous context runs. Require >=15 tokens/6 whole units,
  identical literal source coordinates/word sequences, original adjacency in both
  observations, no opaque/intervening word and complete immediate neighbors.
  It creates no new qualification or output support.
- `occurrence(context, all_alternatives_with_outcomes, source_facts) -> Occurrence
  | Withheld`: require exact equality to the complete pre-enumerated alternative
  roster, including every unavailable/Withheld outcome, before carrier preference.
  Missing/opaque/edge/invalid-conservation evidence cannot disappear or count as a
  negative to manufacture uniqueness: it withholds the relation. A complete,
  intrinsically valid measured alternative that fails the fixed occurrence
  agreement can be recorded explicitly as measured incompatibility. Every
  paired whole path must overlap, lie inside shared original input, and agree at
  both endpoints within125ms. Repeated/competing occurrences remain unresolved;
  closeness/ranking cannot select one. A fixed qualified root retains its own path.
  No occurrence re-selection is allowed after a later removal.
  Occurrence-class membership must preserve exact source/lexical identity and
  pairwise endpoint agreement, not merely a transitive timing chain. Distinct
  occurrence classes may not claim overlapping absolute audio frames; corroborating
  observations in the same established class may overlap.
- `boundary(snapshot, context, occurrence_registry, claim) -> Boundary | Withheld`:
  preselected immediate whole literal neighbors in BOTH original lexical sequences
  must have independent qualified counterpart roots and complete paths/occurrence
  facts. Missing/canonical/opaque/failed neighbors withhold; never search farther.
  Verify strict source bracketing, original order/shared input and positive
  nonoverlapping physical handoffs. The exact unit domain is
  `[max(leftOld.end,leftRoot.end), min(rightOld.start,rightRoot.start)]`; both
  old/root whole new paths must fit, without clipping or tolerance padding.
- `establish_replacement(source, own_path, occurrence, boundary, original_old_key)
  -> ReplacementRelation | Withheld`: only a fully established intrinsic relation can identify one old
  whole literal observation claim as the same occurrence. Bind exact unit/source/
  audio identities, whole old claim and both original adjacent witnesses; record
  every dependency. Never retire a hull, residual, opaque word, unknown interval,
  neighbor or canonical group by proximity. The old record/class remains immutable.
  This is a static duplicate-material relation, not an active retirement flag.
  A ledger claim refers to that relation and one old key; only closure applies
  its effect. Intrinsic facts may never depend on a ledger claim/retirement state.
- `close(snapshot, intrinsic_registry, claims, support) -> ClosedLedger`: validate
  all constructors/dependencies before initial claims become active. Start only
  from independently established intrinsic facts, then remove/revoke permanently;
  do not establish source/occurrence validity by clearing the veto to be removed.
  Retained absolute/unretired exclusions, physical uniqueness, order and canonical
  closure may revoke physical support/anchors, which revoke dependent claims/domains
  and restore their old exclusions. No resurrection, new carrier/correspondence/
  adjacency/domain or alternative-selection step occurs during closure. Each
  round evaluates every rule against ONE immutable active-set snapshot, collects
  all failures, then applies their union simultaneously. Conflicting distinct
  occurrence/frame/source-time-order claims lose ALL endpoints and their dependent
  canonical support together; insertion/iteration order cannot choose a survivor.
  Dependency revocation and restored exclusions feed the next snapshot, without
  opportunistic re-selection after either claimant disappears.
- `assemble_map(closed_ledger, source_snapshot) -> Prediction`: only surviving own
  carriers inside unchanged native admission or an independently established exact
  unit domain can contribute. Apply unchanged source-first AND80% literal coverage,
  complete canonical support, order/continuity and uncertainty checks. Output-only
  sentence failure removes map credit, not an otherwise intrinsic evidence-only
  anchor. Anchors have no highlight/lookup/seek/coverage/onset credit. Intrinsic/
  exclusion/uniqueness/order failure still revokes them and their dependencies.

## Mandatory dependency roles and bounded closure

Allowed intrinsic leaves are the specific hash-closed original native source/index/
context/projection facts and separately accepted complete model path facts.
QualifiedSource depends on its original source reconstruction; UnitPath depends on
its complete accepted observation path and native/decoder binding; SourceContext
on original literal/adjacency facts; Occurrence on the complete context and EVERY
paired whole path; Boundary on both independently qualified neighbor roots, both
neighbor occurrence relations and every neighbor/claim whole path. The static ReplacementRelation depends
on its qualified root, own path, unique occurrence and complete boundary; it cannot
depend on another replacement/ledger claim, admission or cleared exclusion. The
allowed intrinsic types are frozenInput, qualifiedSource, wholePhysicalPath,
sourceContext, occurrence, boundary and this independently established
replacementRelation. The latter is distinct from the prohibited retirement state.

Validate every declared node, not only a selected root. Unknown/missing role,
cyclic dependency or any transitive candidate admission, retirement-conditioned
fact, coverage, continuity, map or output-success dependency rejects before
closure, even with other independent roots. Captured *original* qualification
and original admission are immutable input premises; new candidate admission or
map success is prohibited. Never replace the former predicate with the latter.

The ledger includes every old unit/residual, including observations outside the
105-window physical scope. Missing paths leave those records unretired. Absolute
untimed/unknown exclusions are never retired. The closure work bound is50000000
operations, <=250000 old units per pair, <=100000 claims, <=1000000 certificate
nodes/10000000 dependency edges, <=6000 decoder words and10000 native units per
observation; each bound/cancellation check fails explicitly. Removal rounds are
bounded by the total initially active support/anchor/claim facts plus1. Generated
guards reverse input/insertion order and require identical complete rejection/
retirement ledgers for paired conflicts and cascades. Limits
apply before materializing larger products; no truncated ledger is accepted.

## Physical intake still requires its own exact review

The constructor contract does not approve native jobs. The physical producer must
first fix/review exact whole-window audio conversion/sample accounting, effective
MFCC/CMVN/feature-frame rules, transition/phone model compatibility, actual imported
module bindings and native lexicon compilation/intake. Original window starts must
establish the common absolute10ms grid; withhold rather than round onto it. A
fractional final window may retain all its words for decoding while withholding
forced-edge unit support; no word disappears to force frame divisibility. Exact
native edge/frame equations and conversion checks are verified before execution.

Only then freeze/review all105 complete jobs, assets, runtime, configuration,
resource limits, diagnostics, recovery and clean offline/owned execution. A failed
shared preparation prerequisite stops explicitly before scoring; a failed window
keeps an explicit outcome and all dependent native material/exclusions. Predictions
are frozen before expected listening values are loaded, with all36 original controls
and unchanged evaluation retained. No held/reserve or product route acceptance is
part of this draft.

## Complete source-plan and literal occurrence roster

`plan_source(snapshot, captured_K_catalog, expected_catalog_sha256, selected_scope)`
reconstructs K's complete source-only inventory against the captured source facts,
including every original unit/class, exact source mappings, counterpart list,
coarse context/admission/seam obligations and source-corroboration flag. Compare
all rows, including noncandidates, with the exact producer-authorized K JSONL
catalog; a changed, missing, extra or duplicated row fails the input. This is not
new source qualification. The original K diagnostic predicates and limits remain
unchanged. The eventual actual producer must close the catalog's K execution and
source lineage separately; an arbitrary expected hash is not authorization.

The selected observation tuple must equal the caller's frozen complete L scope;
no physical outcome selects or removes an observation. Keep every old-unit key,
class and coarse range in the plan, including units outside that physical scope.
Claims remain restricted to K's source-corroborated, unqualified, whole-literal
old units and their exact originally qualified counterpart. An out-of-scope
counterpart/context produces explicit unavailable evidence later, rather than
changing the claim/alternative roster.

Before physical outcomes, build an immutable alternative roster for every selected
originally qualified whole-literal root. Its own whole native unit is mandatory.
Include every exact owner/global-token-position/whole-word-sequence match in that
observation and both adjacent original observations whose original input overlaps
the root input, regardless of the alternative's qualification, coarse range,
projection availability or eventual physical result. Count unavailable and repeated
matches; do not filter by later context success. No canonical/partial/unknown unit
is promoted into a literal alternative. All such original material, canonical
closure and absolute/residual exclusions remain independently represented and
unretired; this recipe does not regroup or retire them. Existing qualified
canonical support still needs its complete original group and own physical paths.

`resolve_literal_occurrence(snapshot, source_plan, fixed_root, complete_outcomes)`
requires exact equality to that entire pre-enumerated roster and reconstructs the
root/source/lexical/path/context bindings. It retains the fixed root's own path.
Every other member gets an explicit complete-context measurement, measured
incompatibility or unavailable outcome. A missing/invalid/opaque/edge/unsupported
context withholds the relation; it cannot be treated as a negative. Only a complete
valid measured incompatibility may exclude an alternative. Agreement is not a
ranking: all agreeing members must share the literal identity and satisfy the
fixed pairwise endpoint/overlap rule across every member, including a three-member
timing chain. The source planner also freezes canonical connected components of exact literal
signatures: connect same-observation matches and matches in adjacent observations
with overlapping original inputs. Include all component members, including original
qualified roots outside the selected physical scope. For this initial recipe,
EVERY originally qualified member's own/adjacent local roster must equal that
entire component roster. Otherwise mark the whole component source-incoherent
and withhold every root in it before physical outcomes. Do not choose a smaller
component, infer correspondence through a third window, or drop an outer member.
Thus asymmetric outer alternatives cannot produce different accepted classes by
changing the qualified root. Component and local rosters are immutable through
closure, even when an outer member is unavailable or later removed.

For a source-coherent component, every qualified member used in a class must
satisfy these same complete-roster/outcome obligations. The established class ID
binds the sorted entire agreeing membership and actual paths, independently of
which qualified member is used as own carrier. Disagreement between qualified
members' class membership withholds all affected members rather than selecting
one. No later closure/removal chooses a different class or correspondence. Competing
classes retain the simultaneous frame/order-conflict checks from the parent
contract. Immediate neighbor occurrence facts use the same complete-roster rules;
none can depend on replacement, admission, coverage or map success.

Source-plan and occurrence construction share the existing50M work budget and
cancellation checks, with <=250000 old units, <=100000 claims, <=512 alternatives
per literal root, and bounded catalog/row bytes (256MiB/4MiB). Check bounds before
materializing products. Frozen actual jobs still require separate resource,
checkpoint, provenance and execution review; this section authorizes no job.

### Immediate neighbor witnesses without outcome-based selection

Boundary construction retains the two preselected neighbor pairs in the original
claim orientation. For each pair, collect ALL members that were originally
qualified, before reading their physical/occurrence outcomes. Require at least
one, and require every collected member's established occurrence to contain both
members of that exact pair. A neighbor may have its original qualified witness
on either observation; its position in the claim does not create qualification.
When both were originally qualified, neither can be dropped after seeing a failed
path/class. Bind all those original proofs and occurrence certificates as mandatory
boundary dependencies. Their own path identities remain unchanged. The domain
still uses both physical endpoints in the original claim orientation and the
fixed max-left/min-right equation; no neighboring physical carrier is borrowed
for the claim's fixed own root.

## Concrete operational support and removal-only ledger

Prepare operational support from the reconstructed intrinsic artifact and accepted
whole observation paths, never from caller-supplied eligible/active flags. Enumerate
all selected original qualified roots, including existing canonical groups. Literal
roots need their established fixed-own occurrence; canonical roots retain their
original complete transitive group proof and every member's own physical path.
Canonical/unknown material receives no new cross-observation replacement relation.
A missing/failed canonical member withholds the whole canonical support family.
An originally unqualified group member is not promoted: its physical path can
satisfy group completeness only, while its original classification stays unchanged.

Keep immutable raw measurement facts distinct from operational qualified-root
anchors, rooted occurrence classes, ledger effects and output support. A complete
raw context measurement can corroborate a root without granting its context units
source qualification or map/frame credit. There is no new unqualified-context
frame-exemption mechanism. Positive frame claims are the actual centered members
of an established rooted occurrence class (including its exact corroborating
members) or the members of an original complete canonical family; they do not
include unrelated units merely mentioned in a context. Every agreeing class still
requires the ENTIRE constructor-rebuilt ContextMeasurement to agree. No favorable
subset of an incompatible/unavailable context can establish it. Complete negative
measurements remain intrinsic evidence, never selected-away after closure.

Freeze whole rooted class/family membership before closure. Loss of any mandatory
root, raw measurement/path validity or operational class dependency removes the
whole affected class/family and all its dependent effects; never split, relabel,
reselect or keep a smaller favorable component. Accepted raw model/conservation
facts do not become positive source claims because of that distinction. Output
sentence admission/coverage/continuity failure never invalidates an otherwise
valid evidence-only qualified anchor or intrinsic measurement.

The complete ledger retains EVERY original unit/class/coarse interval and every
absolute untimed/global-unresolved interval. Originally qualified foreign material
outside the physical scope, without a valid own witness or with a revoked class/
family remains a coarse veto. Its qualified flag alone never removes geometry.
A qualified unit can replace only its OWN coarse geometry through a pre-established
same-unit exemption binding its original reconstructed qualification, exact own
complete physical path and fixed rooted occurrence/original canonical family.
It requires that operational anchor/class/family to survive, but never output-map
success. Losing a dependency restores the exact old coarse veto on the next
snapshot. These exemptions are distinct from cross-observation K relations, which
can retire only their exact original unqualified whole-unit keys. No exemption
retires a neighbor, hull, unknown word or partial/canonical counterpart.

Retain original model word identities/ranges separately from operational witnesses.
Opaque words are always unknown barriers at their modeled intervals, in addition
to every original absolute exclusion. Rejected/forced-edge whole-unit evidence
cannot disappear: its observed word intervals remain unknown barriers alongside
its old geometry. A modeled native word is accounted for as known physical
material only through the exact member key of a surviving rooted class/original
canonical family; this grants no new native qualification or map credit. Loss of
that class/family restores its modeled intervals as unknown material as well as
restoring any old geometry effect. No other word can be cleared by overlapping a
known path. A missing/rejected raw observation supplies no invented word times;
all its original coarse/absolute material remains effective.

Every round derives coarse vetoes, modeled unknown barriers and absolute intervals
from ONE immutable active-effect snapshot. Whole qualified OWN carriers (all
required canonical member hulls for canonical support) must avoid retained coarse
vetoes. Every centered class/canonical witness must avoid absolute and modeled
unknown barriers. Intrinsic raw corroborating context alone receives no admission
or positive credit; it is not rejected merely for encountering its own old coarse
unqualified observation. No new correspondence is established by clearing a veto.
All source/occurrence/boundary relations were independently constructed beforehand.

Frame conflicts use actual lexical word-support frames, preserving separate
non-supporting silence; exact unit hulls still govern domains and whole-component
containment. Same fixed rooted occurrence class/canonical family may overlap.
Distinct classes/families with overlapping positive frames lose ALL endpoints.
Distinct operational qualified source claims with overlapping source positions
also conflict even at DISJOINT audio times, unless already members of that same
complete occurrence/canonical family. This includes same-signature competing
singleton classes; neither can be selected. Disjoint-source claims must preserve
strict source/time order; violations likewise lose all endpoints. Expand failures
to complete original canonical families in the same round. Efficient sweeps retain
all snapshot claimants for conflict existence, including ones already marked for
removal, so iteration order cannot hide another competitor.

Fixed pairwise conflict results may be reused within one closure invocation once
the COMPLETE initial sweep has evaluated every claimant, including claimants
already marked by dynamic checks, and all conflicting endpoints have been removed
simultaneously. Subsequent active subsets only shrink and cannot acquire those
fixed conflicts. A partial/failed sweep grants no reuse premise. No caller flag,
persisted cache, changed geometry, reactivation or output admission can establish
it. All dynamic coarse/absolute/unknown vetoes, restored geometry and relation
dependencies still follow the complete current state each round. Retain exactly
the original round reasons/removals/final geometry; charge all actual new checks
and record honest work differences. Reference/oracle/deep-cascade equivalence and
independent review precede new actual proof evidence. The same work/resource caps
and original complete input scope remain; generated gains do not establish book fit.

Incremental dynamic state must preserve the exact complete coarse/unknown unions,
membership predicates and serialized starting snapshots. Initialize from every
original old unit and modeled word, including unavailable/out-of-scope/opaque
material. Qualified roots are the active classes' qualified roots, not all support
entries or unqualified canonical peers. Unit-level class membership is distinct
from modeled-word identity; only final support loss restores unknown words.
Relation loss restores the replaced OLD unit's coarse geometry.

First establish exact-state equivalence while retaining complete per-round class
checks. Delta interval queries then require their own complete-reason argument:
survivors passed all prior vetoes and only new coverage can change a fixed
predicate. Preserve canonical whole hulls, literal member/own-path footprints,
half-open comparisons and exact endpoint/union representation. Never omit another
reason after marking a class. Apply removals simultaneously, staging restored
coverage for the next snapshot; keep every round and the terminal stable round.
Final old/model ledgers, domains, subtraction and connected output materialize
completely. Charge actual index/update/query/hash/output work and retain the same
bounds, cancellation and fatal shared-cap behavior. No caller skip flag, output
admission, same-round propagation or uncharged cache may grant a premise.

Collect direct failures and their fixed mandatory dependency consequences, then
apply the complete union simultaneously. Restore old/model unknown geometry on
the next snapshot and repeat. Only removals/restorations are allowed: no new
carrier, correspondence, adjacency, domain, class or effect can appear. Bound
rounds by the initial active-fact count plus1 and retain every round/removal and
every old/model/absolute ledger entry. Domains remain exact-unit-specific. Output
support uses its original qualified root's own surviving whole path inside native
admission or its surviving exact unit domain and one retained connected component.
Failure to gain output support leaves otherwise valid evidence-only anchors intact.
Generated checks include reverse insertion, three-way conflicts, disjoint-audio/
same-source competitors, qualified outside-scope/failed/restored geometry, opaque/
forced-edge modeled material, restored-veto cascades and atomic canonical loss.
Actual producer/source/physical intake, support/closure/map implementation and
all real executions still require their separate gates.

## Sentence map assembly from the closed ledger

Reconstruct/verify the closed ledger before map assembly; do not accept external
active/eligible flags. Read sentence IDs, bounds and hrefs from the immutable
captured index/context bytes and verify their original hashes. Preserve original
source coordinates and per-observation ownership. Use only output-admitted original
qualified roots and their own measured word intervals; no alternate carrier,
proportional timing or inferred page offset is introduced.

Apply the retained I source gate per original observation/sentence: unique original
source-first proof AND at least80% unique literal book-token coverage; canonical
source positions do not count as literal coverage. Canonical map support requires
all original group members to be qualified output units and retain the complete
original group. Physical completeness of an unqualified canonical peer never
promotes it into mapped support. Source-first canonical checks retain the original
group source lower/audio-first identity. The first timing must equal the earliest
surviving own support. A failing sentence receives no positive spans/seek timing;
it does not revoke any evidence-only ledger anchor or effect.

For a successful observation/sentence emit actual own word spans. A continuity
span is permitted only between originally adjacent decoder/native words of that
same sentence and observation, with contiguous source positions (or the same
complete canonical relation), a positive gap <=3 seconds, and a surviving connected
admission/domain component. Adjacent independently established exact-unit domains
may form a connected union for that original adjacent pair only; they cannot admit
another unit. Never bridge new adjacency formed by removing a unit, an opaque
word or a failed output sentence. Within-unit pauses follow the same checks.

Every retained coarse veto, absolute interval or modeled unknown interval vetoes
a continuity gap. Other observed modeled words also veto unless their exact native
member belongs to surviving known physical class(es) of the same source sentence.
Such same-owner observations are recorded as nonconflicts; they contribute no new
word span, coverage, first timing, seek or independent highlight support. The gap
is supported by its two already admitted own words and original adjacency, never
by an evidence-only anchor alone. A known different-owner word remains a conflict
even when its own output sentence fails. This preserves source-first ownership
and avoids turning real speech/unknown material into silence.

Combine successful observation/sentence candidates without favorable ranking or
fallback: duplicate sentence timings or overlapping positive candidates remove
all involved candidates simultaneously. Freeze those choices; do not recompute
coverage, select another root or feed a map failure into the ledger. Return all
withheld reasons and actual word/continuity/first-source evidence separately.
The result uses the retained evaluator schema/timestamps, with no expected-label,
target-time or playback-rate argument. Rate/0.5s allowance stays in the unchanged
later evaluator. No map/reader/device feasibility follows from generated tests.

## Source-only execution intake

The next source job reconstructs authority from the exact previously accepted
K/L/M and I source-result roots and reproduction receipts, not from arbitrary
serialized source/projection inputs. It joins every run completion to the exact
producer manifest/input closure, retains all output bindings, and verifies all
regular files and raw runtime links before and after work. No archived file or
live source bound by those roots may be modified. Only metadata is inspected while
preparing a freeze; the source consumer requires separate exact execution review.

Native source rows remain output of the original native AlignmentSentence/
NativeBookBounds implementation. Both reproduced I native source-exporter runs
must identify the same whole owned-source bytes as F/K, the same original index,
source/witness identities and profile, and successful executed producer/binary/
compiler/link closure. Those authenticated rows supply the source-capture premise;
Python must not infer their extents from publication word-array lengths. Rebuild
original qualification, normalized source, window geometry and uncertainty using
the pure constructors and require exact equality to the authorized provided source.
The I uncertainty constructor consumes raw run1 seam provenance with jobSHA256;
K's canonical sidecars, which omit that field, remain separate catalog evidence.

L authority requires both reproduced complete runs and their fresh/cached process,
stdout, stderr, job, outcome and whole projection bindings for every original job.
Keep the exact105 original observations (33/36/36), all original native runs,
decoder words and opaque identities. Compare each original expected-unit slice
against reconstructed native source and bind checkpoint payload/manifest identities.
Use existing successful native executions as premises; do not execute another
native exporter or retokenize a checkpoint in Python. No manual expected listening
text, timing, outcome or playback-rate value enters source construction.

Reconstruct every K catalog row and every old unit, including noncandidates and
out-of-scope units, before freezing claims and complete alternative rosters. Bind
M's exact reproduced82016-record lexicon separately; this source-only hash custody
does not establish native graph compilation or acoustic compatibility.

Run the reviewed source consumer in the pinned runtime, offline and write-restricted
to newly owned N scratch. Use the unchanged membership-aware300s/2GiB sampled-
aggregate supervisor. Publish durable per-book outcomes atomically and preserve
interrupted work. Recompute cached results from the same complete authority and
require exact semantic bytes; obtain two independent fresh namespaces and replay.
Declare any source/resource/prerequisite failure explicitly without running a
successful subset or changing a bound mid-run. Generated authority, original-scope,
checkpoint, recovery and tamper tests precede an exact freeze/code/runtime/input/
environment/diagnostic/execution review. This section alone authorizes no job.

## Owned source-context indexes

Within one occurrence resolver, an owned lazy index may validate each complete
source window once and retain immutable literal shapes, full uniqueness counters,
original intervals and native-word readiness. Canonical/opaque/intervening units
remain barriers, and duplicates outside shared overlap still affect uniqueness.
Every original alternative remains represented. Index construction must reproduce
the original predicates from genuine captured source and lexical graphs; caller
flags or supplied cached facts cannot establish them.

Bind the exact immutable snapshot/window graphs and minted index identities.
Authenticate supplied cached contexts by object identity, weak issuance receipt
and their recorded actual counter. Reconstruct every witness fact for measurement;
only validated work accounting may differ between a cold and warm construction.
Default callers without the private owner retain full reconstruction/equality.
Do not add hidden state or fields to serialized context dataclasses.

Charge construction and every lookup/query/hash/equality operation to the current
caller's cancellation/budget chain. Preserve shared50M work and other execution
bounds; a shared budget stop is fatal, not an unavailable semantic alternative.
Keep caches independent of admission, retirement, output selection, annotations,
target times and playback rates. No cross-pair or cross-preparation reuse occurs.
Intrinsic identities exclude dataclass accounting; reported map/summary/archive
costs remain truthful and full fresh/replay bytes remain identical within a recipe.


## Constructor-owned source-plan validation reuse

A completed full K/source plan may avoid duplicate reconstruction only through a
constructor-issued receipt over the exact original captured source/plan/catalog.
The full capture and plan validator predicates remain unchanged; source/K/L/native
job/file custody remains independent of in-memory ownership. Public dataclass or
MappingProxy appearance, hashes, caller flags, partial constructors and output
admission cannot issue a receipt.

Use stable private inputs throughout first validation, complete nested public
storage/field/membership bindings, and a final callback-free check after the last
current charge/cancellation callback. Known issued stale inputs fail closed;
unknown copies retain the full ordinary reconstruction/equality path, including
historical counters. Private canonical descriptors must not strongly retain
mutable public containers or records that can acquire a back-reference to a root.
Require exact builtin proxy backing or reject unsupported foreign accessors.

Initial full refs/expected copying enforces the current numeric limit and charges
container allocation before materialization. Cancellation precedes normal
validation after this bounded private freeze; startup latency is explicitly
bounded, not immediate. Issued copies precharge real current check/clone cost,
validate current bindings, and clone private immutable descriptors. Record real
first-stage ownership costs and preserve the unchanged50M/resource limits; never
recharge historical work on a reuse hit as if reconstruction ran.

Generated coherent source/map/ledger/archive equivalence and current-budget,
callback, mutation, weak-lifetime and full-fallback guards precede integration.
New complete-book/reproduction/global/result/accuracy/device gates remain
separate. Current evidence is in the [T04O report](../reports/t04o-pride-preparation-capacity.md).

## Bounded comparison of reproduced source catalogs

Both original bound K catalogs remain required. Their complete immutable content
may be shared after full fingerprint and exact byte-equality verification of both
files. Keep the first verified bytes for the unchanged full source-plan parser;
stream the second in bounded chunks, hashing and comparing every byte with exact
length/EOF and the existing effective size limit. Hash equality alone is
insufficient. Do not replace either original path with another same-hash path.

Freeze both expected bindings and the effective limit before callbacks; validate
them after the final callback. Return two distinct capture records from verified
primitives sharing only immutable bytes. Never refresh authority from mutable
capture fields or add a global book-data cache. Retain the source builder's
binding/equality checks and all other source, plan, lexical and audit predicates.
Record actual IO/memory effects separately from unchanged pure-work counters.
Generated equivalence and later measured capacity remain separate gates.
