# T04L joint source/physical recipe

Status: proposed experiment, 2026-11-14. Dependency T04K commit `1d049c1`.
No operational replacement rule, pronunciation generation or new audio/model
execution is approved by this draft. No route/private transfer is selected.

## Question and evidence

Can a complete, general source/physical provenance relation replace duplicate
observation material and validate boundaries without changing source truth,
adding book words or padding time? K finds4476 source-corroborated literal pairs;
Pride003's20 pairs still fail when its first fixed physical unit begins before
the native source cut. The derived recipe must prove more than the K predicate.

Keep separate immutable references for:

- **Source origin:** existing qualified whole native unit/proof, original book/
  index/observation fingerprints, source mappings, source-first and canonical
  provenance. Never overwrite eligibility or qualify a raw owner by assertion.
- **Physical origin:** whole original ASR unit, complete decoder-word/phone/frame
  path on the original audio timeline, original media/crop identity and unique
  physical occurrence. A valid forced path is not independent word identity.
- **Replacement relation:** all old original units claimed as duplicate material,
  complete lexical/source/context correspondence, overlap and boundary evidence,
  every residual and the physical units needed to discharge that material.

Source-only correspondence, timing agreement or a source-aligned seam cannot
alone authorize retirement. This bounded recipe keeps each source root's own
physical carrier and uses an adjacent observation only as occurrence/retirement
corroboration. Raw/native classes remain unchanged; canonical/unmapped regrouping
lacking complete proof stays explicit. Existing qualified canonical groups still
need complete closure.

## Prospective context and physical-origin choices

Start from the unchanged36 development case identities and their original selected
native observations. Use each selected observation's **complete original input
window**, plus adjacent observations needed by the source-only overlap relation.
Fix the required observation set and whole-unit decoder sequences before model
execution, without manual start/sentence/outcome values. Do not use target-centered
crops or choose successful observation/crop variants after seeing predictions.
All actual jobs stay bounded to one observation, one process group at a time.

A timed-unit export is not the complete transcript. Read hash-closed original
checkpoint segment text, timed runs and untimed-character metadata. Use the native
matching tokenizer to bind complete ordered run sequences into complete segment
text; preserve full original ASR lexical order and all untimed/unmapped context.
Native run/audio offsets and new decoder ordinals are separate identities. Unknown
insertions break adjacency. Ambiguous placement stays opaque; a nonrepresentable
whole-run sequence withholds the job rather than dropping or inserting words.
Retain immutable opaque-context identities and all original hard untimed exclusions.
Resolve this source-only planning precondition before G2P or audio.

Enumerate physical alternatives for a qualified source unit only through complete
literal/canonical source/whole-unit relations. Retain all alternatives before
physical comparison. Source-only correspondence cannot choose a physical winner.
A candidate selection protocol needs a fixed, bounded, deterministic source-order
objective independent of listening values; ambiguous equal support stays unknown.
No frame/word occurrence reuse, backward source order or timeline overlap is legal.

Before implementation, specify the exact selection and boundary protocol with
adversarial generated cases. Two-sided neighboring qualified source/physical
witnesses must own every handoff. Keep the fixed own carrier, whole units and
actual times; do not clip, snap, interpolate or add a tolerance interval.
Cross-observation phonetic agreement is corroboration, not identity by itself.
The source coordinate of a handoff and its physical witnesses must remain distinct
from the old coarse source-admission time gap.

Evidence-only boundary anchors are permitted only as independently source/physical
qualified whole-unit witnesses. They receive no highlight, lookup, seek, literal
coverage or onset credit. An anchor alone cannot retire material: a complete
occurrence/retirement relation must account for every claimed old unit/residual.
Failure of either boundary witness revokes dependent retirements during closure.
Never make surviving units newly adjacent after a failed/OOV/unknown middle unit;
all adjacency derives from the original complete lexical sequence.

## Retirement and closure obligations

Account for every retired original unit through a complete replacement relation.
Unknown, untimed, unqualified-without-relation and uncovered material stays an
exclusion. A positive sentence still needs its unchanged source-first AND80%
literal coverage, full canonical support and all onset/seek/negative checks.

Retirement may depend only on independently established source/occurrence/boundary
facts and whole physical support that survives the candidate's actual exclusions.
It must not assume the absence of the same old veto as its proof. Define a bounded
terminating closure: a failed/removed replacement restores or retains its old
exclusion, which can remove dependent support; no resurrection cycle is allowed.
Prove behavior on generated dependency cycles, partial coverage, late removals,
foreign/unknown material, repeated phrases and boundary-carrier conflicts before
using real audio. If these obligations cannot be justified, stop with a precise
missing-evidence/no-go result before inference.

### Prospective finite protocol for review

The following is a proposed confidence policy, not an identity theorem or approval
to implement operational retirement. All lists and adjacency below come from the
original complete observations and are immutable through closure.

1. A source root is an original qualified whole native unit with its complete
   existing literal or canonical proof. Neither raw owner, a proposed alias nor
   an admitted candidate map creates a root. A physical root requires a complete
   whole-unit phone/frame path on that observation's original input window, with
   every decoder word represented in original order and every phone accounted for.
   Model success alone does not identify an occurrence.
2. Enumerate adjacent-observation literal correspondences by the exact native
   owner/book-token positions/word sequence. Retain every alternative. Initially
   restrict replacement claims to K's source-corroborated whole-literal candidates;
   canonical, partly mapped and unknown old units remain exclusions. Existing
   qualified canonical support still requires its complete original group.
3. A proposed physical occurrence relation needs the complete original contiguous
   correspondence run, at least15 tokens and6 whole units, with no missing/OOV/
   opaque/intervening decoder word in either sequence. Every paired whole unit
   must have complete physical paths and overlapping physical intervals; both
   endpoints must agree within the prospective inherited125ms diagnostic bound.
   Repeat/alternative occurrence competition is evaluated before carrier preference.
   More than one physical occurrence consistent with the source/context evidence
   is unresolved; ranking may not turn that into identity.
4. Each claimed block additionally needs a preceding and following original whole
   unit with independently qualified source roots and complete physical paths.
   Their book coordinates bracket the block, their actual physical intervals
   bracket every carrier involved, and they preserve source/time order without
   clipping or overlap. These may be evidence-only anchors. If either is absent,
   failed, competes for an occurrence or depends on the proposed admitted map, the
   block cannot retire material. A truncated observation edge is not a witness.
5. Enumerate every original old unit/residual in a claim explicitly. A claim
   replaces whole old units only, through complete word-by-word occurrence
   correspondence to rooted physical units. It never retires an interval hull,
   a neighboring unmatched unit, untimed context, an unresolved seam or a foreign
   source unit by proximity. Original coarse ranges remain immutable provenance;
   the ledger distinguishes replacement of an entire old observation claim from
   any unsupported assertion that a new interval covers its old coarse time.
6. After unique occurrence assignment, support always uses the qualified source
   root's own complete physical carrier. Both observation paths are required for
   the occurrence relation; an adjacent path corroborates retirement only. There
   is no fallback for a missing/invalid own path and no carrier switch after an
   admission or closure failure. If multiple qualified roots represent competing
   occurrences, remain unresolved; deterministic ranking cannot suppress them.
   Chosen physical units retain their actual times and whole original identities.
7. Establish intrinsic source, path, occurrence and boundary facts without reading
   candidate admission, coverage, continuity results, listening values or cleared
   vetoes. Build a dependency ledger from every retirement to its required whole
   physical units/anchors and from every support unit to its occurrence relation.
   Intrinsic certificates form a typed acyclic proof DAG whose nodes are frozen
   inputs, qualified source facts, complete physical paths, original source
   context, occurrence relations and boundary witnesses only. No certificate may
   transitively depend on candidate admission, retirement-conditioned facts,
   coverage, continuity, candidate maps or output success. Reject those dependencies
   even when the same proof also has independent source/path roots. A continuity
   witness must have an independently established source/path root; it cannot be
   created by a map produced using its own retirement.
8. Start a removal-only closure from these intrinsic facts. Apply all retained
   absolute/unretired material exclusions, whole-unit/canonical checks, source
   order, physical uniqueness, boundaries and unchanged sentence/continuity rules.
   Removing any dependency permanently revokes its retirements and restores their
   original exclusions. Restored exclusions can remove additional support. No new
   carrier, correspondence, adjacency or retirement is introduced during closure.
   Termination is bounded by the finite dependency count. Any cycle or dependency
   through an admitted/retirement-conditioned fact is rejected before closure,
   rather than accepted because removing all its vetoes would make support possible.

Exact generated representation and adversarial review must settle whether these
rules constitute sufficient noncircular occurrence/boundary evidence. In
particular, the old coarse admission gap is not an automatic physical cut, but
neither can a source-only alias erase it. The new derived source/physical admission
must be justified by the fully reviewed relation. Do not infer that this draft
establishes replacement validity or that the inherited numerical diagnostics have
been measured as reliable occurrence discriminators.

### Exact neighbor, admission and anchor proposal

Enumerate one retirement claim per original K-corroborated old whole literal unit,
before physical execution. A context run is evidence for those individual claims;
it does not turn them into a hull claim. For each pair, preselect the immediately
preceding and following whole literal units in **both** original complete lexical
sequences. Their source positions must be immediately adjacent to the claimed
unit's source range. An intervening opaque word, canonical group, unmapped unit,
missing edge or failed path withholds the claim; do not search farther or make
surviving units neighbors. This bounded recipe withholds when an immediate neighbor
is canonical rather than inventing a partial group anchor.

The two neighbor pairs must themselves have the same unique occurrence/context
relation and independent qualified source roots, with all whole physical paths
present. Each pair needs a qualified counterpart root; both observations' neighbor
units need not be qualified. The old neighbor remains unqualified. Its complete
literal/context correspondence and physical path attach to the independently
qualified counterpart's original proof without promoting the old record or making
its timing source truth. Merely labeling a DAG node `qualifiedSource` is not proof:
real constructors must validate captured native facts and mandatory source/path/
context/boundary dependencies. The abstract DAG guard checks allowed types and
acyclicity only. No output sentence success is used.
Both observations' neighbor/claimed paths must lie inside their original shared
input interval, maintain original order and satisfy the fixed pair-agreement rule.

Define the proposed physical admission domain for this one qualified root unit as
`[max(leftOld.end, leftRoot.end), min(rightOld.start, rightRoot.start)]`, using actual
complete neighbor paths on the original audio timeline. Both the old and qualified
root whole-unit physical intervals must fit inside this domain, with positive
duration and no overlapping handoff; otherwise withhold. This function selects
actual boundary endpoints. It does not clip, retime or pad any unit. The domain
applies to this exact source/root unit only and cannot admit arbitrary nearby units.

Qualified support whose new whole-unit path already fits the unchanged native
admission can use that admission. Extending beyond that coarse native admission
requires this unit's complete reviewed relation/domain. Union only independently
established adjacent source-unit domains; retain all absolute/unretired material
exclusions and require a whole unit inside one surviving connected component.
Unknown middle material must not be crossed by a union or by a new domain.

Evidence-only anchors are subject to intrinsic source/path/occurrence validity,
physical exclusion, frame uniqueness and source/time-order checks. Removing an
anchor for one of those reasons permanently revokes dependent retirements and
domains. Failure of the anchor's containing **output sentence** to meet first-word,
literal-coverage or continuity gates does not itself remove its evidence-only
role: the anchor has no lookup/highlight/seek/coverage credit to lose. Its intrinsic
certificate never reads sentence admission. Final required physical support must
still survive actual retained exclusions; those checks may only revoke facts,
restore old exclusions and remove dependent support, never establish a new proof.

Frame uniqueness is enforced between distinct established occurrence classes,
not between corroborating observations of the same class. A paired old/root path
may overlap its counterpart because both observe the same claimed occurrence;
that exemption cannot let another source/decoder occurrence claim the frames.
Frame identities bind the original audio and absolute10ms grid. If observations
cannot establish that common grid, withhold rather than round them onto one.
Generated operational constructors must test both legitimate corroboration overlap
and a competing claimant using the same frames.

## General pronunciation prerequisite

The initial pinned public English bundle contained an acoustic model and US
lexicon. Six US G2P files at the same revision have now been downloaded and
verified through the separately reviewed public-byte intake. Investigate that
exact bundle first; do not
change dictionaries/dialects or insert expected EPUB words to rescue a sample.

Use original normalized ASR words only. Keep the existing dictionary entries;
propose a fixed general policy for previously unknown words, with strict grapheme
preservation, bounded alternatives and phone-inventory validation. Unsupported or
empty output stays explicit. Freeze all vocabulary/model/code/config/inputs and
review generated guards before a G2P model runs. Then freeze/reproduce the complete
pronunciation output before any fixture-audio job; audio is not used to select a
pronunciation list. A known unresolved vocabulary/phone blocker stops preparation.

Use isolated direct library paths with no database service, global configuration
or machine-wide installation. Verify installed pinned APIs, metadata, licensing,
all raw symlinks/dependency/assets and runtime limits. Downloading verified public
asset bytes is not a model job or proof of compatibility. Full decoding still
requires its own exact pre-run/fix review, offline/write-restricted process group,
wall/RSS/cancel/descendant limits and fresh/cached recovery guards.

Primary references, checked2026-11-14:

- [MFA3.4.3 model formats](https://montreal-forced-aligner.readthedocs.io/en/v3.4.3/user_guide/models/model_versions.html)
  describe bundled G2P directories; local pinned tree/provenance remains authoritative.
- [MFA3.4.3 G2P workflow](https://montreal-forced-aligner.readthedocs.io/en/v3.4.3/user_guide/workflows/dictionary_generating.html)
  documents unsupported grapheme handling and limitations of isolated word hypotheses.
- [English model card](https://huggingface.co/MontrealCorpusTools/english_mfa/blob/1009e3c6c689f10875146a5e4e5c2233f8eaf922/README.md)
  states the model is an aligner, not a transcript/pronunciation-quality validator.

## Gates and deliverable

Root executes; independent agents review exact design/code/config/assets/guards,
read-only with no delegation/commits. Keep all media/transcripts/vocabulary and
experimental data under ignored `LocalReports/T04L-JointReplacement/`; tracked
reports use numeric metadata/case IDs. No private data is uploaded.

Preserve old artifacts and all36 original denominators. Prepare complete outcomes
before prediction freeze and unchanged native source-v2/E evaluation at all rates,
then reproduce and independently recompute. Do not score held labels, tune thresholds,
select a favorable path/model/crop, or use previous timestamps as fallback. A
promising result still needs reviewed full-context/held, app/phone/locator/visible
latency, resource and explicit route gates. Any complete prerequisite failure is
a valid stopped no-go for this bounded recipe, not failure of all local engines.
Update SPEC/TASKS/report and make a separate detailed reviewed T04L commit only
after the bounded deliverable is complete. T05 stays blocked until a route passes.
