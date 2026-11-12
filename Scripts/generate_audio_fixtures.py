"""Original stereo tones/silence for decoder tests. Requires local ffmpeg."""
import math
from pathlib import Path
import struct
import subprocess
import tempfile
import wave

DESTINATION = Path(__file__).resolve().parents[1] / "BookSyncTests/Audio/Fixtures"


def generate() -> None:
    DESTINATION.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="booksync-tones-") as temporary:
        source = Path(temporary) / "tones.wav"
        samples = bytearray()
        for frame in range(44_100 * 4):
            time = frame / 44_100
            frequency = 440 if 1 <= time < 1.2 else 880 if 2 <= time < 2.2 else 0
            sample = round(12_000 * math.sin(2 * math.pi * frequency * time)) if frequency else 0
            samples.extend(struct.pack("<hh", sample if time < 2 else 0, sample if time >= 2 else 0))
        with wave.open(str(source), "wb") as output:
            output.setnchannels(2)
            output.setsampwidth(2)
            output.setframerate(44_100)
            output.writeframes(samples)
        for extension, codec in [("mp3", "libmp3lame"), ("m4b", "aac")]:
            command = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(source),
                       "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                       "-c:a", codec, "-b:a", "64k"]
            if extension == "m4b":
                command += ["-movflags", "+faststart"]
            command += [str(DESTINATION / f"AudioPulses.{extension}")]
            subprocess.run(command, check=True)


if __name__ == "__main__":
    generate()
