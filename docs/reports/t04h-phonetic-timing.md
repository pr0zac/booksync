# T04H phonetic timing assessment

Status: completed runtime/source-policy assessment with a prospective no-go,
2026-11-14. Independent intake/source-audit review passed.
No acoustic model has been instantiated and no H audio processed. This bounded
assessment stops before the provider experiment; T05 remains blocked.
[Contract](../decisions/phonetic-timing.md),
[plan](../plans/2026-11-14-phonetic-timing.md).

## Isolated runtime evidence

Host arm64/macOS27.2.1. Exact public micromamba2.10.0-0 standalone binary is
15635200 bytes, SHA-256
`c547639f5caf742236641c362746abb4a3505774753ecd08fe341643670c4c01`.
Official BSD-3-Clause license text is retained. The pinned dry-run solves226
packages totaling277728225 archive bytes:165 osx-arm64 and61 noarch. All
archives were independently checked against size, published SHA-256 and MD5,
FETCH/LINK identities and the ordered explicit package list. License declarations
are retained; this is not a redistribution/legal-compliance audit.

Package manifest
`3dccb4b69922d8fea9349740b66be4c95bf715f8a269daf9e40dfdda5ed14936`
and download completion
`712e7f3e4b571a0330824bac66639cb212153b288afd11c559c2e3b9fe6a19aa`
pin the complete set. Exact offline install job2 is
`7ac30dd63a3f680378d0f65a977bcbdcc51a8106c55e9efd57f8e6e2ac9a8a7b`.
It uses only the explicit owned rc file/cache/prefix, disables environment
configuration, package link scripts and bytecode compilation, and copies files
instead of linking the cache. The reviewed OS profile
`90bed33918943255b71ff5f5472328dd32bf0cf255bbd5877c6116224f88b9ad`
denies network, outside experiment/temp writes and user Conda/Mamba cache reads.
Inside/outside write probes confirmed the policy before execution. HOME, shell
startup, Homebrew/system Python and user/global developer configuration were
not changed; no PostgreSQL service was initialized or started.

Preserve the first failed installer attempt: its process exited1 before any
package linked, although its top-level JSON said success. Default secondary
cache/global environment registration access was blocked by the OS policy.
Captured pinned source and an effective-config probe established the correction:
explicit owned rc paths replace default discovery, and `install` into a generated
empty owned environment avoids `create`'s registration path. No global access
was enabled, no HOME override used and no failed artifact overwritten.

The independently reviewed revised install exited0 in22.838s, maximum child
RSS140722176 bytes, with226 exact installed package records. These are installer
figures, not acoustic speed or total hardware memory. Prefix baseline
`2c8c7244b6e376eb5f64968a5c7a1ba30844b8f4d3d295621ddd6e37ea9def60`
lists27727 files/1818 symlinks/1312048618 regular-file bytes. All symlinks resolve
inside the prefix and none are broken. All regular-file bytes and normalized symlink targets remained unchanged during
offline read-only-prefix inspection. The first manifest normalizes `.././` link
spelling; a separate additive raw `os.readlink` manifest preserves exact link
text for the eventual acoustic freeze, without altering the original evidence.

Verified actual imports: Python3.12.16, Kalpy0.10.5, MFA3.4.3, NumPy2.5.4 on
arm64. Preserve two probe corrections: Python distribution name is `kalpy-kaldi`
(Conda/import name `kalpy`); the installed CLI exposes `mfa version`, rather than
`mfa --version`. Corrected root/align/configure help and version commands exit0.
Configure changes only experiment-owned MFA state. A generated empty database
using MFA's actual `DatabaseMixin.initialize_database` creates26 SQLite tables
and executes a query, with PostgreSQL/automatic server/multiprocessing disabled
and one job/thread. No corpus, acoustic model or audio is involved.

## Pinned public acoustic assets

Repository `MontrealCorpusTools/english_mfa`, revision
`1009e3c6c689f10875146a5e4e5c2233f8eaf922`, CC-BY-4.0. Exact14 selected files
total104911104 bytes: acoustic files, US dictionary/rules, license and card.
Asset completion
`4eac075f6e5ff607ff701a5e1b18c250d8fef1377c015c73e25631210d67ddf6`
retains exact Git-object/LFS/file hashes using the already tested frozen bounded
downloader. No G2P model or other dialect was downloaded in this intake.

Static metadata reports GMM/HMM version3.3.0,16kHz features with10ms frame shift
and English US as default dictionary. Its language field is `unknown` and phone
set enum is `UNKNOWN`; preserve those values instead of claiming automatic
language identification. The official repository/dictionary select the fixed
English asset; this is not acoustic compatibility or accuracy proof.

MFA's actual dictionary parser reads75422 pronunciations/61034 distinct words,
using79 phones, all present in the acoustic inventory. Four pronunciations
legitimately omit probability columns. An initial uniform-six-column probe
rejected them; preserve that result and the native-parser correction without
editing any asset. Nominal10ms feature spacing is not a boundary error guarantee.

Final runtime/asset/native schema/config/generated-SQLite intake completion
`6dbe005e74a595ec04fd0a30c1f0ad8f59ffd080b2e0405666881ca47f0a09d9`
binds98 inputs plus the complete installed prefix manifest. Four meaningful
package-plan guard tests pass normal/-O, including encoded epoch punctuation,
foreign/traversal/platform rejection, changed/duplicate link sets and strong
digest/size requirements. The actual stream verifier is the unchanged frozen G
helper with its prior generated corruption/cancellation/atomic-publication tests.

## Adapter implementation and pre-audio checks

Formal design review approved the source/clock, pronunciation, feature/model,
whole-unit/canonical, exclusion, closure and process-limit protocol. The first
source-only frozen candidate, `2383890fcaf2d7226d608f349ecda802516b57bdc35ce4d4b65546f6361f062e`,
retains41 files/1324 external bindings plus the full runtime prefix. Its36 plans
contain11787 actual recognition words. It has never instantiated an H model or
processed audio; it remains unchanged after review identified implementation
issues. No prediction or label comparison exists yet.

Native dictionary export `71f990afbd262e93e1c3ecf0def533ca57fbb093c645d14dd80d2695dd855754`
contains the exact75422 MFA-parser pronunciation records. A static construction
guard initially assumed only `<unk>` could use `spn`; the supplied dictionary also
contains three explicit noise labels. Preserve those native records without
inventing source words. Actual OOV input positions remain explicitly declared,
and unknown/silence-only pronunciation cannot produce positive source support.

The independent review identified noncanonical source-only relations incorrectly
becoming opaque, incomplete transition-ID validation, unmetered inner work scans,
and supervision visibility/cleanup gaps. The follow-up code preserves valid timed
unqualified context as a source veto, validates every transition against the native
selected-model inventory, meters/indexes scans, and fails closed on observation or
cleanup loss. Positive multi-unit canonical first-source/80% literal coverage,
delayed cancellation/budget, strict opaque overlap and malformed path regressions
are included.

The same review found consumed-artifact/binding races, missing final validation of
earlier outputs, interrupted-bootstrap recovery gaps, coordinator SIGTERM cleanup,
graph/decoder topology compatibility, a missing enforced outer launcher, and
fixed untimed-target availability gaps. Follow-up code/tests address each; exact
follow-up freeze review remains required before any acoustic execution.

Under the original OS network/write sandbox, the first pinned-runtime generated
suite failed five supervisor checks: launching `/bin/ps` returned EPERM. This
is an executable-policy limitation, not a model/accuracy result. The replacement
uses the installed Xcode SDK's `proc_listpids(PROC_PGRP_ONLY)` and
`proc_pidinfo(PROC_PIDTASKINFO)` APIs directly, preserving the same sandbox. The
actual96-byte task-info structure and class APIs were checked against the installed
headers/native extension. The retained failed test/probe remains separate from
subsequent success; no model/audio was used to debug it.

Current71 generated checks pass normal/-O under both host Python and the pinned
Python3.12.16 inside the original offline/read-only-prefix sandbox. This includes
real generated process-group timeout, orphan/visibility/RSS failure, coordinator
termination, create-only receipts, stale/corrupt consumed bytes, later-output
tampering, staging bootstrap recovery, source/crop/ordinal/phone/frame/OOV,
canonical, first-source/literal coverage, typed continuity and fixed-target
availability tests. These are adapter checks, not acoustic or iPhone evidence.

## Reproduced source-only prerequisite no-go

The intended protocol treats fixed native untimed/raw-uncertain exclusions as
opaque for target availability. A correct implementation cannot pass this trial's
zero-unavailable precondition: Pride development-003's fixed target is
7202.281778s, inside the original raw-uncertain interval [7194.58,7205.5]. The
intersection with its planned input is [7195,7205.5]. Native export
`738897d0a7be2d2f24291eb5296dc5c44c5d5164e8876138af1880928173f4e6`
retains it as `rawUncertain[23]`; native normalization retains it as `fixed[27]`
after four untimed exclusions. No annotation role, sentence text or onset is
needed for this availability proof.

Source-only audit freeze
`1f3420ff9bfc74488749db5edaf7f78be04cd5ff34e0b2462e7d3eebeaa7e6e7`
contains10 files/1410 external bindings. Its execution binds1421 total inputs,
captures/validates every decoded source/plan/native export, verifies normalized
fixed ranges exactly equal native `untimed + rawUncertain`, and checks the entire
prefix's27727 regular files/1818 raw links before and after. Its pure6-test suite
passes normal/-O, with the initial failing implementation log retained. No acoustic,
alignment-scoring or annotation-value import is present in the executing audit.

Both original36-case audits exit0 under the frozen OS network/write-denied profile.
All36 targets are inside their native source admission. Exactly one target is
inside fixed opaque uncertainty: Alice0/12, Oz0/12, Pride1/12. No target is inside
a planned partial/nonlexical unit barrier. These are prospective source-policy
counts, not trusted/strict/joint/seek/quiet accuracy scores.

The two `source-feasibility.json` outputs are byte-identical, SHA-256
`59e72aa7232d210a6ca487b1dc85be6e17398ec37653e6af2b32dc827a6a74cd`.
Their create-only completion records are
`6be7708d35f4a404cf0c0b87c666774453a5309621365a3fab998fe78792a4be`
and `1df0d7634e2e24b988b0db89bfb5e9c526307196a34f8a4353183a0ebb17515a`.
All media/transcripts/runtime/snapshots remain ignored in `LocalReports/`.

The actual command, with preserved HOME/USER/LOGNAME and the captured clean
`runtime-inspection-job-3.json` environment overrides, is:

```sh
/usr/bin/sandbox-exec -f /Users/zac/Development/booksync/LocalReports/T04H-Phonetic/SourceAuditFreeze/runtime.sb \
  /Users/zac/Development/booksync/LocalReports/T04H-Phonetic/runtime/env-2/bin/python -B \
  /Users/zac/Development/booksync/LocalReports/T04H-Phonetic/SourceAuditFreeze/run_source_audit.py \
  /Users/zac/Development/booksync/LocalReports/T04H-Phonetic/SourceAuditFreeze/manifest.json \
  1f3420ff9bfc74488749db5edaf7f78be04cd5ff34e0b2462e7d3eebeaa7e6e7 \
  /Users/zac/Development/booksync/LocalReports/T04H-Phonetic/source-audit-1
```

The second run changes only the owned output directory to `source-audit-2`.
Results are create-only; a later reproduction must use a fresh subdirectory
inside one of those permitted owned output trees. This does not change source
inputs, policy or result values.

The first candidate's implementation has a separate availability bug: it checks
new acoustic opaque ranges without all native fixed uncertainty. It was never
executed. The audit establishes the correctly implemented policy's prerequisite
failure, not an unavailable prediction produced by that buggy candidate. The
unexecuted follow-up adapter snapshot contains partial fixes and is explicitly
unapproved for model/audio use. Its generated guards do not replace final review.

## Decision and carried-forward work

Stop H as a runtime/source-policy assessment with a prospective no-go. There
are zero H model/audio jobs, zero H predictions, zero H annotation comparisons,
and no measured phonetic accuracy, acoustic compatibility, speed, memory, full-book,
held-out or physical-device result. The zero-unavailable precondition belongs to
this trial; explicit uncertain/unmatched passages remain valid product behavior.
No earlier source/audio/annotation/control artifact or owner's0.5s budget changed.

T04I must trace uncertainty across every existing native observation/join and
later source reconciliation, then independently review a general prospective rule
before any acoustic execution. An exclusion cannot simply be suppressed because
it covers a required checkpoint. Genuine unqualified/untimed material remains
explicit; any replacement needs source and physical support with complete unit/
canonical/order/component/exclusion proofs. The phonetic provider remains
unassessed and is carried forward in that task, including all36 original outcomes,
unchanged closed source-v2/E scoring and conditional full-context/product/phone
gates. No deployment/private transfer or complete route has been selected.

## Review and verification boundary

Independent review passed for the exact98-input intake, every prefix file/link,
package identity, model asset, dictionary inventory and generated database. The
additive raw-symlink manifest was also independently verified. No unresolved
material findings remain in the original intake stage. The acoustic design was
reviewed, but the full candidate implementation was not approved. Its unresolved/
unverified follow-up work is deferred rather than marked complete. The separate
source-audit exact review and independent original-export recomputation passed:
all10 audit files/1410 external bindings, both1421-input receipts, full27727-file/
1818-raw-link prefix and all36 plans were independently checked. No material
findings remain for this bounded assessment. The original two raw payloads at
the Pride23/24 seam reproduce its expanded exclusion without annotations;
source-refined admission endpoints are7200.10/7200.46. The acoustic snapshot
remains unapproved. Exact staged-doc review is required before the separate H
commit. No new app build/simulator/phone check was run because no app code or
dependency changed. Source evidence in any subsequent trial must stay
native C qualification, with actual recognition context, original ordinals and
clocks, whole units/canonical groups, unknown/foreign vetoes and explicit failures.
OOV/pronunciation handling and returned word/phone projection need a fixed policy;
no expected label text, missing first words or favorable crop/path selection.
T04I must freeze all36 public predictions before unchanged source-v2/E scoring at
every rate. No app dependency, iPhone feasibility, Mac-companion/cloud deployment
or private transfer is selected by this assessment.
