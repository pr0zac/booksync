# T04F implementation plan

Execute inline with root owning implementation and independent read-only review
before each completed task commit. Continue without routine approval questions
under the owner's standing authorization. One detailed T04F commit when its
deliverable and selected acceptance branch are complete.

**Goal:** test a genuinely different local timing policy against the unchanged
source, half-second onset and seek/negative gates.
**Architecture:** bounded pure CTC posterior core, deterministic ASR/source-owned
island adapter, immutable data/evaluator closure, then conditional native phone work.
**Spec:** [contract](../decisions/localized-acoustic-onsets.md), SPEC R05/§7,
TASKS T04F. No new dependency, upload or source-label edits.

- [x] Independently review the prospective core/island/text/clock/confidence
  contract before implementation; keep unresolved concerns explicit.
- [x] In ignored `LocalReports/T04F-Localized/Prototype/`, author
  `CTCPosteriorChecks.swift` with a separate exhaustive tiny oracle and cases for
  partition/entry/exit/occupancy, repeated/tied/impossible paths, underflow and
  rejection/cancellation/resource limits. Compile/run against a failing interface
  stub; retain the red log. Implement `CTCPosterior.swift` and repeat until green.
- [x] Review the pure core before building `OwnedIslandExporter.swift`,
  `islands.py` and `timing_evaluation.py`. Verify the actual native tokenizer and
  full original-unit/canonical closure. Add generated island cuts, unsupported
  symbols, deterministic partition/context, raw-veto, greedy ambiguity and
  source/timing-order checks before each behavior's implementation.
  Native schema2 source export and full exact preparation freeze passed independent
  review; all36 predictions/218 posterior islands are prepared and hash-bound.
  Separate scorer preflight fixes received exact follow-up approval before scoring;
  all36 cases and both identical comparison runs are independently reproduced.
- [x] Verify original model/asset/run/clip/origin/completion/emission hashes before
  any inference/adaptation. Emit every development prediction/failure before any
  label scoring. Freeze/review sources, executable, fixed config and complete
  input closure; evaluate all36 unchanged cases and independently reproduce.
- [x] If development is insufficient, retain every failure/negative and record
  reproducible no-go with a concrete next decision. Otherwise define/review one
  full-book policy before complete reused held comparison and any phone integration.
- [x] If promising, integrate native versioned contracts and check real phone
  source/offline/long/resume/resource/locator/visible-rendering behavior. Otherwise
  explicitly record why this conditional branch was not taken.
  The development result is a no-go for every pair/rate, so no new held/full-book
  preparation or native phone integration was attempted for this candidate.
- [x] Update SPEC/TASKS/report with measured results and limitations. Run affected
  checks, obtain exact patch/fix follow-up review and commit T04F separately.
