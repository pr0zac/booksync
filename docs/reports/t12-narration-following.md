# T12 live narration following

T11 commit `7918584` is the baseline. The owner previously confirmed the matched
Alice Read and resume check at about 0:33.

[Implementation plan](../plans/2026-11-18-narration-following.md) uses the actual
AVPlayer time and the current saved map to apply an exact EPUB source highlight.
It reuses the T11 book session, the existing Readium renderer and the guarded
generated switching fixture. The recipient of every programmatic navigation is
only the Reader. The existing audio player remains authoritative during playback.

Verification measures exact visible DOM ranges on a generated map and includes a
listening spot check with prepared Alice. The corpus accuracy gate and background
controls have separate acceptance criteria.

## Initial baseline attempt

The focused simulator test reached the generated Reader, adopted listening
authority, and completed a seek to 33 seconds. Its first assertion expected a
paragraph, but the fixture map can select the preceding chapter heading. This
result is retained as an initial attempt and does not establish an exact-range
regression by itself. The follow-up checks the actual indexed range and compares
display with and without the narration connection. The original result is in
`LocalReports/T12-Following/Initial-Red.xcresult`.

## Corrected control and first native pass

The generated map selects the `h1#home` range with text “Homecoming.” The source
probe found that same range in the CSS registry. The exact-range assertion was
corrected to check the heading and its viewport geometry. With only the follower
connection temporarily disabled, the corrected test fails at that assertion
once the seek is confirmed. No skips or runtime warnings. The control was
restored before the native run. Its result is retained as `No-Display-Control`.

The first focused native run passed five functions on iPhone 18 Pro simulator,
iOS 27.2 build 24B8117, without skips, failures or runtime warnings. It covers
confirmed exact highlighting, playback crossing a gap at several rates, browse
and Return, Continue from a selection, unresolved seek and hidden Reader, and
same-chapter exact ranges with approved continuity. This is simulator evidence
before final source freeze and independent review.

The known generated 32-second map boundary produced these first observed exact
DOM ranges. Approximate wall delay is `(first observed original-media time −
32) / rate`. The probe polls about every 30 ms plus the JavaScript round trip.

| Rate | First observed media time | Estimated wall delay |
| --- | ---: | ---: |
| 1× | 32.250558 s | 251 ms |
| 1.5× | 32.363383 s | 242 ms |
| 2× | 32.494476 s | 247 ms |

These are three simulator observations on an artificial map, with no paint-frame
measurement or corpus accuracy claim. The exact bundle and extracted measurements
are in `LocalReports/T12-Following/`.

## First frozen candidate and independent review

The first 10-file review patch SHA-256 was
`46ec70e8284f5cebdf8a86d54b85220fb22cd61a3ad82aa1cd775e3ca6f238c7`.
All seven code, configuration, and test file hashes match the signed build.
Xcode compiled with zero warnings or errors and strict code signature validation
passed. This version was held before install. Its final simulator hosted tests
passed 33 functions across 38 invocations, with zero failures, skips or warnings.
The extended SwiftUI switching test passed 1/1. It browsed to a different chapter
through Contents and used Return to narration. Two settled rendered frames showed
the expected generated chapter with the same paused time. The attached generated
screenshot shows the exact highlighted range and compact controls.

The independent reviewer reproduced the full patch and fingerprints. Review
found a native ordering defect despite the passing settled-browse cases.
Readium rejects page and chapter requests while an earlier jump is in flight.
Canceling a Swift task alone does not drain the native request. A simultaneous
external Next or Contents input can be rejected, and a Return can fail when it
attempts a jump before prior movement settles. The renderer also treated a false
native submission as issued, so it would not retry during that render. The
correction adds bounded drain and retry at these existing boundaries, with
separate verification. No accuracy or iPhone acceptance follows from candidate 1.

All three generated ordering checks reproduced C1 behavior after successful
Reader and native player setup. An explicit Contents command lost its pending
intent during a held follower jump, a false resource submission never displayed
the trusted heading, and Return cleared an already accepted Contents command.
The uncorrected results are retained in `Ordering-Red.xcresult`, with no skips
or runtime warnings. The correction does not change media, timing or alignment.

## Bounded navigation correction and phone evidence

Candidate 2 drains canceled follower work before page, Contents, link, and
layout requests. Return waits for accepted reading movement, then resamples the
player. Rejected native resource submissions retry while current and before the
render deadline. A paused failed render leaves Return available. The native
platform call already in progress can finish after a cancellation. The app
bounds its own waiting and retry policy.

The independent review matched the exact 11-file correction and eight signed
code/configuration hashes. It confirmed the three earlier ordering fixes.
The focused simulator run passed five functions including all three previously
failing cases. The review raised one remaining ordering issue. Continue from a
selection needs to check the exact selection and viewport after the old follower
operation settles, before saving the reading position.

The signed candidate 2 ran the full affected `ProgressCoordinatorTests` on
iPhone 15 Pro, iOS 27.2.1 build 24B156. It passed 23 functions across 26 cases in
101.8 seconds with zero failures, skips or runtime warnings. Strict signature
verification and all eight changed code/configuration hashes passed. The known
synthetic 32-second boundary was first observed at roughly 119, 221 and 225 ms
estimated wall time for 1×, 1.5× and 2×. These are three DOM/AVPlayer probes with
sampling overhead. Full paint timing and audio correspondence remain separate.
No final owner check was made on this candidate. Evidence is under
`LocalReports/T12-Following/Phone-Candidate2/`.

## Final selection correction and regression checks

The generated selection test held a previously issued native narration jump after
the original text and source had been resolved. Candidate 2 prematurely saved the
selection and stopped playback before the jump settled. The failing runtime
control is retained as `Selection-Red.xcresult`.

Candidate 3 captures the original exact source, native DOM selection boundaries,
viewport, and navigation request before waiting for the issued movement. Continue
commits only if those details still agree after the wait. A displaced selection
leaves playback and the reading bookmark in place. A fresh selection after the
movement settles saves normally.

The independent follow-up passed specification and code review, matched all
13 files and nine code/configuration SHA-256 fingerprints for the frozen
candidate, and confirmed the correction at the existing shared writer.
The signed build passed strict verification with no build warnings or errors.
Four focused native cases passed on both the iPhone 18 Pro simulator and the
physical iPhone 15 Pro. The phone run used the exact signed binary and took
26.3 seconds, with zero failures, skips, or runtime warnings. Evidence is in
`Candidate3-Selection.xcresult` and `Phone-Candidate3/Selection-Hosted.xcresult`.

The candidate 2 repeat of the opt-in SwiftUI test stopped at first-use setup
while reusing its generated record. It never reached Return to narration.
The final candidate 3 SwiftUI run used a fresh guarded generated pair and
passed, 1/1 with zero failures, skips, or runtime warnings. It exercised the
actual Return button and confirmed that two settled rendered frames agreed
on the expected passage with unchanged paused audio time. It also passed the
existing adoption, mode switch, gap, and large-text relaunch checks.
See `Candidate3-Switch-UI.xcresult`.

The physical library's three book-folder IDs match the pre-test inventory by
count and digest. The stable library check did not copy records or media.
The simulator cleanup checked all four generated source files by size and
SHA-256, moved only the generated record and its two generated Documents inputs
out of the container, and relaunched the app normally. Its book count went
from one to zero. The recorded inventory and simulator cleanup are under
`LocalReports/T12-Following/`.

## Prepared Alice acceptance

After the final signed device tests, normal BookSync launched successfully on the
same iPhone 15 Pro. The owner played the previously prepared Alice with the
Reader visible, browsed, and tried Return to narration. They confirmed that
highlighting and Return worked correctly. This is a real narration spot check.
The synthetic boundary probes provide the timings above. The spot check does
not produce per-sentence onset measurements for the book.

The final staged patch and exact independent approval are retained with the
build and test results under `LocalReports/T12-Following/`.
