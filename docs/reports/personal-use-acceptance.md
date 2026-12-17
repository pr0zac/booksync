# T18 personal-use acceptance

Status: in progress. The baseline under test is `ede23a3`. Keep simulator,
physical-device, and alignment-quality evidence distinct. The earlier matcher
feasibility reports retain their measured results and thresholds.

## Build and test baseline

Run the [README build and test commands](../../README.md) with pinned packages.
Record the Mac SwiftPM suite, iPhone Release build, hosted iOS suite, and
generated UI regressions here as they finish. Local results are under
`LocalReports/T18-Acceptance/`. Record the reason for each skip. Use the saved
hold-out targets again if the matcher changes.

- The Mac SwiftPM run passed all 261 test functions across nine test processes.
  The T18C checkout passed the same 261 tests on November 28. See
  `Mac-SwiftPM.log` and `T18C-Mac-SwiftPM.log`.
- The four Python fixture commands passed 24 tests. The annotation-server suite
  bound its temporary server on localhost. See `Python-Fixtures-Verified.log`.
- The unsigned Release build for the generic iPhone destination exited zero
  on the baseline and T18C checkouts. See `Release-iPhone-Build.log` and
  `T18C-Release-iPhone-Build.log`.
- The hosted iOS baseline reported 249 passes, one failure, and 14 skips. The
  skips cover optional fixture or device-only paths. The failure was
  `ReaderControlsTests.unrelatedUnresolvedImageLetterDoesNotExcludeTheSelectedSentence`.
  The expected reading anchor was absent after the test selected the word.
  The isolated rerun passed on the iPhone 17e simulator. See
  `Hosted-Baseline-summary.json`, `Hosted-Baseline-tests.json`, and
  `Reader-Selection-Focused-summary.json`.
- The generated UI baseline on iPhone 18 Pro Max reported three passes, six
  failures, and one skip. The skip was the initial title test on an already
  imported pair. Failures covered reader accessibility, a generated slider
  drag, three switching cases, and the generated selection flow. On the
  iPhone 18 Pro retry, accessibility and the slider passed. See
  `UI-Baseline-summary.json` and `UI-Focused-Retry.xcresult`.
- T18C diagnosed and fixed the starting-position chooser accepting a tap
  during EPUB restoration. All four outstanding switching and reader UI
  cases passed on the iPhone 18 Pro simulator (iOS 27.2) after the fix. See
  the [T18C report](t18c-simulator-reader.md) for those results, the renderer
  crash on the reused Pro Max, and the passing chooser check on a fresh Pro Max.
- A November 28 hosted rerun failed to compile using the reused build
  directory. The fresh-directory run reported 250 passes, two failed tests,
  and 14 skips. Two interrupted-drag variants timed out before WebKit reported
  an initial viewport. The saved-selection feedback test also failed to
  observe the expected feedback. See `T18C-Hosted-Full.log` and
  `T18C-Hosted-Clean.xcresult`.

## Physical-device runs

Use the iPhone 15 Pro and record the installed build and OS. The full public-domain
Alice EPUB and MP3 and Oz EPUB and M4B are available in the local public sample
cache. Use separate test copies so each run exercises Files import and deletion
can verify the originals remain available. Verify the selected files against
`Public-Pair-Fingerprints.txt` in the local report directory.
The audio durations are 10,045.886 seconds for Alice and 13,501.265 seconds
for Oz. Oz has 25 M4B chapter markers. See `Public-Pair-Inventory.json`.
The four public test copies were placed in iCloud Drive → Downloads →
BookSync Acceptance at the owner's request. Every copy matched its cached
original's SHA-256.

### Full Alice MP3

The owner imported both files through the iPhone's Files picker. The app's file
fingerprints match the cached public originals. All 34 windows finished in
232.88 seconds for 10,045.96 seconds of audio as measured by the app. The run
ended **Ready with gaps** and published a checksum-verified 547,866-byte map.
The map has 1,636 anchored sentences and timed spans covering 75.8% of audio
duration. The coverage estimate measures how much of the timeline has timed
evidence. Correspondence accuracy remains a separate acceptance check.
See `Phone-Alice-Full-Result.json`. The first matched switch and exact playback
resume passed the owner's walkthrough near 1:30. The owner also confirmed
restart restoration and backward switching. The public record moved from
111.8361 to 96.8361 seconds, kept the exact resume time, and saved the source
anchor for that time. See `Phone-Alice-Full-Reopen-Summary.json`. Cross-chapter
navigation passed on the signed T18C build. The owner opened Chapter II,
selected “Curiouser and curiouser!”, switched to Listen, and heard that line.
The public record moved from the Chapter I source resource to the selected
Chapter II sentence, mapped at 810.280 seconds, and paused at 812.031
seconds. See `T18C-Phone-Alice-After-Chapter-Record.json`.

During the requested offline walkthrough, the owner saw the highlight clear on
tapping Read and a brief “Opening the corresponding passage…” indicator. At
839.441 seconds the app changed from listening to reading, saved the source
anchor for the active timed span and its reader locator, and retained the
exact audio resume time. See `T18C-Phone-Alice-Offline-Read-Record.json`.
The owner confirmed the yellow highlight stayed steady while the sentence
was being spoken before tapping Read.

### Full Oz M4B

The owner imported the full Oz pair and confirmed the title clear button from
T18A (`8f68bd3`) worked on the phone. The app's EPUB and M4B fingerprints match
the cached public originals. All 46 windows finished in 344.53 seconds for
13,501.21 seconds of audio as measured by the app. The run ended **Ready with
gaps** and published a checksum-verified 699,300-byte map with 2,231 anchored
sentences and timed spans covering 78.2% of audio duration. See
`Phone-Oz-Full-Numeric.jsonl` and `Phone-Oz-Full-Result.json`. The owner
encountered the synchronization alert before reaching the requested chapter.
The device had saved 3.2694 seconds in listening mode. The map's first trusted
span starts at 19.98 seconds, consistent with the alert's nearby 0:20 action.
T18B (`814e5f9`) corrects the first-use alert and keeps recovery tied to an
active request to change modes. Seven focused model tests passed, including
regression checks for unexpected alerts and canceled opening requests.
CoreDevice installed and opened the signed build after the iPhone reconnected.
The owner confirmed Oz opened directly in Listen. See
`Opening-Gap-Alert-Device-Install-Connected.json` and
`Opening-Gap-Alert-Device-Launch-Connected.json`.

The related simulator UI check stopped at the starting-position chooser. The
archived accessibility trees from both the baseline and updated runs show the
chooser still on screen after the tap. The alert change runs after adoption,
so this UI check ended before it reached the changed branch. T18C verified
the chooser fix and the explicit recovery behavior in the same simulator
test. See `UI-Baseline-LowConfidence-Hierarchy.txt`,
`Opening-Gap-Alert-UI.xcresult`, and the
[T18C report](t18c-simulator-reader.md).

On the iPhone the owner confirmed chapter selection, return to the matching
page, and resume near 8:25. The public record advanced its event revision,
retained the reading anchor, and saved listening at 510.0690 seconds. See
`Phone-Oz-Full-Handoff-Summary.json`.

On November 28, the signed T18C build installed in place on the iPhone 15 Pro
running iOS 27.2.1. The public Oz record was byte-identical across installation
and retained its saved position near 8:30. Local verification passed for the
code signature, current profile, signing certificate, and signed entitlements.
iOS denied both launch attempts with its security error for signing,
entitlements, or developer trust. See
`T18C-Device-Install.json` and `T18C-Device-Launch-Retry.json`.
The owner then opened the app on the phone, reopened Oz in Listen, and
paused at the displayed 8:31. The public record advanced from 510.070 to
510.659 seconds with the same source files and map. This verifies the
saved listening position survived the in-place update and relaunch. See
`T18C-Phone-Oz-Reopened-Record.json`.
Three backward skips moved Oz from Chapter II to Chapter I at 465.660
seconds. The owner tapped Read and
reported a brief popup whose text was unreadable. The resulting public
record saved reading mode at the exact mapped source sentence, advanced
the event revision from 33 to 41, and retained 465.660 seconds as the
audio resume point. See `T18C-Phone-Oz-Backward-Attempt-Record.json`.

### Remove both public test pairs

The owner deleted the full Alice and Oz test entries through Book Details.
The two pair IDs were absent from the app library and cleanup folders. Scratch
and pending deletion were empty. After CoreDevice relaunched BookSync, the three
preexisting library IDs were still present and neither test pair returned. The
four iCloud Drive source files matched their pre-deletion SHA-256 values. See
`Phone-After-Public-Deletion-Relaunch-Books.json` and
`Files-Originals-After-Deletion.txt`.

For each pair, import from Files, finish preparation, and note the status and
coverage. Read a matched passage, switch to Listen, then switch back to Read at
the same place. Resume listening to check the exact paused time. Reopen after
terminating the app and confirm the saved location. Repeat across a chapter
boundary and backward, then delete the test pair and check Files and the library
after relaunch. Capture approximate media times and outcome codes. Use
redistributable fixtures in any screenshots or diagnostics.

Run the supplied long pair through preparation in the regular app. Record
import and preparation time, each stage, completed windows, timed coverage,
elapsed / audiobook duration, peak app resident memory, peak scratch and final
storage, battery observations, charging, and thermal state. Include one pause
and resume and verify reuse of a finalized checkpoint. Record any unavailable
measurement and its reason. Keep numerical long-pair observations local and
exclude the publication text and transcript from tracked evidence. Ask for the
owner's assessment of the observed wait before changing the preparation flow.
The owner started preparation for the previously imported reference pair on
November 28, paused after the first checkpoints finished, and resumed from
them. The first checkpoint retained its file size and modification timestamp
across pause and resume. See `Long-Pair-Current-Preflight.json` and
`T18-Long-Pair-Job-Samples.jsonl` for local measurements. The app later paused for thermal
pressure, resumed from its saved count after cooling, and paused for thermal
pressure again. The checkpoint remained present at both stops. A short
Instruments preflight recorded idle BookSync memory and device thermal state.
The active trace returned no app memory samples after the Instruments
connection ended. A subsequent debugger attempt did not reach a stopped
session. The thermal stops, sampled scratch sizes, and measurement limits
are recorded in `T18-Long-Pair-Partial-Summary.json`. Import timing was
unavailable because the pair was already imported. The owner chose to leave
the job paused after the second thermal stop. Full preparation and final
alignment coverage remain pending.

## Acceptance record

| Check | Earlier verification | T18 evidence and open checks |
| --- | --- | --- |
| A01 Import | [Files import](t06-file-import.md) and [EPUB compatibility](t06a-genefather-compatibility.md) | Both Files imports matched the full source pairs. Use the linked rejection, cancellation and injected low-space checks. |
| A02 Preparation recovery | [Foreground recovery](t07-preparation-recovery.md) and [lock behavior](background-preparation.md) | Both public pairs finished. Long-pair pause and checkpoint reuse verified. Long-pair completion is pending. |
| A03 Read and listen | [Progress coordinator](t11-progress-coordinator.md) | Both formats survived relaunch and backward switching. Alice crossed into Chapter II from the reader. Oz crossed back into Chapter I from the player. |
| A04 Exact resume | [Progress coordinator](t11-progress-coordinator.md) | Both formats preserved exact audio resume time. Selecting a different Alice sentence started audio at its new mapped time. |
| A05 Live highlighting | [Narration following](t12-narration-following.md) and [T17 checks](privacy-accessibility.md) | Highlight steady in the current Alice device check. The T18C simulator run covers browsing and return to the unchanged narration time. |
| A06 Gaps and mismatches | [Alignment recovery](t13-alignment-recovery.md) | The T18C simulator run covers explicit gap recovery and independent positions for a mismatch. Oz's device run covers opening directly at the saved audio time. |
| A07 Background audio | [Device playback](device-playback.md) | Physical lock-screen, accessory removal and interruption evidence is in the linked report. |
| A08 Position and layout | [Reader controls](t09-reader.md) and [T17 checks](privacy-accessibility.md) | T18C simulator appearance, rotation, and reopen passed. Both public pairs preserved positions across relaunch on the iPhone. |
| A09 Offline use | [T17 checks](privacy-accessibility.md) | The owner confirmed a steady highlight in the current Alice spot check. The device record preserved the matching sentence and exact time on switching to Read. |
| A10 Deletion | [Pair deletion](pair-deletion.md) | Both public pairs removed and absent after relaunch, with all four source files unchanged. Active-work deletion is covered by the linked earlier checks. |
| A11 Large files | [Native reading and playback](d04-large-book-compatibility.md) and [Mac preparation components](d05-native-preparation-capacity.md) | The integrated run reused checkpoints after a thermal pause. Full preparation, active memory measurements, and integrated low-space verification are pending. |
| A12 Accessibility | [T17 checks](privacy-accessibility.md) | Generated native audits and reader controls passed on rerun. Physical VoiceOver observations are in the linked report. |
