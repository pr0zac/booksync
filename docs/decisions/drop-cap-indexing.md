# T02A inline image drop-cap indexing

Status: implemented extraction/versioning and strict fail-closed compatibility; independent review approved. Pride source-lineage migration remains a separate T02B requirement.

Pride's publication has `<span class="letra"><img alt="W" .../></span>HEN`.
The renderer displays WHEN, while the text-node-only index records HEN. This
causes mandatory first-source-word matching to fail despite correct ASR output.
The original EPUB and owner annotations must remain unchanged.

## Source projection

Recognize a statically eligible image's single ASCII-letter alternative only at the first
lexical word of a prose block, immediately followed by a letter through inline
wrappers/comments, with no intervening text whitespace, break, block or image.
Opening punctuation/formatting whitespace before the image is permitted. Ordinary
illustration alternatives, hidden/aria-hidden content, mid-prose images and
ambiguous/separated alternatives do not contribute synthetic letters. This is a
conservative image-letter rule, not OCR or a general illustration-alt reader.
Static parsing respects excluded/hidden/ARIA-hidden nodes; it cannot resolve
general stylesheet visibility. Before resolving a marked contribution, WebKit
must verify its actual img/alternative/marker and before/after-node boundaries,
loaded image dimensions, nonzero geometry and computed visibility/opacity through
ancestors. A hidden/unavailable image fails resolution with a structured code.

Mark qualified images in the sanitized resource with an app-owned attribute;
clear untrusted preexisting markers first. The indexer applies the same policy
to its parsed DOM. Marking changes attributes only: retain the original image,
asset, style and all Text nodes/child ordering. Bound traversal by the existing
4MiB/128-depth/100000-node limits. Source extraction and WebKit's semantic range
verifier both project the qualified image's letter.

Extend source points with explicit `text`, `beforeNode` and `afterNode` kinds.
Text offsets remain actual UTF-16 positions. An element boundary identifies the
real parent/child node and has offset0; it is never a fabricated Text-node
character. Existing text-point JSON remains byte-compatible when encoded and
decodes with default kind `text`. The exact navigation script constructs DOM
ranges from those actual boundaries, includes the marked image alternative in
semantic verification, and keeps Readium trace logging disabled.

## Stable identity and versioning

Keep a parallel original text-node projection while collecting semantic text.
Each sentence retains an identity anchor containing its original text-node span
and SHA-256 of that projection's trimmed text. Record inserted image letters with
their semantic UTF-16 positions and actual element ranges. Deleting exactly those
letters from semantic text must recover the identity projection.

Index schema2 describes the new semantic/source representation. Sentence identity
version1 deliberately remains based on the original text-node anchor, original
EPUB fingerprint and href. This keeps the same sentence's ID stable while its
actual navigation range can now include the image. Explicitly validate unique
IDs; do not force a match if segmentation or source anchoring differs.
Preserve the complete v1 byte recipe: sorted source JSON encoded as a string
inside the encoded identity array, including Swift's escaping behavior. Capture
slash-containing hrefs, Unicode and quoting as golden v1 fixtures before edits.

The exported snapshot includes actual source ranges, identity anchors and letter
contributions. Emit a new index artifact/signature and preserve all v1 indexes
and raw audio transcripts. Rebuild alignments under the new source signature;
stable IDs do not authorize reuse of an incompatible map.

## Evaluation compatibility

An isolated tool validates old/new index fingerprints, hrefs, unique IDs and
identity hashes. Recompute the v1 ID from each new text anchor, compare the old
sentence text hash, and verify that the only semantic difference is the recorded
image-letter insertion. Require a bijection over the complete index and every
referenced label/history ID. Fail ambiguity, missing IDs, changed text, count
changes or timing/role changes.
Use the native Swift identity/projection verifier rather than approximating its
JSON byte recipe in Python. Verify contribution origin against the actual EPUB
resource transformed with the same canonical policy: real qualified img node,
decoded one-letter alternative, exact before/after boundaries and semantic UTF-16
position. Reject forged/duplicate contributions. A text deletion alone is not an
origin proof. Verification need not rerun sentence tokenization on another OS.

Create separate evaluation views with the new source-version/signature headers.
Keep original label bytes immutable, bind their SHA-256 and both index hashes in
a manifest, and preserve every time, role, count and historical development
exclusion. No audio/source association is inferred from predictions to migrate
a label. If a bijection cannot be proven, stop that migration explicitly.
The accepted original accuracy inputs remain label schema2/fixed-moment-v2 with
sourceIndexVersion1. Legacy cue-protocol label schema1 stays rejected. Derived
views change only the sourceIndexVersion/signature metadata after proof.

## Verification

Use a generated EPUB with a local original SVG letter image and adjacent prose.
Check WHEN extraction, actual boundary/source provenance, unchanged image/text
DOM, stable v1 identity, round trips and invalid-boundary rejection. Negative
cases cover illustration text, separated/mid-prose/hidden images and spoofed
markers. Test repeated text and Unicode after a drop cap.

Hosted WebKit tests must navigate/highlight the real generated publication,
change size/orientation and reopen it. Inspect the actual highlight range and
image presence, distinguishing simulator from physical results. Rebuild public
indexes into new paths and verify full immutable-label compatibility before the
separate T02A commit. Accuracy targets and T05's feasibility gate stay unchanged.
Compare original/marked image geometry. A DOM range including an image does not
by itself prove that CSS Highlight paints the image bitmap; report that limit.

## T02A implementation and measured evidence

The core extraction, actual node boundaries, semantic WebKit verification,
versioned export and strict migration guard are implemented. The exact source/test/configuration/documentation change passed independent
review after fixes. This source correction does not change the alignment algorithm or
establish an accepted synchronization route.

- Source schema2, identity version1. Text-point JSON remains byte-identical to
  v1; golden IDs include slash/Unicode/quote escaping. Old schema1 source jobs
  are rejected by current Mac/native preparation. Source-v1 label schema2 needs
  an explicit historical decoder context; cue-protocol label schema1 stays
  rejected even there. New exports use `.index-v2.json` filenames.
- Shared qualification marks only the original image attribute. Word/sentence
  ranges include real before/after-image boundaries. WebKit verifies loaded
  image dimensions, visibility/opacity through ancestors, actual marker/alt,
  range containment and semantic offsets. Image assets/styles/Text nodes remain.
- Native source proof reconstructs actual projections without re-segmenting
  claimed sentences. It verifies anchors/IDs/contributions and complete lexical
  coverage, including the first word, plus source order/nonoverlap. The Python
  wrapper reads the bounded original ZIP resources; native proof does not itself
  implement an independent ZIP reader. The combined workflow binds book/job/raw
  resource/canonical resource/index/tool/wrapper hashes.
- Independent interim review caught quadratic scans of all runs per sentence
  and omitted-word proof acceptance. Cached image-only binary searches and a
  single UTF-16 bridge per block replace the scans; lexical-gap/source-order
  guards reject the demonstrated mutations. The full29-file exact review found
  one additional executable-provenance race, fixed with the retained read-only
  copy and before/after hashes above. A deliberate unsafe-helper mutation causes
  both new race/copy regressions to fail; exact restoration yields7 passing tests.
  Exact29-file follow-up patch `53c7cb19dabf490ed14cd1824620a0a686d984e722cf04d72595091812cd7fa4`
  was independently approved with no material findings. The final doc-only
  completion review is recorded in the task commit.

### Verification

Ignored commands/logs/results are under `LocalReports/T02A-DropCaps/`.

- Focused initial HEN→WHEN and source-boundary tests failed as expected, then
  passed. Dropped-first-word, dropped-image-letter and reordered-sentence proof
  mutations failed3 assertions before the guard fix, then passed.
- Full README Mac command:143 Swift Testing tests passed,0 failures across five
  products (`mac-final.log`). This includes14 publication tests with10 parameterized
  qualification cases and both old/new point encodings.
- Python compatibility tests:7 passed (`tool-race-green.log`); Xcode project ownership
  check passed; Swift/Python compile and whitespace checks passed.
- Hosted reader red: actual `.unresolvedSource("node-…")` for both EPUB2/3 image
  cases; existing text reader cases passed. Green:4 passing parameter executions,
  0 failures,1 intentionally disabled public-sample test. Real navigator/WebKit
  verifies image-inclusive range, unchanged marker/no-marker geometry and text,
  hidden/altered-alt rejection, font changes, rotation and reopening.
- The first single-function simulator selection ran0 tests; it is retained as
  `DropCapRed.xcresult` and is not verification evidence. The subsequent full
  reader-class results above are the executed red/green evidence.
- Full hosted simulator target:101 executions passed,57 methods passed,
  0 failures and10 planned skips; iPhone18 Pro simulator/iOS27.2(24B8117).
  Independent verifier compared74 app/test/project/config input hashes before
  and after the run; all were identical. `SimulatorFull.xcresult` has no runtime
  warnings. The initial sandbox-blocked attempt ran no assertions and is kept
  separately; the escalated run supplied this evidence.
- Unsigned generic iPhone Release build passed (exit0). No fresh physical-phone
  execution is claimed. CSS Highlight's bitmap painting is not
  established merely by the verified image-inclusive DOM range.
- A generated30000-sentence paragraph with60000 inline/text runs (within existing
  HTML/node/depth budgets) indexed in6.243s on this Mac, and native verification
  passed in a separate exit0 run. The first `/usr/bin/time -p -l` wrapper recorded
  real13.32s for index plus serialization/proof but exited1 because sandboxed
  `sysctl kern.clockrate` was denied; its program wrote a valid proof. No peak
  memory result is claimed. This stress check is not a phone performance target.

### Strict public-source compatibility result

All three public EPUBs were rebuilt and passed native origin/projection proof in
`LocalReports/T02A-SourceIndexV2-Frozen/`. Original v1 indexes/raw transcripts and
all owner exports remain unchanged. A fresh bounded SHA-256 pass verified226
original public artifacts against historical T04A/T04B input pins, including
media, v1 indexes, all raw windows and canonical label/history inputs
(`originals-unchanged.json`). The new signature is
`html-index-2|Version 27.2.1 (Build 26B131)` on this Mac.

| Pair | v1/v2 sentences | Image-letter sentences | Strict whole-index view |
| --- | --- | --- | --- |
| Alice |1890/1890|0|Passed; development12, held82, history35 anchors retained|
| Oz |2528/2528|0|Passed; development12, held93, history25 anchors retained|
| Pride |6695/6688|56|Rejected:14 old entries merge into7 restored MR. sentences|

Alice/Oz history files are exclusion inputs (zero main anchors), not additional
accuracy ground truth. Their combined main counts remain62 each; development
main counts remain11/6. Every quiet/other sample and exclusion is retained.

Pride's native semantic extraction corrects WHEN and also reconstructs MR.
abbreviations. NLTokenizer then combines old `R.` plus following prose into one
sentence in seven places. This is a genuine non-bijection, not an ID encoding
bug. Its development12, held77 and history23 anchors all reference IDs that still
exist, but that does **not** satisfy the complete-index proof. The wrapper exits1
and writes no Pride label view or success manifest. It retains the index and
native proof for diagnosis; neither is evidence of successful migration.

Final artifact hashes (SHA-256):

| Pair | v2 index | Native proof | Successful view manifest |
| --- | --- | --- | --- |
| Alice |`6dd0feaf9be0bb7682c61cf1793f35436eca4cfcfe5b4594916121027edc62c4`|`225f90826873c45cd56bfd930b4ee7b4f6d907c1f170dfcd14bd158e2c1a5e5d`|`a8ecc5e27d903ed3cbc4761c1484ff6e422145bda596ceca6d31462c110679a6`|
| Oz |`ec43e8b873c627c24c47b90c28d37e5b3811acd641256d8835019e67da388278`|`4a933608516355aabc4e8e4199f5f96766ce292daf409a339caf0df23765cefe`|`06a9842be3044c7ffcc91b4792e7694f23e1d92f39adb1c512a4d032e55d8ceb`|
| Pride |`0da9d133705606735ff96d521c3f8362e1187b11a988ab68b53157bdd7106ad3`|`5c72380aedeb8ef8a05da9a3b7e4d300469564e5dc3fe08dec16fe9fa73b8ec3`|None: rejected|

T02B is a separate proposed source-lineage assessment before T04C. It must first
reproduce the whole original v1 source partition, explicitly account for every
old/new range, and require all annotated/history anchors to remain identical.
It may not force a bijection, edit labels, or substitute an evaluation-only
segmentation for the app's real semantic index. No new listening is requested.

API references checked against pinned SwiftSoup2.14.4 source and the official
[DOM Range standard](https://dom.spec.whatwg.org/#interface-range) and
[HTML image standard](https://html.spec.whatwg.org/multipage/embedded-content.html#the-img-element).
