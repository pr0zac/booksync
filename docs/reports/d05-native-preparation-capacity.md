# D05 native long-book preparation capacity

Status: complete as a measured Mac component assessment and compatibility fix. This is a Mac component
assessment of the supplied private pair. It does not complete transcription,
full alignment, phone resource acceptance or synchronization accuracy.

## Reproduced blocker and fix

The full native source snapshot is 99,772,475 bytes, above the alignment path's
67,108,864-byte (64 MiB) input guard. The actual unmodified alignment CLI rejects
it before looking for speech checkpoints. Increasing the guard would retain a
large unnecessary matching input: most serialized fields describe exact original
rendering locations, while matching consumes ordered IDs, resource hrefs and
words.

The fix introduces `MatchingSourceProjection`, explicitly identified as
`booksync-matching-source`, schema 1. It retains the EPUB SHA-256, current source
index version/signature and exact sentence ID/href/word order. The app alignment
benchmark requests this projection; the alignment CLI recognizes it and current
supported legacy full schema-2 inputs. The existing 64 MiB limit is unchanged.
Malformed/incompatible inputs are rejected. The matching algorithm, normalization,
map accuracy rules and original audio timeline are unchanged.

Full `SourceIndexSnapshot` schema 2, its source ranges and existing default
export/verification modes remain available. The compact format contains no
rendering ranges and must not be used as a full source snapshot. Its native CLI
mode is `BookSyncSourceIndexLab matching <resource-job.json> <matching-source.json>`.
Output paths cannot overwrite existing artifacts.

## Inputs and privacy

The originals remain read-only in ignored local `PrivateMedia/`. The EPUB is
1,579,652 bytes; its 237 HTML resources total 2,880,376 UTF-8 bytes, with a largest
resource of 52,563 bytes. A bounded local extraction job follows the actual OPF
spine and canonical native sanitization/indexing; ZIP filename order is not used.
230 resources produce indexed sentences. Archive metadata is not itself proof
of successful preparation.

The MP3 is 673,509,083 bytes, 168,368.076 seconds (about 46h46m), 16 kHz mono.
The existing five-minute plan would have 562 windows. This task does not
transcribe those windows. Private jobs, full indexes, source proofs, projections
and measurement scratch files remain ignored locally. Only aggregate numeric
results belong in this report. No source text, transcripts, private screenshots,
new service or content-upload path is added. Originals and previous artifacts
are unchanged; temporary decoded samples are removed.

## Mac component results

Environment: arm64 Mac, macOS 27.2.1 build 26B131, Xcode 27.2 build 27B52.
These are process-lifetime peak resident memory measurements from separate Mac
invocations using `/usr/bin/time -l`; they exclude child processes. They are not
iPhone resource measurements. Build time is excluded from component runs.

| Component | Baseline full input | Compact input |
| --- | ---: | ---: |
| Serialized bytes | 99,772,475 | 7,992,458 |
| Sentences | 35,197 | 35,197 |
| Raw source words | 418,262 | 418,262 |
| Isolated slim decode | 0.529 s | 0.223 s |
| Matching-index construction | 2.017 s | 2.003 s |
| Matching-index normalized tokens | 418,276 | 418,276 |
| Isolated decode/index process peak RSS | 646,660,096 B | 108,625,920 B |
| Actual alignment CLI source loading | Rejected at size guard | Passes source loading; stops at missing real checkpoint manifest |

The full-input decode/index baseline uses a numeric-only diagnostic with the
existing slim matching fields, bypassing only the read-size guard to measure
those components. It is not a successful full pipeline run. A separate full
snapshot decode takes 1.906 s with 739,655,680 B peak RSS.

The original canonical indexing/export/full decode/source verification command
takes 21.96 s with 1,316,241,408 B peak RSS; reported indexing alone is 11.509 s.
Native indexing plus compact encoding takes 11.91 s with 190,775,296 B peak RSS.
These commands do different amounts of verification work, so their totals are
not an equivalent-work speed or memory comparison. The isolated decode/index
measurements above compare the matching-input component. The initial native
build took 18.96 s separately.

An actual private-artifact comparison verifies exact equality of every ordered
sentence ID, href and word array, EPUB hash and underlying index version/signature
between compact and retained full snapshots. No words or sentences are truncated.
Raw source-word and normalized-token counts differ because the unchanged matcher
normalizes the original words. Matching-input equality does not establish spoken
correspondence.

Three native bounded 30-second `AudioDecoder` samples near the beginning, middle
and end each produce 480,000 frames at 16 kHz. Starts are 0 / 84,169.038 /
168,338.076 seconds; decode times are 0.488 / 0.470 / 0.481 seconds, with process
peak RSS 33,964,032 / 33,947,648 / 33,931,264 bytes. The tail's original frame
positions exceed signed Int32 and decode correctly. This is sampled decoding,
not whole-audio validation, speech throughput, battery or thermal acceptance.

## Verification and review

The full native suite passes 202 runner-reported test functions across eight
test executables, with no failures or compiler warnings. The suite also reports
82 parameterized-case starts; these are not added to the test-function count.
Six new test functions cover exact ordered projection equality, legacy schema-2
compatibility, malformed kind/schema/provenance/words, wrong book, compact CLI
consumption, native export immutability and the unchanged source-size guard.
The malformed-input test has ten parameter cases. Before implementation, the
new type test failed to compile and the compact consumer test rejected the new
format; both pass after implementation. A punctuation-only-word case reproduced
a validation gap and passes after the added rejection.

The generic iOS Debug build exits zero with `CODE_SIGNING_ALLOWED=NO`, compiling
the app exporter and consumer against the installed SDK and pinned cached
dependencies. It is not a signed installation, simulator run or phone test. Its
one diagnostic is Xcode's generic device-placeholder metadata message; there are
no compiler warnings/errors. No new dependency or machine-wide setup is added.

Reproduction from this managed worktree (use fresh output paths):

```sh
env CLANG_MODULE_CACHE_PATH=/private/tmp/booksync-d05-build/clang \
  SWIFTPM_MODULECACHE_OVERRIDE=/private/tmp/booksync-d05-build/swift \
  swift test --jobs 2 --scratch-path /private/tmp/booksync-d05-build/build \
  --cache-path /Users/zac/Development/booksync/.build/cache \
  --config-path /Users/zac/Development/booksync/.build/config \
  --security-path /Users/zac/Development/booksync/.build/security \
  --manifest-cache local --disable-xctest

xcodebuild -quiet -jobs 2 build -configuration Debug \
  -project BookSync.xcodeproj -scheme BookSync \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /private/tmp/booksync-d05-build/DerivedData \
  -clonedSourcePackagesDirPath /private/tmp/booksync-d05-build/SourcePackages \
  -disableAutomaticPackageResolution CODE_SIGNING_ALLOWED=NO

/usr/bin/time -l /private/tmp/booksync-d05-build/build/debug/BookSyncSourceIndexLab matching \
  /Users/zac/Development/booksync/LocalReports/D05-NativeCapacity/job.json \
  /Users/zac/Development/booksync/LocalReports/D05-NativeCapacity/matching-final.json
```

The last command is a private opt-in using the existing ignored ordered resource
job; it refuses to overwrite the retained result. Local evidence in the main
checkout's `LocalReports/D05-NativeCapacity/`: `native-suite.log`,
`unsigned-ios-build.log`, `equality-final-metrics.txt`, `matching-final-metrics.txt`,
`decode-final-metrics.txt` and `alignment-final-metrics.txt`. Private jobs and
source-bearing artifacts are excluded from Git and are not printed. Tools ran
with outer developer-tool access; whitespace checks pass.

Independent read-only review of all 14 proposed files passes spec compliance
and code quality, with no material findings or code fixes requested. It checks
canonical word production, downstream matching/provenance and supported legacy
consumers as concrete integration risks. The final review/status-only closure
is included in the required pre-commit follow-up. At the original assessment review, main T06 UI changes were separate and
awaited physical acceptance. The integration below follows their acceptance.

## Remaining work

The actual compact-input alignment command now stops at the missing real
checkpoint manifest (`NSCocoaErrorDomain`, code 260). No fake transcript is used;
no complete map, speech accuracy or full 47-hour result is claimed. The next
product prerequisite remains the T07 durable preparation workflow. T06 physical
Files-picker acceptance has since passed. The preparation workflow must drive
bounded speech windows, recover from interruption and then publish a validated map. Phone thermal/battery,
long-run storage/memory, locked/background behavior and accuracy/visible latency
remain separate checks.

The assessment was committed separately as `c48e656` on `codex/native-capacity`
while T06 awaited its phone checks. After T06 acceptance and commit `d084dd0`,
the change is brought into `codex/implementation` without modifying its nine
code/test files. Their bytes match the independently reviewed original commit.
No push is performed.

### Integration verification — 2026-11-17

With the completed import UI/storage fix present, the full native suite passes
203 test functions across eight executables, with no compiler warnings/errors.
The signed generic-iOS Debug build succeeds and its strict signature check
passes. Logs: `LocalReports/D05-NativeCapacity/integrated-native-suite.log` and
`integrated-ios-build.log`. Xcode reports its existing generic-device metadata
diagnostic. The main checkout uses the normal README SwiftPM cache arguments;
iOS uses `DerivedData/D03-Phone` and cached `.build/SourcePackages`.

The new test count includes T06's added storage regression; the nine D05 code/test
files are unchanged. This verifies integration/build compatibility, not another
private benchmark or a phone run of the new compact-input preparation path.
The earlier Mac component measurements and their limits remain unchanged.
Independent exact integration review is required before the separate task commit.
