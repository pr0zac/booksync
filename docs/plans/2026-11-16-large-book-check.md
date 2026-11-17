# Large-book native compatibility implementation plan

> **For agentic workers:** Use subagent-driven-development for D04, followed by an independent read-only review before its separate commit. The owner approved this sequence; continue without another planning handoff.

**Goal:** Establish whether the supplied long private book opens, indexes,
navigates and plays/seeks on the iPhone before building the everyday app workflow.

**Architecture:** One opt-in hosted test reuses `PublicationSession`,
`BookAnchorIndex`, `DemoPlayer` and `BenchmarkSampler`. Its ordinary generated
fixture test checks the same operation without private media. No new app screen,
processing framework, transcription, matching algorithm or dependency is needed.

**Tech stack:** Existing Swift6/iOS26+, Readium3.11.1, AVFoundation and Swift Testing.
**Spec:** [SPEC.md](../../SPEC.md), approved experimental workflow and R03/R04/A11.

## Constraints

- Keep private books, speech, source text, DOM fragments and screenshots out of
  Git and logs. Readium trace logging stays disabled. Do not attach screenshots
  or sentence-bearing values to test results. Failures use fixed result codes.
- Use existing original source ranges and original audio time. No percentage
  correspondence: selecting first/middle/last *resources* and *audio times* here
  exercises capacity, not book/audio synchronization.
- No transcription or model download. Do not touch the completed Alice files or
  change the parked Python experiments. Originals remain unchanged.
- Record simulator and phone results separately; process peak RSS includes test
  host/framework allocations and excludes separate WebKit processes. Timing is
  per stage; short playback is not a battery, long-run, accuracy or latency proof.
- Work in the existing owner-requested branch/directory. Root owns staging,
  device execution, SPEC/TASKS/README/report; worker owns the new test/project refs.

## D04 — Check native long-book compatibility

**Files:** create `BookSyncTests/Demo/LargeBookCompatibilityTests.swift`; add its
reference to `BookSync.xcodeproj/project.pbxproj`. Root records results in
`docs/reports/d04-large-book-compatibility.md` and the authoritative documents.

**Existing interfaces:**

```swift
let session = try await PublicationSession.open(file: epub)
let index = try BookAnchorIndex(sentences: session.sentences.map(AlignmentSentence.init))
let navigator = try session.makeNavigator()
try await session.go(to: sentenceID, in: navigator, origin: .restoration)
let script = try PreciseSentenceScript.make(sentence: sentence, scroll: false,
                                          follow: false, compareHighlight: true)
let audio = DemoPlayer(url: audioURL)
let success = await audio.seek(target)
try audio.play()
audio.close()
```

- [x] Add a generated-fixture hosted test using existing SourceMapping3 EPUB and
  generated/redistributable audio. Exercise the same indexing, exact-range
  navigation, seek, advancing playback and cleanup as the opt-in check. Assertions
  inspect only booleans/counts/numbers, never dump private objects or arrays.
- [x] Add a bounded explicit opt-in: read at most4096 bytes from
  `Documents/LargeBookCheckPlan.json`, require `schemaVersion:1` and
  `runPrivateLargeBook:true`. Only then read the fixed app-owned inputs
  `Library/Application Support/LargeBookCheck/Book.epub` and `Audio.mp3`.
  The private test is skipped by default; the ordinary fixture remains enabled.
  An optional `removePlanAfterRun:true` removes only this fixed plan in the
  private test's cleanup; root uses it when the original plan was absent.
  Otherwise preserve the plan and root restores its original bytes. Generated
  fixture diagnostics use a separate temporary path, never the private report.
- [x] Open/index the complete publication, then construct and retain a complete
  native `BookAnchorIndex` while navigating. Record source sentence/resource/token
  counts, separate open/source-index and matching-index time, baseline and final
  process peak RSS, and existing thermal/charging metadata. Atomic JSON numeric
  phase reports at `Documents/LargeBookCheckReport.json` make a resource stop
  distinguishable from missing setup; no general supervisor or telemetry.
- [x] Mount the actual navigator in a test window. Choose an indexed sentence in
  first/middle/last distinct source resources where available; navigate using its
  source ID and assert the shown exact DOM range via `compareHighlight:true`.
  Record numeric success and time per position. Do not record text, hrefs, IDs,
  rendered images, JavaScript, screenshots or publication metadata in the report.
- [x] Load the actual local audio, determine finite duration with the installed
  AVFoundation APIs, then seek to near beginning, middle and end. Verify seek
  success, actual time tolerance and positive time advancement during short real
  playback at each target. Record numeric targets/actual times/elapsed time.
  Release observers/session/player, detach navigator and restore prior test window
  and idle timer. Keep the test finite (five-minute Swift Testing time limit).
- [x] Run the generated test on the booted simulator with a suite-level filter;
  verify actual selected counts in xcresult, not just exit status. Root stages
  private files and temporarily enables the phone plan, builds/runs the same suite
  on the physical phone, retrieves only its numeric report, and restores the plan.
- [x] Record actual phone evidence or a precise measured stop, limitations and
  the next action. Review all code/tests/config/docs and commit D04 separately.

## Next authorized sequence

After D04, build durable storage/import/preparation and their usable library/UI
flow (T05–T08) as an explicitly experimental app, reusing the existing components.
Full long-book preparation follows that recoverable workflow; reader/player
refinements follow. This owner-approved development exception does not waive the
full multi-book accuracy, resource, privacy or personal-use acceptance targets.
