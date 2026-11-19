# T17 accessibility, privacy, and offline use

## Local data and permissions

BookSync uses copied audio files as SpeechAnalyzer input. The normal preparation
path checks the installed English assets before opening an audio window. The
separate **Download English speech assets** action requests the model from
Apple. The download call receives the speech module and locale. EPUB bytes,
audio, transcripts, and progress remain in app-owned storage.

The app target declares no microphone or speech-recognition usage description.
The file transcription path uses `AVAudioFile` and has no microphone input
or authorization request. The playback target uses the `audio` background mode.
The owner observed no microphone prompt during offline preparation, reading,
or playback on the target iPhone.
The installed build's compiled property list was checked locally. See
`LocalReports/T17-PrivacyAccessibility/Signed-Info-Policy.json`.

Readium opens local files through `LocalPublicationResourceFactory`. The
publication loader bounds EPUB archive size, entry count, entry size, and
combined expansion. The HTML sanitizer strips publication scripts, frames, and
inline event handlers. Its content security policy confines subresources to the
local publication, Readium's virtual scheme, and allowed embedded images and
fonts. The navigator does not open external destinations. The generated
simulator test observed explicit WebKit policy violations for a remote image,
remote stylesheet, and inline script in the rendered EPUB. It also verified
the inline script did not run. See `Renderer-Privacy-Verified.xcresult` in
`LocalReports/T17-PrivacyAccessibility/`.

Readium's resolved logger has no active recipient by default. BookSync leaves
it unconfigured. The dependency pins and notices are in the app's lockfiles
and [platform decision](../decisions/platform.md). The local protection,
backup, and scratch rules are documented in [T15 pair deletion](pair-deletion.md).

## Offline and accessibility verification

The earlier engine-only airplane-mode trial transcribed a fresh 60-second MP3.
For the normal app check, the owner used **Start over** on the 12-minute public
Alice pair with Airplane Mode on and Wi-Fi off, then reported successful
preparation, reading, and playback while offline. After reconnection, the
public sample's record showed `readyWithGaps` with all three windows completed
and a new map generation. The first finalized window matched its checksum and
differed from the prior run's checkpoint. See `Offline-Alice-Summary.json`.
A separate test covers the missing-assets recovery state.
[T03 transcription benchmark](transcription-benchmark.md)

In a follow-up check, the owner saw the live highlight advance and reported
blinking within a spoken sentence with VoiceOver off. The owner reported that
it seemed to stop after restoring connectivity. The local Alice map has a
continuous span at the last saved audio position and contains gaps elsewhere in
the same chapter. The original blink has no recorded position. The owner also
reported that the reading window resized when the **Return to narration**
control appeared or disappeared.

The generated end-to-end reader test measured a 26.3-point shift in the
**Next** button when **Return to narration** appeared. The synchronized reader
now reserves that control's row and hides it from accessibility when it is
unavailable. A separate generated WebKit test observed the visible highlight
being deleted before the next sentence replaced it in the same chapter. The
renderer now replaces the CSS range in a single JavaScript call for that
transition. Unmapped playback times explicitly clear the range. Independent
review found a stale highlight during a retry after source validation failed.
The expanded test reproduced that failure after removing a target element.
The correction clears stale ranges on failed resolution before retrying.
The tests observe registry updates. The original within-sentence phone blink
had no recorded timestamp. See `Reader-Viewport-Red.xcresult`,
`Reader-Highlight-Red.xcresult`, and `Reader-Stale-Highlight-Red.xcresult`.

The first correction's full hosted simulator run passed 44 test functions
across 53 invocations, with one skip for an optional public audio anchor whose
input was absent. See `Reader-Correction-Hosted.xcresult`.
The corrected rendering and progress paths then passed all six targeted
simulator tests. They cover same-chapter replacement, stale ranges on failed
resolution, cancellation, cached views, confirmed gaps, and resource retries.
See `Reader-Highlight-Verified.xcresult`.

The independent follow-up reviewed all 16 staged paths at binary diff SHA-256
`46d4d26c9f3d078ccfda8fad5ef671caec986044d133a087706cba314afd0ab3` and found
no remaining material code issue. Strict code-signature verification passed
for the updated iPhone build, and CoreDevice installed it. Automatic launch
timed out. The owner was asked to open the updated app and check the reader's
viewport and complete the offline highlight and mode switch. The owner
confirmed the viewport and **Continue from this sentence** walkthrough on
this installed candidate. See
`Reader-Verified-Device-Install.json` and `Reader-Verified-Device-Launch.json`.

UI automation still found the invisible button in that candidate. The recorded
frame showed the reader paused with the button visually absent. The follow-up
uses hidden text to size the row and only creates the button while it is
needed. See `Reader-Viewport-Verified.xcresult` for the failing assertion.
The `Reader-Viewport-Placeholder.xcresult` rerun passed the viewport and
accessibility assertions, plus the generated switching and reopen flow.

In the offline switch follow-up, the owner reported a jump to a different
page after tapping **Read** near 1:25. The public Alice record retained exactly
85.2078 seconds and saved the source anchor for the trusted 80.58–85.74 second
span. That verifies the saved sentence and time. The visible transition still
needs verification. See `Offline-Read-Switch-Record.json`.

The compact-player regression measured a 52.7-point reduction in the reading
area immediately after tapping **Read**, while the target was being verified.
The progress message now appears over the reader without taking space from
the page. See `Compact-Read-Red.xcresult`.
`Compact-Read-Verified.xcresult` passed the generated UI flow. The page height
stayed within one point of the original both immediately after **Read** and
after switching settled. The same flow checks matched switching, gap recovery,
and reopening the reader at an accessibility text size. One simulator test ran
with zero failures or skips.

An independent review of the overlay candidate found no material issue in the
16 staged paths at binary diff SHA-256
`267bf6afbe678a49081ae242db7c9fa2888349c8f298b3d1736a6a9aff98d260`.
Strict signing verification passed. CoreDevice installed and opened this
version on the iPhone for the offline retest. See `Compact-Read-Device-Install.json`
and `Compact-Read-Device-Launch.json`.

The owner confirmed that the same sentence stayed visible after tapping
**Read** with Airplane Mode on and Wi-Fi off. The phone saved reading mode,
retained the exact paused position of 82.9406 seconds, and stored the matching
source anchor from the verified local map. The owner accepted the resulting
reading view. See `Offline-Read-Verified-Summary.json`.
The final spot check confirmed the switch outcome. The earlier within-sentence
blink was intermittent, so T18 includes another offline highlight spot check.

The Mac baseline passed five sanitizer test functions and the preparation
coordinator's retry-stage cases (`Source-Privacy-Baseline.log`). The separate
missing-assets test injects the error at the provider boundary and passed both
cases, including a paused job with its position retained
(`Missing-Assets-Verified.log`). Both logs are in the local report directory.
On macOS 27.2.1 the native English asset was supported and absent. In a
process-specific sandbox with outgoing network access denied, the production
`AppleTranscriptionProvider.prepareAssets(allowDownload: false)` returned
`modelNotInstalled`. The model status was unchanged. This check used the
Speech framework on the Mac. The iPhone trial used installed assets.
See `Mac-Native-Missing-Assets.log`.

The current accessibility baseline includes text size and theme persistence in
the reader and accessibility-sized layouts in the player. T14 recorded an
intermittent prepared-reader viewport restore failure at accessibility text
size. The generated prepared-reader switching and accessibility-size reopen
test passed on iPhone 18 Pro simulator (iOS 27.2, build 24B8117), with zero
skips or runtime warnings, both before the T17 changes and on the signed
candidate's source. The prior intermittent result remains recorded. See
`Prepared-Reader-Accessibility-Baseline.xcresult` and
`Prepared-Reader-Accessibility-Final.xcresult` in the local report directory.
[T14 device playback](device-playback.md)

## Native simulator audit

The first audit covered Library, Add Book, import review, Book Details,
Preparation, Reader, Contents, Appearance, and both Player layouts. It reported
small Expand and Collapse player targets and low contrast on Library metadata
and blue actions. In generated light-mode screenshots, the Library caption
foreground measured 3.44:1 against its white row and the reader's blue action
text measured 3.52:1. The open EPUB still showed a loading indicator in the
first Reader capture, so the follow-up test waits for a chapter heading.

The follow-up gives the player buttons an interactive area of at least 44 points,
uses a deeper action tint in light mode and a lighter one in dark mode, and
raises contrast on Library captions and book detail values. File rows can stack
their label and value when the available width is too small to show both on one
line. A spoken label/value pair gives each import filename context while
preserving the selected filename.

The first follow-up audit cleared the Player button hit-region flags and the
contrast flags for Library captions and Reader actions. It audited a loaded
EPUB chapter. The later screenshots measured 21:1 for the Library captions and
9.22:1 for the reader action text. The Apple audit also flags some disabled
controls and spoken labels that do not appear as visible text. The Player screenshot
shows the entire `0:00` time even though the audit flags its spoken name,
**Elapsed time**, as clipped. The UI test keeps the visual findings and screenshots
for inspection and checks accessible names, traits, and tap areas automatically.
See `Native-Accessibility-Control.xcresult` and
`Native-Accessibility-Candidate.xcresult` in the local report directory.

The final simulator run passed both UI tests on iOS 27.2 (24B8117) with no
failures, skips, or runtime warnings. The tests verified both filename rows
using their spoken label and value, checked accessible names and traits,
measured the Expand and Collapse player targets, and opened Preparation with
larger native type. The rendered large-text Preparation screen shows the
status, stage, elapsed time, and keep-awake control without clipping. The dark
compact Player's Play symbol measured 7.06:1 against its button background.
See `Native-Accessibility-Labels.xcresult` and its generated screenshots.
The matching hosted regression run passed 21 test functions across 27
invocations. It covered Library, Player, and the rendered EPUB privacy case
with zero failures, skips, or runtime warnings. See
`Hosted-Accessibility-Regression.xcresult`. The full Mac SwiftPM suite also
passed 261 test functions (`SwiftPM-All-Final.log`).

### Physical VoiceOver check

CoreDevice installed and opened the signed build on the iPhone 15 Pro
(iOS 27.2.1, 24B156). The owner reported that the requested VoiceOver
walkthrough worked on prepared Alice. The walkthrough covered swiping through
**Contents**, **Appearance**, and **Play**, then starting narration at a matched
passage and observing focus and announcements as highlighting advanced.
The app's explicit VoiceOver announcement is for the user's manual
**Continue from this sentence** action. The device result is an owner report.
See `Accessibility-Device-Install.json` and `Accessibility-Device-Launch.json`.

To run the generated audits, copy `BookSyncTests/Fixtures/EPUB/SourceMapping3.epub`
and `BookSyncTests/Audio/Fixtures/AudioPulses.mp3` into the simulator app's
Documents directory as `booksync-ui-fixture.epub` and `booksync-ui-fixture.mp3`.
Also copy `BookSyncTests/Audio/Fixtures/PlayerChapters.m4b` as
`booksync-ui-fixture.m4b` for the title-clear check added in T18A. Keep the
SourceMapping3 and PlayerChapters combination unimported so that the test opens
an editable review.
Run the `BookSyncSwipeTests` scheme on the simulator, selecting
`-only-testing:BookSyncUITests/AccessibilityTests`. The test opens the normal
screens. Its debug launch argument supplies the two generated files for import.
The generated import test checks the review UI starting with those files.
