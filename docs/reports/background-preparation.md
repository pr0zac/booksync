# T16 background preparation

## Foreground fallback on iPhone

The owner locked the iPhone 15 Pro (iOS 27.2.1, build 24B156) while BookSync
was transcribing the 720.072-second public Alice excerpt. After unlock, the
Preparation screen showed **Paused**,
**Transcribing**, and **300 of 720 seconds** processed. The record gave the
reason `background` and one completed window out of three. The saved first
window was finalized and its payload checksum was valid.

The owner tapped **Resume preparation** and confirmed completion. BookSync
saved all three windows and reported **Ready with gaps**. The first window
remained byte-for-byte identical across resume. Source references and saved
reading/listening progress also matched. The excerpt covers only part of the
EPUB, so the gaps are expected. Numeric evidence is in
`LocalReports/T16-BackgroundPreparation/foreground-lock-summary.json`.

The earlier physical-device checks cover Home-screen pause and recovery
following process termination. [T07 preparation recovery](t07-preparation-recovery.md)

## Continued processing investigation

Apple's continued processing task starts on a foreground user action and can
keep work running when the app backgrounds. It reports progress in a system
Live Activity. Expiration and cancellation require explicit handling. The
installed iPhoneOS 27.2 SDK also exposes an asynchronous submission method.
[Apple's long-running task guide](https://developer.apple.com/documentation/backgroundtasks/performing-long-running-tasks-on-ios-and-ipados)

The device probe uses a separate test library, the same production preparation
coordinator and speech engine, and the same public excerpt. It reports durable
window counts to iOS and records lifecycle state at analysis start and finish.
The signed debug probe installed and loaded the fixture on the iPhone 15 Pro.
On this device the scheduler did not list `.gpu` in `supportedResources`.
The probe requests the default resources to test the speech engine directly.
The diagnostic patch, signature fingerprints, and logs are in the same local
report directory.

### First lock trial

The system accepted the request and launched it immediately. In a fresh run,
the first audio window began analysis in the foreground and finalized with 58
segments while the app was in the background. The second window entered speech
analysis in the background. It finalized about 1.6 seconds after the app became
active again. The final window and the alignment completed in the foreground.
The owner saw `readyWithGaps` with three of three windows and the task reported
success. The measured elapsed time from submission to completion was 46.4
seconds. This trial establishes background activity at the speech engine
boundary. The second background interval lasted approximately 30 seconds, and
no window both entered and finished analysis entirely within it.

Evidence is in `continued-short-lock-summary.json` and
`instrumented-probe-lock-events.jsonl`.

### Longer lock trial

The owner reported **Task failed** on the Lock Screen after the longer trial.
On returning to BookSync, the regular book list appeared in place of the probe
screen. After USB reconnection, Xcode retrieved the event log and the matching
BookSync crash report. The second request entered the background 3.2 seconds
after submission. It was still on the first audio window at the time of the
crash, 40.9 seconds after submission. The stored job was `preparing` /
`transcribing` with no completed windows. The prior published map remained
present.

The crash was a Swift executor assertion in the probe's expiration callback.
`BackgroundTasks` invoked the callback on a worker dispatch queue. The probe
passed an ordinary closure created on the main actor to the SDK's Objective-C
block property. Swift inferred main-actor isolation and trapped on delivery,
before the callback could dispatch the pause. The correction marks the callback
`@Sendable` and keeps the actual pause on the main actor. The system invoked
expiration, but the crash log does not identify the system's reason for doing so.
[Swift 6 migration guide](https://www.swift.org/migration/documentation/swift-6-concurrency-migration-guide/incrementaladoption/)

A local Swift 6 control invoked an unannotated Objective-C block on a worker
queue and reproduced the signal 5 trap. Adding `@Sendable` let the callback
return to the main actor. The corrected diagnostic build was signed, installed,
and opened on the iPhone.

Evidence is in `instrumented-probe-long-lock-events.jsonl`,
`Long-Lock-Crash.ips`, `long-lock-record.json`, and the `Callback-*` logs. The
probe's closure bug was in the temporary test build.

### Corrected probe under uninterrupted lock

On a fresh run the corrected probe reached `readyWithGaps` and called the
system completion API while still backgrounded. The first window started in
the foreground. The second and third windows each started and finalized speech
analysis entirely in the background, with nonempty results. All three
checkpoints and the finished alignment were published before the phone was
unlocked. Completion took 74.0 seconds after submission and 71.1 seconds after
the app entered the background. The app did not become active until 8.8 seconds
after completion. The owner confirmed three of three windows.

This establishes that the target phone can complete one short preparation job
while locked, without requesting background GPU access. System lifetime varied
between trials. Evidence is in `continued-long-lock-summary.json` and
`expiration-correction-lock-events.jsonl`.

### Corrected expiration handler

The owner tapped **Stop** on the Lock Screen activity during the next fresh run.
iOS delivered the expiration callback in the background, 7.8 seconds after task
submission. The corrected probe drained the speech worker and recorded `paused`
/ `transcribing` with reason `systemExpiration` and zero of three windows. The
task signaled unsuccessful completion in the background about 0.2 seconds after
the callback. The owner saw the same paused state on return. The retained
alignment file matches its published checksum and byte count. Evidence is in
`cancellation-events.jsonl` and `cancellation-paused-record.json`.

The owner tapped **Resume preparation** and kept the probe in the foreground.
It completed all three windows, published a new alignment, and reached
`readyWithGaps` in 12.9 seconds. The sources and saved session matched the
paused record. This run restarted the unfinished first window. The normal
foreground recovery check above independently verified reuse of a finished
window. See `cancellation-recovery-summary.json`.

### V1 decision

BookSync keeps preparation in the foreground. The earlier trial expired before
its first checkpoint for an undetermined reason. The later successful run
establishes capability for a short job on this phone. Long-book completion while
locked remains unverified. The normal workflow preserves completed windows when
it pauses and resumes on an explicit action. The system probe stays outside the
app's normal build.

### Restoring the normal build

The normal build signed and verified successfully after this report. Its
compiled configuration declares `audio` for playback. Apple Configurator
installed it in place over USB, and its installed-app query confirmed the
BookSync bundle. Xcode's developer connection remained unavailable after the
install and was restored when the owner replugged the iPhone. The foreground
pause-and-resume path remains the verified option for preparation.

After the corrected probe's final device checks, CoreDevice installed the signed
normal build again and launched it without the probe argument. The receipt and
launch result are `Final-Normal-Install.json` and `Final-Normal-Launch.json`.
The Mac `PreparationCoordinatorTests` suite passed all 19 test functions.
See `Preparation-Coordinator-Mac.log` for the focused run.
