import copy
import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from prepare_source_index_views import prove_bijection, label_view, run_frozen_tool


class SourceIndexViewsTests(unittest.TestCase):
    def test_tool_replacement_cannot_relabel_native_provenance(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            tool = root / "tool"
            tool.write_text("#!/usr/bin/env python3\nfrom pathlib import Path\nimport sys\nPath(sys.argv[1]).write_text('ran')\nPath(sys.argv[2]).write_text('replacement')\n")
            tool.chmod(0o755)
            output = root / "out"; output.mkdir()
            marker = root / "marker"
            with self.assertRaises(ValueError): run_frozen_tool(tool, output, [str(marker), str(tool)])
            self.assertEqual(marker.read_text(), "ran")

    def test_native_execution_uses_retained_read_only_copy(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            tool = root / "tool"
            tool.write_text("#!/usr/bin/env python3\nfrom pathlib import Path\nimport sys\nPath(sys.argv[1]).write_text(str(Path(sys.argv[0]).resolve()))\n")
            tool.chmod(0o755)
            original = hashlib.sha256(tool.read_bytes()).hexdigest()
            output = root / "out"; output.mkdir()
            marker = root / "marker"
            self.assertEqual(run_frozen_tool(tool, output, [str(marker)]), original)
            retained = output / "native-tool"
            self.assertEqual(marker.read_text(), str(retained.resolve()))
            self.assertEqual(retained.stat().st_mode & 0o222, 0)

    def fixture(self):
        old = {"schema": 1, "sourceIndexVersion": 1, "sourceIndexSignature": "html-index-1|fixture",
               "bookSHA256": "a" * 64,
               "sentences": [{"id": "same-source", "href": "one.xhtml", "text": "HEN it glowed.", "words": ["hen", "it", "glowed"]}]}
        row = copy.deepcopy(old["sentences"][0])
        row.update(text="WHEN it glowed.", words=["when", "it", "glowed"],
                   identityAnchor={"version": 1, "textSHA256": hashlib.sha256(b"HEN it glowed.").hexdigest()},
                   imageLetters=[{"character": "W", "utf16Offset": 0}])
        new = dict(old, schema=2, sourceIndexVersion=2, sourceIndexSignature="html-index-2|fixture", sentences=[row])
        return old, new

    def test_only_proven_letter_insertion_changes_semantics(self):
        old, new = self.fixture()
        self.assertEqual(prove_bijection(old, new), {"sentences": 1, "changedSentences": 1, "imageLetters": 1})

    def test_fail_closed_on_nonbijective_or_unexplained_changes(self):
        for mutation in ("missing", "duplicate", "id", "href", "text", "words", "letter", "offset", "hash", "book", "legacy"):
            with self.subTest(mutation=mutation):
                old, new = self.fixture()
                row = new["sentences"][0]
                if mutation == "missing": new["sentences"] = []
                elif mutation == "duplicate": new["sentences"].append(copy.deepcopy(row))
                elif mutation == "id": row["id"] = "different-source"
                elif mutation == "href": row["href"] = "other.xhtml"
                elif mutation == "text": row["text"] = "WHEN another lamp glowed."
                elif mutation == "words": row["words"] = ["it", "glowed"]
                elif mutation == "letter": row["imageLetters"][0]["character"] = "X"
                elif mutation == "offset": row["imageLetters"][0]["utf16Offset"] = 1
                elif mutation == "hash": row["identityAnchor"]["textSHA256"] = "b" * 64
                elif mutation == "book": new["bookSHA256"] = "b" * 64
                else: new["sourceIndexVersion"] = 1
                with self.assertRaises(ValueError): prove_bijection(old, new)

    def test_unicode_offsets_are_utf16_and_old_rows_keep_order(self):
        old, new = self.fixture()
        text = "🌙 “HEN it glowed.”"
        old["sentences"][0]["text"] = text
        row = new["sentences"][0]
        row["text"] = "🌙 “WHEN it glowed.”"
        row["identityAnchor"]["textSHA256"] = hashlib.sha256(text.encode()).hexdigest()
        row["imageLetters"][0]["utf16Offset"] = 4
        self.assertEqual(prove_bijection(old, new)["imageLetters"], 1)
        old["sentences"].append(dict(old["sentences"][0], id="second"))
        new["sentences"].append(dict(row, id="second"))
        new["sentences"].reverse()
        with self.assertRaises(ValueError): prove_bijection(old, new)

    def test_unlabeled_sentence_merge_is_still_not_a_bijection(self):
        old, new = self.fixture()
        old["sentences"].append(dict(old["sentences"][0], id="unlabeled-second"))
        with self.assertRaises(ValueError): prove_bijection(old, new)

    def test_view_changes_only_source_headers_and_preserves_history(self):
        old, new = self.fixture()
        labels = {"schema": 2, "sourceIndexVersion": 1, "sourceIndexSignature": old["sourceIndexSignature"],
                  "bookSHA256": old["bookSHA256"], "annotationProtocol": "fixed-moment-v2", "method": "humanListening",
                  "anchors": [{"id": "a", "sentenceID": "same-source", "sampleTime": 4.2, "sentenceStart": 4.0, "role": "mainNarration"},
                              {"id": "quiet", "sampleTime": 4.1, "role": "audioOnly"}],
                  "gaps": [], "history": {"sourceIDs": ["same-source"], "times": [1.1, 2.2]}}
        before = copy.deepcopy(labels)
        view = label_view(labels, old, new)
        self.assertEqual(labels, before)
        view["sourceIndexVersion"] = 1; view["sourceIndexSignature"] = old["sourceIndexSignature"]
        self.assertEqual(view, labels)
        for mutation in ("missing", "schema", "protocol", "source"):
            damaged = copy.deepcopy(labels)
            if mutation == "missing": damaged["anchors"][0]["sentenceID"] = "unknown"
            elif mutation == "schema": damaged["schema"] = 1
            elif mutation == "protocol": damaged["annotationProtocol"] = "cue-v1"
            else: damaged["sourceIndexSignature"] = "other"
            with self.assertRaises(ValueError): label_view(damaged, old, new)


if __name__ == "__main__":
    unittest.main()
