import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from prepare_alignment_annotations import build_workspace, sample_tasks


class AnnotationWorkspaceTests(unittest.TestCase):
    def test_sampling_is_disjoint_spread_and_contains_explicit_chapter_checks(self):
        tasks = sample_tasks(1000, [0, 200, 400, 600, 800])
        held = [x for x in tasks if x["split"] == "heldOut"]
        development = [x for x in tasks if x["split"] == "development"]
        self.assertGreaterEqual(len(held), 64)
        self.assertEqual(len(development), 12)
        self.assertEqual(len({x["sampleTime"] for x in tasks}), len(tasks))
        self.assertTrue(any(x["sampleTime"] < 150 for x in held))
        self.assertTrue(any(x["sampleTime"] > 850 for x in held))
        boundaries = [x["sampleTime"] for x in held if x["stratum"] == "chapterBoundary"]
        self.assertEqual(boundaries, [208, 408, 608, 808])
        self.assertTrue(all("sentenceID" not in x and "sentenceStart" not in x for x in tasks))

    def fixture(self, root):
        (root / "audio.mp3").write_bytes(b"public audio fixture")
        (root / "book.epub").write_bytes(b"public source fixture")
        digest = lambda name: hashlib.sha256((root / name).read_bytes()).hexdigest()
        index = {"schema": 1, "sourceIndexVersion": 1, "sourceIndexSignature": "test-native-index",
                 "bookSHA256": digest("book.epub"),
                 "sentences": [{"id": "source-id", "href": "one.xhtml", "text": "<script>plain text</script>", "words": ["plain", "text"]}]}
        (root / "index.json").write_text(json.dumps(index))
        config = {"schema": 1, "pairs": [{"id": "alice", "title": "Alice fixture", "audio": "audio.mp3",
                  "book": "book.epub", "index": "index.json", "audioSHA256": digest("audio.mp3"),
                  "audioDuration": 1000, "chapterStarts": [0, 200, 400, 600, 800]}]}
        path = root / "config.json"
        path.write_text(json.dumps(config))
        return path, config

    def test_build_pins_real_media_and_preserves_source_identity_without_asr(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path, config = self.fixture(root)
            output = root / "workspace"
            build_workspace(path, output)
            dataset = json.loads((output / "dataset.json").read_text())
            pair = dataset["pairs"][0]
            self.assertEqual(pair["sourceIndexSignature"], "test-native-index")
            self.assertEqual(pair["audioSHA256"], config["pairs"][0]["audioSHA256"])
            self.assertEqual((output / pair["audio"]).read_bytes(), b"public audio fixture")
            exported = json.loads((output / pair["index"]).read_text())
            self.assertEqual(exported["sentences"][0]["id"], "source-id")
            self.assertEqual(exported["sentences"][0]["text"], "<script>plain text</script>")
            self.assertTrue((output / "index.html").is_file())
            with self.assertRaises(ValueError):
                build_workspace(path, output)  # Never overwrite an existing draft workspace.

    def test_changed_sources_or_escaping_paths_are_rejected_before_output(self):
        for change in ["audio", "book", "path", "signature"]:
            with self.subTest(change=change), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                path, config = self.fixture(root)
                if change in ["audio", "book"]:
                    (root / ("audio.mp3" if change == "audio" else "book.epub")).write_bytes(b"changed")
                elif change == "path":
                    config["pairs"][0]["audio"] = "../outside.mp3"
                    path.write_text(json.dumps(config))
                else:
                    index = json.loads((root / "index.json").read_text()); index["sourceIndexSignature"] = ""
                    (root / "index.json").write_text(json.dumps(index))
                with self.assertRaises(ValueError):
                    build_workspace(path, root / "workspace")
                self.assertFalse((root / "workspace").exists())

    def test_invalid_timeline_and_chapter_bounds_are_rejected(self):
        for duration, chapters in [(0, []), (float("nan"), []), (1000, [1001]), (1000, [-1])]:
            with self.subTest(duration=duration, chapters=chapters), self.assertRaises(ValueError):
                sample_tasks(duration, chapters)


if __name__ == "__main__":
    unittest.main()
