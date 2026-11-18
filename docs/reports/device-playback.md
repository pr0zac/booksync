# T14 device playback

In the T13 baseline (`a836b45`), the signed app's compiled property list
lacked a background audio mode. BookSync paused playback when either the
Reader or Player left the foreground.

T14 keeps the existing audible AVPlayer session active while the phone is
locked or another app is visible. System commands use the same transport
methods and confirmed original-media time as the in-app player.

Xcode 27.2 build 27B52 and the installed iPhoneOS SDK headers expose the
MediaPlayer commands and elapsed time, rate, and duration metadata. The
compiled app declares `audio` as its single background mode for user playback.
[Apple media playback setup](https://developer.apple.com/documentation/avfoundation/configuring-your-app-for-media-playback).

Lock Screen and headset actions use the system remote command center. The
physical results below cover locked playback, external controls, and the
Reader position on return.
[Apple remote control events](https://developer.apple.com/documentation/mediaplayer/handling-external-player-events-notifications).

Audio interruptions and removal of the active output should pause at the
actual position. Playback resumes after an explicit Play command.
[Apple audio interruptions](https://developer.apple.com/documentation/avfaudio/handling-audio-interruptions)
· [Apple audio route changes](https://developer.apple.com/documentation/avfaudio/responding-to-audio-route-changes).

## Foreground-only control

A generated chaptered M4B played in BookSync on iPhone 18 Pro simulator,
iOS 27.2 build 24B8117. The opt-in UI test pressed Home, verified the app
was running in the background, waited, and reopened the player. Original
media time advanced zero seconds where the regression requires at least
seven. The baseline produced one expected failure, zero skips and zero
runtime warnings. See `LocalReports/T14-Playback/Background-Pause-Control.xcresult`.

## First candidate

The opt-in generated M4B UI test passed on the same simulator. It verified
that confirmed media time advances after Home, returns to the existing
player, and retains the paused position after reopening. The affected
hosted suites passed 63 functions across 79 invocations, with zero failures
or runtime warnings. The existing opt-in public Alice page-turn check was
skipped. See `Candidate1-Background-UI.xcresult` and
`Candidate1-Affected-Hosted.xcresult`.

The signed iPhone build passed strict verification, with zero warnings or
errors. The 11 source, configuration, and test fingerprints match the
snapshot that was independently reviewed. The compiled Info.plist declares
exactly one background mode, `audio`. This candidate remained on the Mac.

Review identified a scene-loss write that could conflict with an accepted
nearby Reading recovery, missing route-removal observation before the first
prepared listening seek acquires audio, and Play requests issued during an
unconfirmed seek. The next verification pass reproduced each finding and verified its correction.

## Review correction

The hosted controls reproduced all three findings in the first implementation.
A held nearby-Read write was followed by an older scene-loss save. A simulated
headphone removal during the first prepared seek left Play armed. Remote Play
and Toggle returned success during a held seek. All three tests failed on
that source, with zero skips or runtime warnings. See
`Review-Control.xcresult`.

The correction saves active confirmed playback when leaving the foreground,
observes route and system events while playback is active or pending, and
validates remote commands against current playback and ownership. The three
targeted simulator checks passed with zero failures, skips or runtime
warnings. The route notification uses a test signal. The later physical check used actual headphones. See `Candidate2-Review-Hosted.xcresult`.

The corrected iPhone build passed strict signature verification and the
compiled property list check, with zero build warnings or errors. All 12
source, project, and test file fingerprints match the signed snapshot.
The physical iPhone was reachable and passcode locked at this point. The build
remained on the Mac.

## Final command ordering

An admitted remote command carries the current Now Playing owner and command
generation through delivery. If an interruption or output removal pauses
playback, the app invalidates commands admitted through the end of the
synchronous pause, then accepts a fresh explicit Play. The generated control
reproduced delayed Play delivery and a Toggle admitted from the synchronous
native pause callback. The final five targeted native cases passed with zero
failures, skips or runtime warnings. The earlier six-case run also confirmed
Reader highlighting catches up at the current time after hidden playback.
See `Queued-Transport-Control.xcresult`, `Synchronous-Pause-Control.xcresult`,
`Candidate3-Playback-Hosted.xcresult`, and
`Candidate4-Safety-Hosted.xcresult`.

Both generated Player UI methods passed together after calibrating the test
gesture while retaining the native elapsed-time assertions. The combined run
failed at the prepared Reader's final accessibility-size mapped viewport
check after passing its ordinary transport and switching steps. That result
is retained as `Candidate3-Combined-UI.xcresult`. The isolated C4 attempt
stopped at first-use adoption before any playback. It is recorded separately
as `Candidate4-Isolated-Prepared-UI.xcresult`.

An archive of the T13 baseline `a836b45`, using the same current UI test
bytes and single guarded prepared record, reproduced the final accessibility
failure at the same assertion. Both late failures retained paused audio at
0:35 and showed the synchronization-unavailable alert. The baseline runs
without T14 background mode and is retained as
`T13-Baseline-Isolated-Prepared-UI.xcresult`. This is a known intermittent
prepared-reader restore check. The normal generated matching, playback and
transport checks preceding it completed in both of those runs.

The independent review verified all 13 exact final source, project and test
fingerprints and cleared the command-ordering correction. The corresponding
iPhone build passed strict signature validation and declares only `audio` in
its compiled background modes. It built with zero warnings or errors. The
reviewed build was installed and launched on the unlocked iPhone via
CoreDevice. The executable hash and strict signature matched before installation.
The physical playback results are recorded below.

The three generated simulator pairs and five generated seed documents were
retired after their recorded checksums were validated. The remaining isolated
pair went from one entry to zero at final cleanup. The exact current T14
simulator build was restored after the baseline comparison and launched
normally with an empty test library. See `Simulator-cleanup.json`.

## Physical iPhone playback

The owner tested prepared Alice on iPhone 15 Pro, iOS 27.2.1 (24B156).
Narration continued through screen lock. The Lock Screen displayed the book
title, and pause, resume and skip forward worked. On unlock, the Reader caught
up to the current sentence.

The owner confirmed that headphone removal paused playback and reconnecting
left it paused. The owner also confirmed that playback remained paused after
dismissing a system interruption, until they tapped Play. The confirmation
did not identify the accessory route or the source of the interruption, so
Bluetooth and wired coverage are not independently established.
