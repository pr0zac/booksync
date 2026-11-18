# T13 alignment recovery

T12 commit `fff1378` is the baseline. T13 implements the recovery options in
[R06 and A06](../../SPEC.md).

The existing alert appears when Read or Listen has no reliable counterpart.
T13 explains which format is open and shows the separately saved progress.
The last verified location can provide context while preserving raw progress.
A clearly labeled matched passage requires an explicit selection.

The suggestion is limited to an exact verified sentence start within
30 seconds of the confirmed audiobook time, or within five sentences of an
exact EPUB anchor on the same resource. These are choices for presenting
nearby passages. They leave the alignment and timing policy intact.

Book Details explains ready with gaps and needs attention, including when
to check the matching EPUB and unabridged audiobook and how to open the existing
Preparation screen. Independent reading and listening remain available.

## Initial generated UI attempt

The first opt-in simulator run failed at its original first-use setup branch.
It timed out waiting for Listen after overlooking the chooser. It did not reach
the new matched-passage assertion. The generated-only result is retained as
`LocalReports/T13-Recovery/Initial-UI-Setup.xcresult`.

The revised setup waits for the reader, an unavailable switch, or the first-use
chooser before choosing a path. It reached the player's confirmed 29–30 second
gap and the existing Stay action. The baseline failed the new assertion for
**Read matched passage at 0:32** with one failure, zero skips, and zero runtime
warnings. The generated-only control is retained as `Gap-Choice-Control.xcresult`.

Book Details distinguishes synchronization with gaps from an empty validated
map. The mismatch guidance directs the reader to confirm the same unabridged
edition, import a different pair if needed, and retry explicitly. Preparation
invokes the established start-over action for this choice, retaining saved
reading and listening positions.

## Regression tests and review

The fixture has a timed match at 8 seconds, another at 32 seconds, an
unmatched gap, and text absent from the map. Alternate guarded scenarios
exercise an exact reading anchor with no match and an empty map in the
needs-attention state. These cases exercise recovery from those published map
states. Evaluating the matcher against audiobook editions remains a separate
acceptance check.

The first complete candidate passed the native progress suite on iPhone 18 Pro
simulator, iOS 27.2 build 24B8117, with 29 functions across 33 invocations and
zero failures, skips, or runtime warnings. The three SwiftUI scenarios also
passed. They confirmed the actual gap actions, both directions of explicit
matched switching, independent saved positions, and mismatch guidance and
retry routing. They open the retry screen without starting preparation.

Independent review found that a nearby choice could outlive a replacement
alignment or an intervening layout change. It also found that the independent
button needed to distinguish an actual saved position from a beginning. The
first correction rechecks the selected generation and current input after
settlement, gives a current timeout a fallback, and labels the beginning
explicitly. Its full simulator progress suite passed 30 functions across
37 invocations, with zero failures, skips, or runtime warnings.

A follow-up review identified the later boundary where the candidate Reader
movement has run but the ordered write can still fail. The final candidate
keeps the candidate reading authority provisional until storage accepts the
position, restores the previous viewport on failure while the same request
owns it, and respects newer user input. Ordinary matched switching still
uses the existing exact confirmed audio time.

The full rollback candidate passed 32 functions across 39 invocations, with
zero failures, skips, or runtime warnings. The final correction waits for an
accepted recovery write before applying a pending reflow and uses the newest
explicit reader metadata for subsequent audio commands. The four affected
pending-write cases passed on the exact final source, with zero failures,
skips, or runtime warnings. These exercise both failed and accepted writes
with real WebKit navigation, layout, or native audio seek. Their result
bundles are `Candidate4-Progress-Hosted.xcresult` and
`Candidate5-Pending-Write.xcresult`.

The exact final signed iPhone build passed with zero build warnings or errors.
All 11 code and test file hashes and the strict signature check passed. The
connected iPhone 15 Pro was passcode locked, so physical T13 playback was not
run. The gap acceptance cases above use the simulator and generated books.

The final candidate also passed a fresh generated standard SwiftUI run, one
case with zero failures, skips, or runtime warnings. It exercised the alert,
Stay in listening mode, the explicit Reader recovery, playback from the
recovered sentence, and the larger-text relaunch. The earlier three-case run
additionally exercised the listening recovery and the needs-attention route.
See `Candidate5-Standard-UI.xcresult` and `Candidate2-Recovery-UI.xcresult`.

The independent review approved the final pending-write correction and verified
all 11 code and test fingerprints. The exact staged proposal and final approval
are retained in `LocalReports/T13-Recovery/FinalReview/`. Cleanup verified the
generated pair and both seed copies by size and SHA-256, then removed only
those generated inputs and the generated app record from the simulator
container. The simulator library went from one entry to zero and opened
normally afterward. The physical library was not modified during T13.
