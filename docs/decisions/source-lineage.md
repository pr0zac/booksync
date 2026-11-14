# T02B source-partition lineage protocol

Status: implemented source-only lineage; independent exact review approved after T02A's preserved strict rejection.
This is source compatibility work; no new alignment result or annotation choice.

## Contract and rationale

Use the actual current semantic sentence index. Reconstruct the complete original
text-node-only partition from the same canonical EPUB resources with the unchanged
v1 ID recipe and English tokenizer. Require every original id/href/text and its order to equal the retained original
index. Sentence segmentation drift, mismatch or missing rows fail the proof.
Verify the complete original word sequence against native source words. Exact
native words are the default; the separately versioned exception below is
required for one measured platform word-granularity difference.

Prove each current semantic sentence equals a fresh app index result, including
actual ranges, words, identity anchor and image contributions. This explicitly
fails source views that use a different evaluation-only segmentation.

Map original/current identity-anchor spans into the same block's original UTF-16
text projection. Each current span must cover either one identical original span
or a contiguous group of complete original spans with only original whitespace
between them. Require exact first/last boundaries, unchanged order and complete
consumption of both indexes. Reject splits, overlapping/cross-block groups,
partial sentences, insertions, deletions, unexplained text or arbitrary joins.
A merged group must have an actual qualified image-letter contribution; fresh
semantic reindexing must independently produce that merged sentence.

Emit an explicit ledger with every old/new sentence id, original source ranges,
block/UTF-16 range and relation kind (`unchangedPartition` or `mergedPartition`).
An unchanged partition retains the exact v1 identity span and id; its actual
semantic navigation span may now include a qualified original image.

Reconstruction/reindexing occurs once per resource; partition consumption is
linear with cancellation checks. Require unique ids and exact single consumption
in global reading order across resources. Bound book rows and ledger relations
at100000 each, original/current word totals at1000000 each, proof JSON at128MiB, resources at10000 and existing ZIP/HTML limits.

## Explicit original-word projection policy

The first strict run reproduced all6695 Pride sentence IDs/texts but failed one
word list: the original iPhone index has `[james,s]` for `James’s?”`, while this
Mac's NLTokenizer has `[james's]`. Preserve that rejected run; do not ignore the
word difference or alter the actual current app index.

Lineage policy2 permits exactly one native word → two declared old words at one
actual internal ASCII/typographic apostrophe. Both raw pieces must be nonempty
and independently match the existing normalization. Derive both piece ranges
and the apostrophe range from original characters/UTF-16 positions through real
DOM nodes, including inline crossings. Consume every native/old word once;
reject ambiguous consumption, arbitrary letter splits, omissions, substitutions,
whitespace/external quotes, multiple apostrophes, other delimiters and joins.
This is a source-character subdivision proof, not an audio/token association.

Record a typed witness with native/old word ordinals, actual native/piece/quote
spans and both complete word lists for each changed sentence. Bind both word
sequence hashes using count and UTF-8 byte lengths as UInt64 big-endian values,
then SHA-256. No Python approximation of Swift JSON hashing is permitted.
Exact sentence text/identity anchors, current semantic segmentation and all
original label bytes remain mandatory. Word changes are reported explicitly.

## Annotation eligibility

Apply this proof to the full index before consuming label selections. Require a
bound input plan declaring exactly three distinct original inputs: current
`development`, combined `heldOut`, and the full `historicalDevelopmentExclusions`
union. Bind their paths/SHA-256 and the prior frozen evaluation manifest/hash;
every input must match that historical manifest's pin. Missing/duplicate roles
or mismatched pins fail. The final independent artifact review verifies this
complete expected set against the prior evaluated corpus, not an arbitrary
selection of files. Any merge
touching a sentence referenced by any supplied development, main, negative or
history/exclusion input fails migration. Every referenced id must exist in an
unchanged relation, retain its original identity span and remain in the current
index. Do not remap or relabel an affected annotation.

Support only the explicit label schema2 fields and `anchors[].sentenceID`
references for all roles, including historical text-only exclusions; reject
unknown reference-bearing/unsupported fields or schemas. Keep every original JSON field unchanged except sourceIndexVersion/signature in
separate schema2/fixed-moment-v2 views. Reject legacy cue schema1. Preserve roles,
times, counts, distinct main-sentence counts and the full development/history
source/time exclusion union; reject any held-out collision. No predictions enter
this source-only proof. Reused listening labels remain diagnostically reused.

## Artifacts and failure behavior

Keep all T02A strict-bijection failures and original media/index/label bytes.
Use a separate explicit lineage wrapper/mode rather than loosening T02A's guard.
The bounded ZIP reader supplies actual original resources; native code performs
the exact identity, projection and partition verification. Retain a hash-checked
read-only native executable copy and bind original/new indexes, raw/canonical
resources, complete lineage ledger, labels/views and tool/wrapper source hashes.
Validate every view before writing any. A failed proof publishes no success
manifest or usable view set. Keep structured failure evidence and never overwrite
an existing run directory.

## Verification and scope

Capture original MR. and unchanged image-letter fixture identities with the actual
v1 source before implementing reconstruction. Test real v1 reconstruction and
semantic merge, text/word/id/order tampering, partial/duplicate/split/cross-block
relations and annotated/history merge rejection. Test unchanged roles/times and
split-exclusion/denominator preservation. Reproduce every old source row on all
three public pairs, then create all eligible separate views and verify original
hashes and unchanged app-v2 index bytes. Source compatibility does not establish
alignment accuracy or physical-phone feasibility; T05 stays blocked.

## Implemented policy2 and verification evidence

Status: implementation and measured source compatibility pass; the exact18-file
change was independently reviewed and approved with no material findings. Base commit is T02A `a4fd580`.

The app's existing extraction/normalization and current index bytes are unchanged.
Shared DOM collection/projection code moved into a small internal file; a common
registry resolves actual source points. Native proof reconstructs each source
resource once for v1/semantic partitions, compares complete IDs/text/order,
checks the complete original word projection and fresh current sentences, and
consumes whole original spans linearly. Word-sequence digests use the documented
binary encoding, with independent James/s golden hashes in Swift/Python tests.

The wrapper binds exactly three distinct expected inputs to the previous frozen
T04B evaluation manifest (`3d79b3ef2a8a2983bff4b2a44d3bf923d88d88e771d66a04606c5cb9f44069cb`).
It accepts only explicit schema2/fixed-moment-v2 fields/references, checks every
role including historical text-only exclusions, preserves all distinct/main/
negative counts, and checks the entire development/history exclusion union.
Views and their complete success manifest publish by one directory rename.

### Retained failures and diagnostic boundary

- T02A's strict Pride bijection rejection remains unchanged and preserved.
- T02B `public-run-1/pride` failed the original-word comparison (structured7101).
  Its diagnostic reconstruction reproduces every6695 original ID/href/text and
  finds exactly one word-sequence difference: `James’s?”` has original phone
  `[james,s]` versus this Mac's `[james's]`. No views were produced.
- The independently reviewed policy2 exception verifies that actual source word,
  both raw pieces and the apostrophe through real UTF-16/DOM spans. It records
  both full word lists/hashes and word ordinals; arbitrary splits, omissions,
  substitutions, whitespace, external quotes, multiple delimiters and joins fail.
  The failed strict run was not overwritten or reported as a pass.

### Final source-only public result

Artifacts are retained in ignored `LocalReports/T02B-Lineage/public-run-final/`.
The earlier complete policy2 run is preserved separately in `public-run-2/`.
Both runs produce byte-identical per-pair native proofs and view manifests.

| Pair | Original/current rows | Unchanged/merged partitions | Word projection changes | Development/held/history anchors | Held main/distinct |
| --- | --- | --- | --- | --- | --- |
| Alice |1890/1890|1890/0|0|12/82/35|62/62|
| Oz |2528/2528|2528/0|0|12/93/25|62/62|
| Pride |6695/6688|6681/7|1|12/77/23|62/61|

All11113 original rows and11106 current rows are accounted for. The seven mergers
consume14 complete unannotated old rows. Every referenced development/main/quiet/
text-only/history sentence remains in an unchanged partition, with the identical
v1 identity anchor and ID. Held quiet counts remain20/31/15. History inputs have
zero main anchors and retain35/25/23 total source/time exclusions; they are not
additional accuracy ground truth. No original label field other than the two
headers changes in a view, and every original label/media/index stays intact.

SHA-256 artifact pins:

| Pair | Native lineage proof | Published `views/manifest.json` | Complete input plan |
| --- | --- | --- | --- |
| Alice |`d145fa1ede4a0ffb7f3b117b8b5f6a502f87560f0a0c8a1161c63306b03718e3`|`57eb74ba3054fe129cb635bc129e17124643b7e746fb4a284920558795f76e0f`|`1897fcf0b091db830a53f3ce5678898cd70eef1f61062059a76f9487980da74b`|
| Oz |`dbd376128aff9dc41ba2d6926482bb0b72a5097ad801b130394b7770e5ab8dca`|`36960b337bbca1065c430f26bae53323292032b89bc6f1e7fecd8a26aa41f7ad`|`64da150f4e173cc72fe0651b85e0bc49443592807f668c7e47927dfcc64527f9`|
| Pride |`263f6b2c73aad94aa2d715a341b351d3aec32f0108e31f98132fb520c8c9c091`|`062bbd23cdaeecc353c3c2222fba52edbdbc4e3e69c7634b3a9fbf87958bc758`|`11c6734f0830bacf97e9ea36d0aa5e6f582a4e29bf3b23c790fdc2cb2b02ffe8`|

All three retained executables have SHA-256
`153e7b5c329e5bd6fddd13f4546e71d2d37aec09ad68b67ea8993e3503cc35e9`.
`final-source-freeze.json` records22 actual source/config/wrapper files and the
executable. Input plans enumerate each role, path, original SHA-256 and expected
anchor/main/distinct-main count. A fresh hash pass confirms all226 historically
pinned original artifacts plus all three current v2 indexes remain unchanged.

### Checks and limitations

- Full README Mac command:155 Swift Testing tests passed,0 failures, six products
  (`mac-final-clean.log`), including23 publication and3 native-command tests.
- Native command tests exercise global old/new resource reordering, duplicate/
  missing rows, exact file hashes, complete output and immutable proof paths.
- Python source-view suites:13 tests passed (`python-final.log`), including input
  plan completeness/pins/counts, all-role merge vetoes, unknown reference/schema
  rejection, split collisions, lineage accounting and word-witness consistency.
- A declared-whitespace token exposed a permissive word-subdivision branch; its
  focused regression failed before an explicit source-piece guard and passed
  afterward. ASCII/curly/inline/Unicode-accent source spans and negative delimiter/
  omission/arbitrary-split cases pass. Missing API red checks and the strict
  failed public run are retained separately from successful verification.
- Full hosted simulator:122 executions passed,66 methods,0 failures,10 planned
  skips; iPhone18 Pro simulator/iOS27.2(24B8117), no runtime warnings. Both new
  suites and EPUB2/3 rendering/reflow/rotation/restoration executed. Independent
  verifier confirmed all79 build/test source hashes unchanged during the run.
  A later blank-line-only EOF cleanup was followed by the full155-test Mac run;
  no behavior changed. Unsigned generic iPhone Release build passed (exit0).
- Project ownership, Python compile and final whitespace checks pass. No new
  physical-phone, transcription, acoustic or alignment-accuracy proof is claimed.
  These processor-signature-specific Mac views must not be mixed with another
  source signature; a future device route still requires its actual source and
  processing evidence. Reused labels remain diagnostically reused, not fresh blind.

T04C may now evaluate the unchanged labels against the actual current Mac source
index. T05 remains blocked until the unchanged full accuracy/adversarial/long/
physical-route gate is met. Independent exact review approved patch
`a758f5acbd664a7a3c4219a3dc54ef59c0ba771dc606c661c319c1fc844db584`,
including all rows, actual apostrophe provenance, nine views, expected historical
inputs, all226 original pins and22 frozen sources. Final completion-document
review is recorded with the separate T02B task commit. This report does not
unlock product sync.
