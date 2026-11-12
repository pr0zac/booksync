# T03 local timed transcription

Status: T03 measured acceptance passed. Local MP3/M4B transcription, active
cancellation, an eight-hour interrupted/resumed run, completed-cache restoration,
and a fresh Airplane Mode sample passed on the owner's iPhone 15 Pro / iOS 27.2.
See [the benchmark record](../reports/transcription-benchmark.md) for measurements,
limits and independent review tracking. T04 must still establish alignment quality.

## Provider and file contract

Use Apple's `SpeechAnalyzer` / `SpeechTranscriber` with the equivalent English
`en_US` locale and `.audioTimeRange` attributes. Availability and installed assets
are checked at runtime. Installing the model is an explicit operation that may
contact Apple; transcribing a file does not upload it to a speech service. This
path uses neither recording APIs nor the legacy `SFSpeechRecognizer` permission
flow. The installed SDK is the compile-time authority; the physical experiment
requested neither microphone access nor legacy speech authorization.

`TimedTranscriptionProvider` accepts one source URL and `TranscriptionWindow` and
returns `WindowTranscript`. A window owns a half-open five-minute source interval
and decodes five seconds of context on either side, clamped to the file. Planning
and decoding reject requests above 600 decoded seconds. Original audio times are
finite, validated `AudioTimeRange` values, also validated when decoded from JSON.

`BookSyncAudio` reads at most 4096 input/output frames per conversion step and
writes one bounded mono 16 kHz Float32 CAF. Stereo downmixing includes both
channels. Normal converter priming compensates latency. Source frame seeks are
quantized explicitly; the provider adds the actual source origin to every segment
and attributed timing run. Reads stop at window/file bounds, drain the converter,
and verify source consumption and output length before success. Writers close
before analysis reopens the file. CAF scratch is excluded from backup and removed
on success, failure, and cancellation. Whole-book decoded PCM is never allocated.

Collect finalized speech results concurrently with analysis. Finalize through the
last sample returned by the analyzer before publishing a checkpoint. A nonempty
PCM file with no consumed sample is an error. Keep the model's original text,
segment ranges, and complete attributed timing runs; a run can contain several
words. Missing timings remain counted as untimed characters rather than gaining
invented word timestamps. Empty recognized output is not evidence that the audio
was silent or that the transcript covers the book.

The provider runs on its own actor and propagates task cancellation into decoding.
An explicit cancellation relay interrupts active analyzer work, waits for cleanup,
and prevents incomplete output from becoming a completed checkpoint. It rejects
serious/critical thermal pressure before work and monitors it during analysis;
thermal interruption preserves completed windows and requires a later resume.

## Checkpoints and overlap ownership

A source SHA-256 fingerprint, provider/configuration/OS signature, and exact window
plan determine the experiment identity. Apple's asset revision is not exposed by
the selected API; this remains a cache-version limitation to revisit in T05.

Each finalized window is one atomic JSON envelope containing schema, identity,
index, payload, and payload checksum. Validate input bounds, timings, global run
ordering, and identity when reading. Reopening reuses valid completed windows
without changing their bytes. Corruption is rejected; the benchmark selectively
quarantines damaged envelopes and regenerates those windows. Incompatible
identities and valid completed results are never silently overwritten. Raw
transcripts and quarantine files remain private app artifacts excluded from backup.
T05 will generalize storage ownership, migration, and cleanup for actual library pairs.

Raw context results are immutable. `TranscriptStitcher` produces independently
versioned ownership decisions. An agreed boundary requires at least six matching
complete runs throughout the shared context, start/end differences no greater
than 0.1 seconds, and at least two runs on each side of a consistent cut. Any
crossing-edge unit, changed timing segmentation, untimed context, text disagreement,
or inconsistent ordering prevents an agreed cut. No word timestamps are inferred.

Uncertain context becomes an explicit gap, expanded transitively to include every
complete unit/untimed segment removed by ownership filtering. Repeated phrases do
not establish a cut by themselves. Empty recognized context is labeled
`noTimedContext`, with no claim of silence or coverage. Derived owned-run files
preserve raw timestamps and are rebuilt from adjacent raw windows without loading
the entire book transcript. Uncertainty seconds use the union of gaps. These
conservative gaps may reduce coverage substantially; T04 must measure alignment
quality before accepting this policy for the product.

## Foreground experiment and measurement

The DEBUG build has a command-line-selected transcription lab. Ordinary launch
still shows the library. It reads only explicitly staged app-cache sample paths,
shows aggregate progress, and writes private checkpoint/metrics files. Preparation
runs in the foreground; backgrounding or Pause cancels current work. The display
stays awake only during active foreground work and returns to normal afterward.
No background audio workaround or global Auto-Lock setting change is used.

The long mode prepares an eight-hour MP3 subset in 96 ownership windows. Within
one invocation it stops after two newly processed windows, reopens the store,
resumes, and verifies all completed envelope checksums one file at a time. The
measured schema-1 run compared only its first checkpoint; current schema-2 reports
record the full verified prefix count. This checks durable stop/reopen;
a separate completed-cache process relaunch also passed, restoring all 96
envelopes unchanged. Forced termination during active analysis remains untested;
completed-cache restoration does not establish that distinct failure boundary.

Reports distinguish newly processed audio and invocation wall time from cumulative
stored decode/analysis time. Full-preparation real-time factor is emitted only
when no checkpoints existed at invocation start. Wall timing covers window work
and derived ownership generation, excluding source import, fingerprinting, and
model preparation. Raw segment/run counts include overlap; owned counts are
reported separately. Peak resident memory is the kernel's process-lifetime high
water mark, in bytes, including the debug app but excluding separate OS speech
services. Scratch size is sampled from actual CAF files at provider stages.
Persistent/source disk sizes are logical file bytes. Battery level, charging
state, and maximum thermal state are sampled; charging can hide energy cost.

Offline mode always uses a fresh checkpoint identity. It requires an unsatisfied
network path and monitors for any available path throughout the run. The owner
must also enable Airplane Mode and switch Wi-Fi off. This check follows model
installation; it must perform real analysis rather than merely reuse online output.

## Verification and remaining acceptance

Synthetic tests cover MP3/M4B channel-specific pulses, silence, seeks, resampling,
EOF/tails, truncation, resource caps, validated time decoding, checkpoint corruption
and repair, immutable stop/resume, cancellation, sentence runs crossing ownership
boundaries, repeated phrases, changed run segmentation, timing disagreements,
transitive uncertainty, and gap unions. Native-only tests also target cancellation
while CAF bytes are being written and after the engine emits its first finalized
result. The latter test does not assert the analyzer's exact internal call state
at cancellation. Mac verification passed 40 logical tests; the native simulator
suite passed 41 with six gated physical/private experiments skipped. Independent
interim review cleared the material implementation findings; final exact-change
review remains required before committing.

The measured phone suite passed all 47 tests with no skips. Corrected MP3/M4B
short checks, cancellation, eight-hour completion after a thermal pause, cached
relaunch with 96 unchanged envelopes, and fresh offline analysis all passed.
Private/model test flags were then disabled: only the safe capability probe ran,
with five private experiments skipped. The benchmark report distinguishes
completed-window work, resumed wall time, full-process peak memory, initial
sampler limitations, and 3.40% explicit boundary gaps. The final exact-change
review outcome is recorded in the T03 commit message; no alignment go decision
is implied.

References: Apple's [SpeechAnalyzer](https://developer.apple.com/documentation/speech/speechanalyzer),
[AssetInventory](https://developer.apple.com/documentation/speech/assetinventory),
[cancellation method](https://developer.apple.com/documentation/speech/speechanalyzer/cancelandfinishnow()),
and [speech permission discussion](https://developer.apple.com/documentation/speech/asking-permission-to-use-speech-recognition).
