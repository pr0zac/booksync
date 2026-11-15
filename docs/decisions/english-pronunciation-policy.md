# Proposed complete-ASR pronunciation policy

Status: prospective T04L design, not an approved model run or product route.
Inputs are the complete, revalidated ASR projections in the fixed observation
scope, including opaque lexical context. EPUB words, listening labels and old
alignment times are never vocabulary inputs. Pronunciation availability does not
qualify source identity, fix an ASR error or retire an exclusion.

## Fixed vocabulary and existing entries

Sort the exact union of native-normalized complete ASR words by UTF-8 bytes.
Preserve each observation/decoder/native-or-opaque identity in a separate incidence
ledger. Never concatenate only timed runs. Freeze all105 projections and their
checkpoint/producer closure before constructing this vocabulary.

Use the same pinned US MFA dictionary and acoustic phone inventory as T04I.
Retain every existing pronunciation for known words, with original probabilities
and phone sequences; do not add generated variants to those entries. Validate the
entire dictionary representation and phone mapping before using any new entry.

## Previously unknown words

Alphabetic words must match `[a-z]+(?:'[a-z]+)*`. Use the pinned US G2P bundle at
the same upstream revision as the acoustic model. Pass the original normalized
word unchanged: strict grapheme preservation, no silent character filtering,
unicode decomposition, apostrophe removal, respelling or expected-word insertion.
Verify all characters against both the metadata grapheme set and input symbols
before inference. Unsupported words remain explicit failures.

Prospective G2P limits: three best pronunciations per word, deterministic score/
phone ordering, finite scores, nonempty output, at most64 phones per alternative,
and exact acoustic-inventory mapping. Deduplicate identical phone sequences.
These are pronunciation hypotheses, not three independently verified readings.
No audio or sample accuracy selects the list. API compatibility and the exact
bounded producer/runtime still require review after asset metadata inspection.

Use the installed pinned API's `num_pronunciations=3` path, which requests at
most3 unique output strings through `shortestpath(unique=True)`. Keep that exact
bounded model-selected list; do not claim it exhausts alternatives or resolves
ties outside the returned list. After separator expansion, deduplicate identical
phone sequences retaining their minimum finite cost, then order by cost and phone
sequence. Within-list ties use phone-sequence order only. Two fresh runs must
reproduce the complete list/cost bytes; instability stops the experiment.

For every newly added word, give its final deduplicated phone alternatives equal
prior probability `1/N`; G2P path costs remain diagnostic metadata and do not become
calibrated acoustic priors. Use `None` for per-entry silence/correction fields so
the same fixed lexicon compiler defaults apply. Number alternatives use this same
rule. Existing dictionary probabilities and silence/correction fields stay exact.

## Numbers as one unchanged ASR unit

Numbers require a general spoken-number lexicon rule because the letter G2P
model cannot safely delete their digits. The ASR word and decoder ordinal remain
unchanged; a phrase below supplies a candidate phone sequence for that one word.
It does not insert words into the transcript or grant literal book coverage.

Accept ASCII integers of1–6 digits. Leading zeros permit digit-by-digit readings
only. For other integers, enumerate the following fixed alternatives, deduplicate
identical phrases, and keep all successful alternatives before hearing audio:

- US cardinal reading, with an optional British `and` after hundreds when a
  nonzero remainder follows, and before a final subhundred remainder after
  thousands, applied consistently throughout the phrase.
- Digit-by-digit reading, using `zero`, and a second reading consistently using
  `oh` for zeros. No independent per-zero combinatorial choices.
- For four-digit integers1000–9999, a year reading: cardinal first two digits,
  then `hundred` for a zero final pair, `oh` plus the final digit for01–09,
  otherwise cardinal final pair. This adds a hypothesis, not a chosen meaning.

Also accept an integer without leading zeros followed by its grammatically correct
`st`, `nd`, `rd` or `th` suffix (11–13 always `th`). Use the US and British cardinal
phrases with their last number word converted to its English ordinal; include
irregular forms and `hundredth`/`thousandth`. No digit or year reading for ordinals.

Every phrase component must already exist in the pinned dictionary. Enumerate its
existing phone-sequence products in deterministic order, deduplicate, and fail
explicitly if the complete result exceeds256 alternatives or128 phones per
alternative. Do not truncate a favorable subset. Invalid suffixes, unsupported
alphanumeric shapes, oversized integers or missing components stay unresolved.
No book-specific numeric substitutions or human-selected readings are allowed.

## Execution and stop conditions

Before a G2P model runs, review generated guards for all spelling/number branches,
opaque incidence, strict unsupported-character handling, existing-entry identity,
phone mismatches, ties, overflow, stale/corrupt caches, cancellation and recovery.
Freeze producer, policy, assets/licenses, complete vocabulary/incidence, runtime,
raw symlinks and all input closures. Use isolated direct library APIs without a
database or global configuration, one bounded process group at a time. Model
loading/inference still needs its own exact pre-run authorization by independent
review; public asset intake alone provides none.

Every vocabulary item needs a completed outcome, including explicit failures.
Reproduce the complete pronunciation bytes and independently check the closure
before any audio conversion/alignment. Known unresolved vocabulary or incompatible
phones stop the planned complete-decoder route rather than silently omitting a
word. Exact operational source/physical replacement remains a separate gate.
