# T04M general pronunciation capacity revision

Status: reviewed source-only policy; complete lexical preflight reproduced.
ModelFreeze3 pronunciation execution and complete results pass separate independent
review. This policy grants no acoustic/audio or product-route approval.
Dependency: T04L commit `a502cb9`. Its frozen256-alternative result stays unchanged.

T04L shows that the original per-number cap rejects four complete sets despite a
much smaller aggregate than the existing global lexicon limit. Revise the general
resource policy before another complete plan; do not select subsets or change
word identity. This is a capacity change, with no acoustic/annotation input.

- Maximum4096 distinct complete phone alternatives per numeric word.
- Maximum128 phones per numeric alternative; maximum3 validated G2P alternatives
  per alphabetic word and64 phones per G2P alternative, unchanged.
- Maximum100000 total lexicon records, including **all** original records, complete
  deduplicated numeric alternatives, the worst-case3 records per pending G2P word,
  and one implicit unknown record if the original dictionary lacks it.
- Any per-word or aggregate overflow remains an explicit preparation failure.
  Never truncate or raise a limit during execution. Bound the incremental phone
  product before materializing a larger set. Keep all original entry values exact.

The inherited44-number count audit totals5880 alternatives. Together with75422
original records and at most714 G2P records, that forecasts82016 records. This
motivates the proposal but establishes neither runtime cost nor prepared G2P
compatibility. Generated guards and a new reviewed complete source-only freeze
must validate the actual vocabulary and every opaque incidence first.

Keep the prior English spelling/number grammar, native normalization, strict
unchanged G2P input, same pinned assets, three-best model request, deterministic
deduplication/order and equal`1/N` priors for new entries. Existing probabilities
and correction/silence fields remain exact. The original
[policy](english-pronunciation-policy.md) remains the historical T04L version.

Before G2P model loading, separately freeze/review the actual bounded producer,
all input closures, assets/licenses, runtime/raw links, per-word/chunk checkpoints,
fresh/cache/cancel/failure handling and process-group wall/RSS supervision. Use
isolated direct APIs, no database, user-wide configuration or network. The execution contract permits
only precreated, byte-checked configuration under owned scratch. Reproduce the entire
pronunciation closure before audio. T04N owns operational source/physical proof
constructors and acoustic trials; neither is accepted by this policy revision.
