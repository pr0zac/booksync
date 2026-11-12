# Original decoder fixtures

`AudioPulses.mp3` and `AudioPulses.m4b` contain four seconds of original generated
stereo audio at 44,100 Hz: silence, a left-channel 440 Hz pulse from 1.0 to 1.2
seconds, silence, a right-channel 880 Hz pulse from 2.0 to 2.2 seconds, then
silence. They contain no speech or
private media and may be redistributed with this project.

Regenerate with `python3 Scripts/generate_audio_fixtures.py` and local ffmpeg.
Lossy encoder versions can change bytes; tests check decoded timing and signal.
