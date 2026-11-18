# Original decoder fixtures

`AudioPulses.mp3` and `AudioPulses.m4b` contain four seconds of original generated
stereo audio at 44,100 Hz: silence, a left-channel 440 Hz pulse from 1.0 to 1.2
seconds, silence, a right-channel 880 Hz pulse from 2.0 to 2.2 seconds, then
silence. They contain no speech or
private media and may be redistributed with this project.

Regenerate with `python3 Scripts/generate_audio_fixtures.py` and local ffmpeg.
Lossy encoder versions can change bytes; tests check decoded timing and signal.

## Player fixtures

`PlayerTimeline.mp3` and `PlayerChapters.m4b` contain 60 seconds of original
24 kHz mono audio with a quiet 440 Hz tone for the first quarter-second of
every five seconds. The MP3 has no chapters. The M4B includes Opening Tone at
0 seconds, Middle Tone at 20 seconds and Closing Tone at 40 seconds. Both may
be redistributed with this project.

Regenerate with `python3 Scripts/generate_player_fixtures.py`. FFmpeg 9.0.2
produced the following SHA-256 digests.

| File | SHA-256 |
| --- | --- |
| PlayerTimeline.mp3 | 0e6f6e4fdd488937c72c916854b282e8c87287397fd5e02581f4525e02a6fd3e |
| PlayerChapters.m4b | f5caa535366b0fa47a8ec0b02ce678299b7549976243948847735a4046b91ce4 |
