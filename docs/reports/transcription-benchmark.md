# T03 transcription benchmark record

Status: T03 measured acceptance passed, including offline processing. Independent
exact-change review is recorded in the owning task commit message. Alignment
feasibility remains a separate T04 gate.

Environment: owner's physical iPhone 15 Pro, iOS 27.2, Xcode 27.2 SDK. Measurements
are from local experiments on 2026-11-12. Private media, transcripts, fingerprints,
account details, and device identifiers are excluded. English assets were already
available locally; the installation step does not measure download speed.

## Results

| Experiment | Observed result | Evidence / limit |
| --- | --- | --- |
| Local capability | Engine available; equivalent `en_US`; mono 16 kHz | `T03-Capability.xcresult`; metadata only |
| Model availability | `installed`; installation step about 0.0036 seconds | `T03-InstallModelRetry.xcresult`, 2 passed; existing local assets |
| MP3 provider | 60.000 seconds; 8 final segments, 60 timed runs, 0 untimed characters; decode 0.084678 seconds, analysis 0.934949 seconds | `T03-ProviderEndpointVerified.xcresult` |
| M4B provider | 59.9789375 seconds; 8 final segments, 60 timed runs, 0 untimed characters; decode 0.021252 seconds, analysis 0.722365 seconds | Same corrected physical run |
| Native cancellation | Both checks passed | Cancel after actual finalized ASR output and after CAF bytes were written; no incomplete checkpoint or scratch survives |
| Eight-hour MP3 | All 96 windows completed, with a thermal pause after 76 and a successful owner-triggered resume | `T03-LongReport.json`; completed 28,800 source seconds |
| Completed-window processing | Decode 17.055841 seconds + analysis/finalization 586.293031 seconds = 603.348873 seconds | About 10 minutes 3 seconds; excludes canceled work, preparation overhead and cooling |
| Completed-work factor | 0.020950 seconds per source second | Sum of stored completed-window work / 28,800; **not** uninterrupted or end-to-end wall RTF |
| Resumed invocation | 121.593220 seconds; 6,000 newly processed source seconds; invocation RTF 0.020266 | Reused 76 prior windows, then stopped/reopened after 2 new windows; 78 reused by final pass |
| Host-observed elapsed | About 1,061.5 seconds (17 minutes 41 seconds), including cooling and interaction | Launch attempt to first report retrieval; includes up to a 10-second polling delay, not an exact app clock |
| Peak app resident memory | 219,660,288 bytes (209.48 MiB) | Process-lifetime high water mark; same app process spanned thermal pause/resume; excludes separate OS speech services |
| Maximum sampled PCM scratch | 19,844,096 bytes (18.92 MiB) | Actual CAF sampled during resumed windows; planner uses at most 310 decoded seconds here |
| Source / persistent artifacts | 115,200,224 / 11,330,072 logical bytes | About 109.86 / 10.81 MiB; artifacts include raw checkpoints and derived ownership |
| Thermal behavior | Safe pause at iOS serious/critical threshold; resumed sampler maximum `fair` | Initial exact maximum was not persisted; do not describe resumed maximum as the whole-session maximum |
| Battery / power | Resumed portion 90% to 90%, charging throughout that sample | Initial attempt's battery baseline was not persisted; charging and concurrent phone use prevent an energy-cost conclusion |
| Mac pure suites | 40 passed, 0 failed | `T03-FinalPure.log`: 8 publication, 23 core, 9 decoder tests |
| Native simulator | 41 passed, 0 failed, 6 intentionally skipped | `T03-FinalSimulator.xcresult`; physical/private experiments gated; updated gating compilation checked separately |
| Full physical suite | 47 passed, 0 failed, 0 skipped | `T03-FinalDevice.xcresult`; includes EPUB regressions, actual speech and cancellation |
| Cached app relaunch | 96 valid checkpoints restored; all 96 envelope checksums unchanged; 0 new audio seconds | `T03-CachedRestoreReport.json`, schema 2; 1.504700 seconds of cache/derivation work, no speech-throughput RTF |
| Offline after model install | Fresh 60-second MP3: 8 final segments, 60 timed runs, 0 untimed characters; 0.755141 seconds wall | `T03-OfflineReport.json`: 0 prior checkpoints, network path unsatisfied throughout; owner confirmed Airplane Mode and Wi-Fi off |
| Private-test cleanup | 1 safe capability probe passed; 5 private/model experiments skipped | `T03-DisabledDeviceExperiments.xcresult`; both opt-in flags disabled |

The first short-format run exposed a caller error. MP3 decodes to 60.012 seconds,
but AAC/M4B decodes to 59.9789375 seconds because of codec endpoint trimming.
Requesting 60 seconds from M4B correctly failed the decoder's out-of-file guard.
Short callers now use actual frame metadata, capped at 60 seconds; the corrected
physical run passed all three logical provider/cancellation tests. The guard remains.

The M4B sample is an AAC conversion of the same MP3 excerpt. It checks container
compatibility, not a separate book. The long file is an eight-hour subset of a
longer private audiobook, not preparation of that entire book. The device was
charging and in concurrent use; this was not an isolated thermal/energy study.
Thermal pausing was a recoverable resource event, not a crash or engine no-go.

## Output quality and recovery boundaries

The long run produced 6,134 raw final segments, 75,725 raw timing runs including
overlap, 70,749 derived owned runs, and 16 untimed characters. All 95 shared
boundaries were conservatively uncertain. Their merged gaps total 979.58 seconds
(3.40% of source duration). These gaps are explicit, with raw context preserved;
no precise timing is invented. This experiment establishes neither transcription
accuracy nor EPUB alignment. T04 must evaluate coverage, boundary policy and
sentence-start error against held-out ground truth.

The thermal resume reused 76 completed windows, produced the remaining 20, and
finished without a resource crash. It also exercised a store stop/reopen after
two new windows. The schema-1 measured run compared the first checkpoint's bytes;
immutability guards protected the other reused envelopes. A dedicated schema-2
cached relaunch now verifies every completed envelope's checksum before/after
reuse; all 96 envelopes were unchanged, all 96 windows were reused, and zero new audio
seconds were processed. This is restoration
of completed output, not forced termination during active analysis. Native active
cancellation and later T05/T09 recovery checks cover different failure boundaries.

## Reproduction

Use [README](../../README.md) build/test commands with destination identifiers set
locally. Result bundles, sample preparations and raw aggregate JSON remain in
ignored `LocalReports/`. Never add private sources or transcripts to Git. The
original sources are unchanged. Generated tone fixtures can be recreated with
`Scripts/generate_audio_fixtures.py` and local ffmpeg.

Stage authorized nominal 60-second samples in the app's cache as
`TranscriptionShort.mp3` / `TranscriptionShort.m4b`, and an at-least-28,800-second
sample as `TranscriptionLong.mp3`. The test-only Documents plan is schema version
1, with separate `installModel` and `runPrivateSamples` Boolean opt-ins. Missing,
malformed or false flags disable their corresponding experiments. Ordinary app
launch does not read samples or install models.

Launch the signed DEBUG lab explicitly:

```sh
xcrun devicectl device process launch \
  --device "$BOOKSYNC_CORE_DEVICE_ID" --terminate-existing \
  local.booksync.BookSync -- --transcription-lab --transcription-mode=long
```

Keep BookSync foreground. Pause/backgrounding/thermal interruption preserve
completed windows. Resume reuses the same source/provider/plan identity. Relaunch
with the same mode to inspect completed-cache restoration. Updated schema-2
reports verify every reused completed envelope's bytes, one bounded file at a time.
Full-preparation wall RTF is omitted when prior checkpoints exist. Cached-only
runs must not be interpreted as speech throughput.

For offline verification, finish model installation, launch the lab without an
automatic mode, enable Airplane Mode and disable Wi-Fi, return to BookSync, and
tap **Run fresh offline sample**. Wait for completion, then restore connectivity
to retrieve the report. Offline mode uses a fresh identity, requires an unsatisfied
network path and monitors for any available path throughout processing.

Documents holds `TranscriptionBenchmarkProgress.json` and aggregate
`TranscriptionBenchmark-<mode>.json` reports. Raw/owned transcripts and checkpoints
remain private in Application Support, excluded from backup. Retrieve aggregate
reports for review. Read [measurement definitions](../decisions/transcription.md)
before comparing factors or battery levels. Initial interrupted-attempt sampler
values were not retained; full-process peak memory and cumulative finalized-window
work survive through their respective kernel/checkpoint records.

Disable both private-test plan flags after experiments and verify the gated device
suite runs only its metadata capability probe. Offline acceptance passed as described above. Independent exact-change review is
recorded in the task commit message.
