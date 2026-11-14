"""Build source-v2 indexes and immutable annotation views, entirely offline.

The ZIP reader supplies original EPUB resources to BookSyncSourceIndexLab. That
native tool verifies actual DOM provenance and exact Swift v1 identity bytes;
the checks here additionally require a complete ordered old/new bijection.
This tool never assigns a sentence or timestamp using an alignment prediction.
"""
import argparse
import copy
import hashlib
import json
import shutil
import subprocess
import urllib.parse
import zipfile
from pathlib import Path, PurePosixPath


def require(condition):
    if not condition:
        raise ValueError("Incompatible source or annotation artifact")


def digest(path):
    value = hashlib.sha256()
    with Path(path).open("rb") as stream:
        while chunk := stream.read(1024 * 1024):
            value.update(chunk)
    return value.hexdigest()


def load(path, limit=128 * 1024 * 1024):
    require(Path(path).stat().st_size <= limit)
    return json.loads(Path(path).read_bytes())


def write_new(path, value):
    with Path(path).open("x", encoding="utf-8") as stream:
        json.dump(value, stream, ensure_ascii=False, sort_keys=True, indent=2)
        stream.write("\n")


def run_frozen_tool(native_tool, output, arguments):
    """A concurrent rebuild must not change which executable a proof names."""
    expected = digest(native_tool)
    retained = output / "native-tool"
    require(not retained.exists())
    shutil.copy2(native_tool, retained)
    retained.chmod(0o555)
    require(digest(native_tool) == expected == digest(retained))
    subprocess.run([str(retained.resolve()), *arguments], check=True)
    require(digest(native_tool) == expected == digest(retained))
    return expected


def prove_bijection(old, new):
    """Structural half of the proof; publication also requires fresh native proof."""
    require(old["schema"] == 1 and old["sourceIndexVersion"] == 1)
    require(new["schema"] == 2 and new["sourceIndexVersion"] == 2)
    require(new["sourceIndexSignature"].startswith("html-index-2|"))
    require(old["bookSHA256"] == new["bookSHA256"])
    before, after = old["sentences"], new["sentences"]
    ids = [s["id"] for s in before]
    require(bool(ids) and len(ids) == len(set(ids)))
    require(ids == [s["id"] for s in after])  # includes count, bijection AND reading order
    changed = letters = 0
    for a, b in zip(before, after):
        require(a["href"] == b["href"] and b["identityAnchor"]["version"] == 1)
        require(hashlib.sha256(a["text"].encode()).hexdigest() == b["identityAnchor"]["textSHA256"])
        encoded = b["text"].encode("utf-16-le")
        contributions = b["imageLetters"]
        offsets = [c["utf16Offset"] for c in contributions]
        require(offsets == sorted(set(offsets)))
        prefix = ""
        for c in contributions:
            character, offset = c["character"], c["utf16Offset"]
            require(type(offset) is int and offset >= 0 and len(character) == 1 and character.isascii() and character.isalpha())
            require(encoded[offset * 2:(offset + 1) * 2] == character.encode("utf-16-le"))
            prefix += character.lower()
        for offset in reversed(offsets):
            encoded = encoded[:offset * 2] + encoded[(offset + 1) * 2:]
        require(encoded.decode("utf-16-le").strip() == a["text"])
        require(bool(a["words"]) and len(a["words"]) == len(b["words"]))
        require(b["words"] == ([prefix + a["words"][0]] + a["words"][1:] if contributions else a["words"]))
        changed += bool(contributions)
        letters += len(contributions)
    return {"sentences": len(ids), "changedSentences": changed, "imageLetters": letters}


def label_view(labels, old, new):
    require(labels["schema"] == 2 and labels["sourceIndexVersion"] == 1)
    require(labels["method"] in ("humanListening", "synthetic"))
    require(labels["annotationProtocol"] == ("fixed-moment-v2" if labels["method"] == "humanListening" else "synthetic"))
    require(labels["bookSHA256"] == old["bookSHA256"] == new["bookSHA256"])
    require(labels["sourceIndexSignature"] == old["sourceIndexSignature"])
    ids = {s["id"] for s in old["sentences"]}
    require(all(a.get("sentenceID") is None or a["sentenceID"] in ids for a in labels["anchors"]))
    view = copy.deepcopy(labels)
    view.update(sourceIndexVersion=2, sourceIndexSignature=new["sourceIndexSignature"])
    return view


def resource_job(epub, old):
    require(epub.stat().st_size <= 64 * 1024 * 1024 and digest(epub) == old["bookSHA256"])
    with zipfile.ZipFile(epub) as archive:
        entries = archive.infolist()
        require(len(entries) <= 10_000 and sum(e.file_size for e in entries) <= 256 * 1024 * 1024)
        names = [e.filename for e in entries]
        require(len(names) == len(set(names)))
        for name in names:
            decoded = urllib.parse.unquote(name)
            require(not decoded.startswith("/") and "\\" not in decoded and ".." not in PurePosixPath(decoded).parts)
        resources = []
        for href in dict.fromkeys(s["href"] for s in old["sentences"]):
            parts = urllib.parse.urlsplit(href)
            require(not parts.scheme and not parts.netloc and not parts.query and not parts.fragment)
            name = urllib.parse.unquote(parts.path)
            require(name in names)
            info = archive.getinfo(name)
            require(info.file_size <= 4 * 1024 * 1024 and not info.flag_bits & 1)
            with archive.open(info) as stream:
                data = stream.read(4 * 1024 * 1024 + 1)
            require(len(data) <= 4 * 1024 * 1024)
            resources.append({"href": href, "html": data.decode("utf-8")})
    return {"book": str(epub.resolve()), "bookSHA256": old["bookSHA256"], "resources": resources}


def prepare(epub, old_path, native_tool, output, labels):
    wrapper_sha = digest(Path(__file__))
    inputs = [epub, old_path, *labels]
    original_hashes = {str(p.resolve()): digest(p) for p in inputs}
    old = load(old_path)
    job = resource_job(epub, old)
    output.mkdir(parents=True, exist_ok=False)
    job_path, new_path, proof_path = [output / name for name in ("resource-job.json", "index-v2.json", "native-proof.json")]
    write_new(job_path, job)
    tool_sha = run_frozen_tool(native_tool, output, ["index", str(job_path.resolve()), str(new_path.resolve()), str(proof_path.resolve())])
    new, proof = load(new_path), load(proof_path)
    require(proof["schema"] == 1 and proof["identityVersion"] == 1 and proof["bookSHA256"] == old["bookSHA256"])
    require(proof["jobSHA256"] == digest(job_path) and proof["indexSHA256"] == digest(new_path))
    summary = prove_bijection(old, new)
    views, pending = [], {}
    for path in labels:
        raw = load(path, 8 * 1024 * 1024)
        view = label_view(raw, old, new)
        name = path.stem + "-" + digest(path)[:12] + ".source-v2.json"
        destination = output / name
        require(name not in pending or pending[name] == view)
        pending[name] = view
        # Every annotation/history field is retained; only these two headers differ.
        restored = dict(view, sourceIndexVersion=raw["sourceIndexVersion"], sourceIndexSignature=raw["sourceIndexSignature"])
        require(restored == raw)
        views.append({"original": str(path.resolve()), "originalSHA256": digest(path), "view": name,
                      "anchors": len(raw["anchors"]), "main": sum(a["role"] == "mainNarration" for a in raw["anchors"])})
    require(all(digest(Path(p)) == sha for p, sha in original_hashes.items()))
    require(digest(Path(__file__)) == wrapper_sha)
    # No view is written until every annotation/history input has passed.
    for name, view in pending.items():
        write_new(output / name, view)
    for item in views:
        item["viewSHA256"] = digest(output / item["view"])
    write_new(output / "manifest.json", {"schema": 1, "observation": "Source-only compatibility; reused labels are not fresh blind evidence.",
        "originals": original_hashes, "oldIndexSHA256": digest(old_path), "newIndexSHA256": digest(new_path),
        "wrapperSHA256": wrapper_sha, "nativeTool": "native-tool", "nativeToolSHA256": tool_sha,
        "nativeProofSHA256": digest(proof_path), "summary": summary, "views": views})
    print(json.dumps(summary, sort_keys=True))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("epub", "old-index", "native-tool", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    parser.add_argument("--labels", type=Path, action="append", default=[])
    args = parser.parse_args()
    prepare(args.epub, args.old_index, args.native_tool, args.output, args.labels)


if __name__ == "__main__":
    main()
