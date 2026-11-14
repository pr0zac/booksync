# T04E implementation plan

Execute inline using the established plan/TDD/review workflow. One detailed task
commit; independent reviewers read/recompute only. Root owns implementation.

**Goal:** honor the owner's 0.5s transition budget without changing trusted maps
or old evidence, then validate a native phone route if the map supports it.
**Architecture:** one frozen D map, independent strict/pending/onset/seek metrics,
separate trusted lookup and display state, then native versioned adapters/probe.
**Spec:** [contract](../decisions/highlight-transition-latency.md), SPEC R05–R07/§7,
TASKS T04E and AGENTS. English/unabridged/local-only scope is unchanged.

- [x] Record owner decision in SPEC/TASKS and independently review the contract.
- [x] Add generated failing pure tests in ignored `LocalReports/T04E-Latency/Prototype/`
  for exact/pending/wrong/onset/rate/negative/unavailable cases. Implement an
  evaluator consuming a prepared frozen map, source order/hrefs and immutable
  labels; never mutate lookup intervals, timings or annotation objects.
- [x] Bind D 22-artifact / 1009-input freeze, all predictions and source/label bytes.
  Validate every book before labels; preserve native eligibility/history splits.
  Run development, review/freeze source/evaluator/input closure, then one reused
  held comparison at the five fixed supported rates. Independently recompute.
- [x] If promising, define native typed map/codec/provenance contracts in
  `BookSync/Alignment/` with focused tests in `BookSyncTests/Alignment/`. Derive
  orthographic hints through validated publication source APIs; preserve original
  audio/units and cap resources. Keep any pinned detector notices with its code.
  Not taken: the frozen map fails the necessary onset budget before UI work.
- [x] If the map supports the budget, add a device probe under `BookSync/Preparation/` and hosted tests, using
  current-source artifacts and retained transcripts. Build/test/review before
  requesting phone connection. Run offline/long/resume/resource/source and
  highlight-latency checks; do not substitute simulator output for phone results.
  Not taken: this conditional phone step requires a promising map; no phone
  processing or UI latency result is claimed.
- [x] Update SPEC/TASKS/report with actual results/limitations, obtain exact
  independent review, and create the single detailed T04E commit. Keep T05
  unchecked without the complete route gate.

Outcome: completed measured no-go. All 28 generated checks pass in normal and
optimized Python. Independent source/development, exact freeze, complete held
result/provenance and exact staged-document reviews pass. Native/device branches
were not taken because the frozen map fails the delay budget. Final completion
wording receives follow-up review before the separate task commit. T04F is the
next unvalidated local proposal; T05 stays blocked.
