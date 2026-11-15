# T04M bounded G2P execution contract

Status: reviewed experimental worker contract. ModelFreeze2 loaded the model but
remained unaccepted under its empty-stderr rule. ModelFreeze3 has independent
approval for two fresh pronunciation jobs and two exact cached replays; complete
result/reproduction review passes. No audio/acoustic or product route approval.

Use the unchanged sorted238 alphabetic ASR vocabulary items from the complete
6303-word/97347-incidence plan. Numeric alternatives come from the original
dictionary and fixed grammar. No EPUB text, listening values, prior acoustic times
or pronunciation selected by listening enters this worker.

## API and model compatibility gate

Pinned MFA3.4.3 source selects `graphemes.txt`/`phones.txt` when present. The bundled
legacy `.sym` IDs differ and are not substitutes. Validate every unchanged word
character against metadata and the selected text table before importing/loading
the model. Native lexical membership alone does not prove graph/table compatibility.

Construct `PhonetisaurusRewriter` explicitly with3 pronunciations, strict input,
decomposition disabled, grapheme order2 and separator`|`. Do not use the convenience
model rewriter that requests1 pronunciation. Check pinned package/API versions,
metadata, selected table fingerprints and acoustic phone compatibility. Bind the
actual imported Pynini/OpenFST extensions, public wrappers, rewrite module and
MFA/config/generator/data modules to canonical paths and hashes in the verified
runtime inventory before parsing the FST. Distribution metadata alone is not proof
that those modules supplied the actual classes. Recheck exported class identities. Compare
any embedded FST tables **before** attaching selected tables; reject mismatches
or unknown arc labels. Do not try another table after predictions fail.

Bound model verification to4000000 states/8000000 arcs and the fixed38942770-byte
model. Check all arc labels against actual selected tables. Model incompatibility
is a shared prerequisite stop before pronunciation inference, not acoustic failure.
Installed Pynini2.1.7/OpenFST stubs and pinned MFA source define the exact API;
all model loads still require the separate reviewed producer/freeze below.

## Owned import state and limits

MFA package import loads broad modules and creates a joblib cache. Before any MFA
import, set `MFA_ROOT_DIR` to fresh canonical task-owned scratch, set
`MFA_PROFILE=global`, and precreate hash-bound `global_config.yaml` containing
`{}\n`. Check the effective global-config, temporary-directory and joblib locations
and unchanged config bytes afterward. Do not read/change user-wide configuration,
start a database, invoke CLI workflows, or instantiate high-level generator workers.
Own every cache/temp root; validate all canonical bootstrap/cache destinations
before creating any directory or entering the sandbox. Reject symlinks before
writes, including cached/recovery invocation. Use no bytecode/user-site and a clean
environment.

Use the unchanged membership-aware bounded process-group supervisor. One worker
at a time,300s wall/2GiB sampled aggregate RSS, offline and writes restricted to
owned scratch/results. Verify OS denials and complete prefix/raw-link/input closure
before launch and after completion. Capture deterministic model results separately
from timing/RSS/PID metrics; no transcript words in console/log metadata.

## Durable outcomes and reproduction

The worker loads one model and writes one immutable, input-bound outcome per word.
Checkpoint identities bind source plan/vocabulary, word ordinal/value, producer,
model/tables/runtime and fixed policy. Valid completed outcomes survive cancellation;
partial staging files never count as complete. Corrupt/stale checkpoints fail
closed, never overwrite or silently regenerate accepted data. Resumption and exact
cached verification have explicit reviewed modes and guards before model loading.

Keep at most3 returned hypotheses. Validate finite costs, nonempty phones, maximum
64 phones, exact acoustic inventory and unchanged conditioning word. Deduplicate
identical phone sequences by minimum cost and sort cost/phones deterministically.
Failed acceptance/empty output stays explicit; no character removal or unknown-word
substitution. Every vocabulary item receives an outcome or the shared compatibility
gate reports a precise stop. Never hide a failed word in a prepared lexicon.

New numeric/G2P entries use equal`1/N` priors and default silence/correction fields;
keep every original record/value exact. Enforce the forecast and actual100000-record
limit before full publication. Parent restoration reconstructs the entire expected
lexicon from frozen source/old records and validated word outcomes, then compares
all payload bytes, variants, priors and raw/backend-planned counts. A matching worker
hash or unchanged old prefix alone is insufficient. Reproduce complete word/lexicon
bytes in two fresh
namespaces, verify cache/resume/failure behavior, and independently recompute all
provenance/phone/old-entry/resource claims. No acoustic model/audio processing or
operational source qualification is part of this task.

Primary source consulted:
[MFA3.4.3 model source](https://github.com/MontrealCorpusTools/Montreal-Forced-Aligner/blob/v3.4.3/montreal_forced_aligner/models/classes.py).
Installed pinned source remains authoritative for exact call signatures. Context7
had no matching Pynini entry; the OpenFST documentation endpoint was unavailable.


## Versioned OpenMP diagnostic classification

A first worker completed all238 outcomes and the82016-record lexicon, but the
empty-stderr acceptance rule rejected one observed startup warning. Preserve that
unaccepted trial. The next frozen policy accepts only empty stderr or the exact
single64-byte warning with SHA256
`cac246557f41f69633f58d838e666821f128a69865a37bdf25e835258563db64`.
Retain raw bytes/hash and a versioned typed diagnostic in accepted/replay receipts.
Repeated/mixed/altered warnings, whitespace/newline changes and extra bytes fail.
This does not override any process, prefix, input, module, word or lexicon check.
Do not disable warnings/duplicate-runtime detection or relax OS write restrictions.

[LLVM's current upstream registration source](https://openmp.llvm.org/doxygen/kmp__runtime_8cpp_source.html#l06775)
uses a fixed`/tmp` registration path without TMPDIR and falls back to process-local
environment registration when shared/tmp storage is unavailable. This is consistent
with the observed diagnostic; it does not establish the actual failed syscall/
errno or exact executing binary source. In particular, a denied open can leave
an invalid descriptor and produce the later size warning. Retain/hash the consulted
upstream source as reference, separately from the pinned conda23.1.5 package and
libomp file identity. No claim of binary/source equivalence is made.
