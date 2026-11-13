#!/usr/bin/env python3
"""Build an offline, ASR-independent listening workspace from public sources."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import shutil
import tempfile


def sample_tasks(duration, chapter_starts):
    if not isinstance(duration, (int, float)) or not math.isfinite(duration) or duration <= 0:
        raise ValueError("Invalid audio duration")
    if any(not isinstance(t, (int, float)) or not math.isfinite(t) or not 0 <= t < duration for t in chapter_starts):
        raise ValueError("Invalid chapter start")
    result, times = [], set()
    def add(identifier, split, time, boundary=False):
        time = round(time, 6)
        if time in times:
            return
        times.add(time)
        stratum = "chapterBoundary" if boundary else "beginning" if time <= duration * .15 else "end" if time >= duration * .85 else "middle"
        result.append({"id": identifier, "split": split, "stratum": stratum, "sampleTime": time})
    for i in range(12):
        add(f"development-{i + 1:03}", "development", duration * (i + .31) / 12)
    for i in range(64):
        add(f"heldOut-{i + 1:03}", "heldOut", duration * (i + .5) / 64)
    starts = sorted(set(t for t in chapter_starts if t > 0))
    for i, position in enumerate(sorted(set(j * len(starts) // 4 for j in range(4))) if starts else []):
        add(f"boundary-{i + 1}", "heldOut", min(duration - .001, starts[position] + 8), True)
    return result


def build_workspace(config_path, destination):
    config_path, destination = Path(config_path).resolve(), Path(destination).resolve()
    if destination.exists():
        raise ValueError("Destination already exists; preserve its drafts")
    config = json.loads(config_path.read_text())
    if config.get("schema") != 1 or not 1 <= len(config.get("pairs", [])) <= 3:
        raise ValueError("Unsupported public sample configuration")
    root, pairs, copies, identifiers = config_path.parent, [], [], set()
    def source(name):
        path = (root / name).resolve()
        if not path.is_relative_to(root) or not path.is_file():
            raise ValueError("Source path is outside the public sample directory or missing")
        return path
    def fingerprint(path):
        with path.open("rb") as stream:
            return hashlib.file_digest(stream, "sha256").hexdigest()
    for item in config["pairs"]:
        identifier = item["id"]
        if identifier not in {"alice", "oz", "pride"} or identifier in identifiers:
            raise ValueError("Only distinct selected public sample IDs are allowed")
        identifiers.add(identifier)
        audio, book, index_path = (source(item[key]) for key in ["audio", "book", "index"])
        if audio.suffix not in {".mp3", ".m4b"} or index_path.stat().st_size > 64 * 1024 * 1024:
            raise ValueError("Unsupported media or excessive source index")
        index = json.loads(index_path.read_text())
        signature = index.get("sourceIndexSignature")
        sentences = index.get("sentences", [])
        if index.get("schema") != 1 or index.get("sourceIndexVersion") != 1 or not isinstance(signature, str) or not 1 <= len(signature.encode()) <= 512:
            raise ValueError("Incompatible native source index")
        if not 1 <= len(sentences) <= 100_000 or len({s["id"] for s in sentences}) != len(sentences):
            raise ValueError("Missing or duplicate source sentences")
        for s in sentences:
            if not all(isinstance(s.get(k), str) and s[k] for k in ["id", "href", "text"]) or len(s["id"].encode()) > 512:
                raise ValueError("Malformed source sentence")
        audio_hash, book_hash = fingerprint(audio), fingerprint(book)
        if audio_hash != item["audioSHA256"] or book_hash != index["bookSHA256"]:
            raise ValueError("Public source fingerprint mismatch")
        audio_name, index_name = identifier + audio.suffix, identifier + ".index.json"
        tasks = sample_tasks(item["audioDuration"], item["chapterStarts"])
        pairs.append({"id": identifier, "title": item["title"], "audio": audio_name, "index": index_name,
                      "bookSHA256": book_hash, "audioSHA256": audio_hash, "sourceIndexVersion": 1,
                      "sourceIndexSignature": signature, "audioDuration": item["audioDuration"], "tasks": tasks})
        copies += [(audio, audio_name), (index_path, index_name)]
    dataset = {"schema": 1, "samplingVersion": "uniform64-development12-boundaries4-v1", "pairs": pairs}
    dataset["id"] = hashlib.sha256(json.dumps(dataset, sort_keys=True).encode()).hexdigest()
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent, prefix=".annotation-staging-") as temporary:
        staging = Path(temporary) / "workspace"
        staging.mkdir()
        for path, name in copies:
            shutil.copyfile(path, staging / name)
        for path in (Path(__file__).parent / "alignment-annotations").iterdir():
            if path.is_file() and path.suffix in {".html", ".css", ".mjs"}:
                shutil.copyfile(path, staging / path.name)
        (staging / "dataset.json").write_text(json.dumps(dataset, ensure_ascii=False, indent=2))
        staging.rename(destination)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("config", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    build_workspace(args.config, args.destination)
