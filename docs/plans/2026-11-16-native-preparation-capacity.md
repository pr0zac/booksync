# Native long-book preparation capacity plan

> **For agentic workers:** Use subagent-driven-development for D05, independent exact review, and a separate detailed commit. The owner explicitly selected native 1Q84 capacity work while the phone is away; keep the reviewed import UI in its original checkout.

**Goal:** Measure the actual native preparation components on the supplied long
pair on the Mac, find any concrete size/memory/decoder limit, and address a
reproduced bottleneck with a small compatible change.

**Architecture:** Reuse the canonical Swift source indexer, source snapshot,
matching index, bounded decoder and existing command-line tools. Build/extract
only bounded local resource inputs. Start with numeric baseline measurements;
implement no optimization before measuring a failure or clear bottleneck.

**Spec:** [SPEC.md](../../SPEC.md), experimental workflow/R02/R05/A11.
**Tech stack:** Existing Swift6/macOS15+ native tools and Foundation/AVFoundation;
no new dependency, ASR model or backend. iPhone compatibility remains a later
physical check; the original Mac assessment ran while the phone was disconnected.

## Isolation and privacy

- This managed worktree starts at committed T05 (9e2c0db). Main checkout
  `/Users/zac/Development/booksync` retains reviewed T06 changes and its signed
  build, awaiting actual Files-picker acceptance. Do not alter/stage that work.
- Read original inputs from main checkout's ignored `PrivateMedia/1Q84.epub`
  and `1Q84.mp3`; never modify originals or put private data in Git/logs. Jobs,
  full indexes, source proofs and scratch output remain ignored local artifacts.
- Console/report output contains only stage/result codes, sizes, counts, timings
  and process resource metrics. Never print source text, transcript, HTML, full
  DOM objects, private screenshots or metadata. No content uploads/model downloads.
- Do not resume old Pride/Python proof/controller work. A bounded ZIP-resource
  reader for the native tool is input preparation, not another processing system.
- No full47-hour transcription/alignment without real completed transcript data
  and the recovery-capable workflow. Do not fabricate speech to claim processing
  success. Generated stress evidence stays distinct from actual source/audio.

## D05 — Assess and improve native long-book preparation capacity

**Ownership:** worker owns narrowly justified native source/artifact/decoder tool
or core changes and focused tests after reporting its measured baseline. Root
owns this plan, SPEC/TASKS/README/report and integration/commit. No UI changes.
Do not add a general runner, supervisor, receipt/evidence system or benchmark matrix.

- [x] Verify a clean linked worktree/branch and existing baseline checks. Reuse
  cached pinned dependencies and normal Swift commands; no machine-wide setup.
- [x] Inspect the actual preparation path and its guards: full source export,
  current64MiB pipeline source-read limit, snapshot encoding/decoding, matching
  index and bounded audio decode. Record what is and is not reached without
  private completed speech checkpoints.
- [x] Construct a bounded resource job from the EPUB's real reading order (do
  not guess from ZIP filename order or label/history). Validate paths/count/size,
  read UTF8 resources and run the existing native canonical source indexer.
  Preserve original source ranges/identities and canonical HTML policy.
- [x] Measure source indexing plus actual serialized artifact size, decode cost
  and process peak RSS using ordinary tools such as `/usr/bin/time -l`. Record
  build time separately. Test the current pipeline's size/schema compatibility
  directly; do not infer phone fit from a successful Mac encode.
- [x] Where a small existing/native tool suffices, exercise original audio decode
  near beginning/middle/end with bounded windows and cleanup; preserve original
  timestamps and frame coverage. Do not decode or load the whole audiobook.
- [x] Report baseline counts/bytes/timing/memory/exit results to root before any
  change. If a limit fails, propose the smallest fix preserving complete source
  mapping/provenance, cancellation, format versions and original timelines. Do
  not silently raise resource limits, omit data while calling it a full snapshot,
  or weaken matching/accuracy rules to get a pass.
- [x] For an authorized measured fix, add meaningful generated regressions, run
  focused/full relevant native tests and repeat the same private component
  measurement. Boundaries between compact matching inputs and original rendering
  source mapping must remain explicit. No hidden change to historical artifacts.
- [x] Record actual Mac evidence/limitations/next phone or transcript prerequisite,
  independently review exact code/tests/config/docs, and commit D05 separately in
  this branch. A precise capacity assessment may complete even if full processing
  remains untested; do not claim general long-book readiness or accuracy.

## Integration and follow-up

The original assessment kept T06 incomplete while the phone was away. Following
T06 phone acceptance and its separate commit d084dd0, integrate the reviewed
capacity change into the main implementation, resolving documentation only as
needed. The full preparation
job, thermals/battery, interruption/resume, accuracy and display-latency criteria
remain unchanged. No push or distribution work is authorized by this plan.

## Measured baseline and authorized fix

The unmodified canonical source export is 99,772,475 bytes (95.15 MiB), with 35,197
sentences and 418,262 raw source words. The actual alignment CLI rejects it at its
64MiB guard before looking for speech checkpoints. Mac combined source indexing/
encoding/full verification takes 21.96 s and peaks at 1,316,241,408 B. A diagnostic
using the existing slim matching fields builds 418,276 normalized tokens; three
bounded 30 s original-audio decodes pass, including tail frames beyond Int32.
These are component observations, not full preparation or phone measurements.

Ruling: introduce an explicitly distinct versioned compact matching-source
projection, retaining the full source snapshot format for rendering/lineage and
existing callers. Keep source provenance, canonical sentence IDs/resource order
and original word sequence byte/element exact; do not label the projection as a
full source snapshot or change current limits/accuracy semantics. Native app
alignment should request this compact input, and both native consumers should
recognize/validate its explicit kind/schema plus underlying current source-index
identity. Preserve small supported legacy full-snapshot inputs where compatible;
reject v1/stale/wrong-kind/wrong-book data. Keep original full/private artifacts
unchanged. Validate generated edge cases and exact private projection equality,
then repeat the measured byte/time/memory/source-read tests. A missing real
transcript remains an honest stop beyond the source/matching prerequisite.

Integration check2026-11-17: the nine native code/test files equal original
reviewed c48e656. Combined main-checkout native suite203 and signed generic-iOS
Debug build/strict signature pass. No new private/full processing claim follows;
exact integration review is the last step before its separate task commit.
