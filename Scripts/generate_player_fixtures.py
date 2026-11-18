"""Generate original 60-second non-speech player fixtures with local ffmpeg."""
from pathlib import Path
import subprocess
import tempfile

DEST = Path(__file__).resolve().parents[1] / "BookSyncTests/Audio/Fixtures"


def generate() -> None:
    with tempfile.TemporaryDirectory(prefix="booksync-player-") as directory:
        metadata = Path(directory) / "chapters.ffmeta"
        chapters = ["Opening Tone", "Middle Tone", "Closing Tone"]
        metadata.write_text(";FFMETADATA1\n" + "".join(
            f"[CHAPTER]\nTIMEBASE=1/1000\nSTART={i*20000}\nEND={(i+1)*20000}\ntitle={name}\n"
            for i, name in enumerate(chapters)
        ), encoding="utf-8")
        for filename, codec in [("PlayerTimeline.mp3", "libmp3lame"), ("PlayerChapters.m4b", "aac")]:
            args = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "lavfi",
                    "-i", "sine=frequency=440:sample_rate=24000:duration=60"]
            if codec == "aac":
                args += ["-f", "ffmetadata", "-i", str(metadata), "-map_chapters", "1"]
            args += ["-map", "0:a", "-map_metadata:g", "-1", "-af",
                     "volume=0.1:enable='lt(mod(t,5),0.25)',volume=0:enable='gte(mod(t,5),0.25)'",
                     "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", codec, "-b:a", "32k"]
            subprocess.run(args + [str(DEST / filename)], check=True)


if __name__ == "__main__":
    generate()
