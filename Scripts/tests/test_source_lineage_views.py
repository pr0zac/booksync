import copy
import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from prepare_source_lineage_views import validate_lineage, annotation_views, label_counts, load_bound_inputs, word_sha, validate_word_change


class SourceLineageViewsTests(unittest.TestCase):
    def test_word_subdivision_metadata_retains_both_complete_lists_and_ordinals(self):
        def span(a, b):
            return {"start": {"cssSelector": "p", "textNodeIndex": 0, "utf16Offset": a},
                    "end": {"cssSelector": "p", "textNodeIndex": 0, "utf16Offset": b}}
        original = {"words": ["james", "s"]}
        change = {"nativeWords": ["james's"], "originalWords": ["james", "s"],
                  "nativeWordsSHA256": "45bc139b2cb99e3e0eb204411c7f8684f89c52f05db2f3b27678a1c9643e707c",
                  "originalWordsSHA256": "4dd618096a1c69c2229ce5657475984b247130e96f1980f1a1ea101f7d6d993d",
                  "subdivisions": [{"nativeWordOrdinal": 0, "originalWordOrdinal": 0,
                      "nativeWord": {"value": "james's", "source": span(0, 7)},
                      "originalWords": [{"value": "james", "source": span(0, 5)}, {"value": "s", "source": span(6, 7)}], "apostrophe": span(5, 6)}]}
        validate_word_change(change, original)
        for mutation in ("hash", "ordinal", "duplicate", "omission", "source"):
            damaged = copy.deepcopy(change)
            if mutation == "hash": damaged["nativeWordsSHA256"] = "a" * 64
            elif mutation == "ordinal": damaged["subdivisions"][0]["originalWordOrdinal"] = 1
            elif mutation == "duplicate": damaged["subdivisions"].append(copy.deepcopy(damaged["subdivisions"][0]))
            elif mutation == "omission": damaged["subdivisions"][0]["originalWords"][0]["value"] = "jame"
            else: damaged["subdivisions"][0]["nativeWord"]["source"] = span(1, 7)
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): validate_word_change(damaged, original)

    def fixture(self):
        source = {"start": {"cssSelector": "p", "textNodeIndex": 0, "utf16Offset": 0},
                  "end": {"cssSelector": "p", "textNodeIndex": 0, "utf16Offset": 4}}
        old = {"schema": 1, "sourceIndexVersion": 1, "sourceIndexSignature": "html-index-1|fixture", "bookSHA256": "a" * 64,
               "sentences": [{"id": key, "href": "one.xhtml", "text": text, "words": [text.lower()]} for key, text in
                             [("development", "One."), ("held", "Two."), ("old-r", "R."), ("old-prose", "BRIGHT.")]]}
        new = dict(old, schema=2, sourceIndexVersion=2, sourceIndexSignature="html-index-2|fixture",
                   sentences=[dict(old["sentences"][0], identityAnchor={"source": source}),
                              dict(old["sentences"][1], identityAnchor={"source": source}),
                              {"id": "merged", "href": "one.xhtml", "text": "MR. BRIGHT.", "identityAnchor": {"source": source}}])
        relations = []
        for current, ids in zip(new["sentences"], [["development"], ["held"], ["old-r", "old-prose"]]):
            relations.append({"kind": "unchangedPartition" if len(ids) == 1 else "mergedPartition", "href": "one.xhtml",
                              "originalSentenceIDs": ids, "originalSources": [source] * len(ids),
                              "originalTextSHA256": [hashlib.sha256(next(s["text"] for s in old["sentences"] if s["id"] == key).encode()).hexdigest() for key in ids],
                              "originalWordsSHA256": [word_sha(next(s["words"] for s in old["sentences"] if s["id"] == key)) for key in ids],
                              "nativeWordsSHA256": [word_sha(next(s["words"] for s in old["sentences"] if s["id"] == key)) for key in ids],
                              "wordProjectionChanges": [],
                              "currentSentenceID": current["id"], "currentIdentitySource": source,
                              "currentTextSHA256": hashlib.sha256(current["text"].encode()).hexdigest()})
        proof = {"schema": 1, "policy": "complete-source-partition-lineage-v2", "bookSHA256": "a" * 64,
                 "originalWordPolicy": "native-exact-or-internal-apostrophe-subdivision-v1",
                 "originalSignature": old["sourceIndexSignature"], "currentSignature": new["sourceIndexSignature"],
                 "originalRows": 4, "currentRows": 3, "mergedPartitions": 1, "relations": relations}
        proof["wordProjectionChanges"] = 0
        labels = {"schema": 2, "pairID": "fixture", "bookSHA256": "a" * 64, "audioSHA256": "b" * 64,
                  "sourceIndexVersion": 1, "sourceIndexSignature": old["sourceIndexSignature"], "audioDuration": 20,
                  "split": "development", "method": "humanListening", "annotationProtocol": "fixed-moment-v2", "gaps": [], "anchors": []}
        dev = dict(labels, anchors=[{"id": "d", "role": "mainNarration", "stratum": "beginning", "sampleTime": 1.2, "sentenceStart": 1.0, "sentenceID": "development"}])
        held = dict(labels, split="heldOut", anchors=[{"id": "h", "role": "mainNarration", "stratum": "middle", "sampleTime": 9.2, "sentenceStart": 9.0, "sentenceID": "held"}])
        history = dict(labels, anchors=[{"id": "x", "role": "textOnly", "stratum": "beginning", "sentenceID": "development"},
                                       {"id": "t", "role": "audioOnly", "stratum": "middle", "sampleTime": 3.3}])
        return old, new, proof, {"development": dev, "heldOut": held, "historicalDevelopmentExclusions": history}

    def test_full_lineage_allows_only_unchanged_annotated_partitions(self):
        old, new, proof, inputs = self.fixture()
        unchanged = validate_lineage(proof, old, new)
        self.assertEqual(unchanged, {"development", "held"})
        before = copy.deepcopy(inputs)
        views = annotation_views(inputs, old, new, unchanged)
        self.assertEqual(inputs, before)
        for role, view in views.items():
            view["sourceIndexVersion"] = 1; view["sourceIndexSignature"] = old["sourceIndexSignature"]
            self.assertEqual(view, inputs[role])

    def test_all_referenced_roles_and_history_veto_merges(self):
        for role in ("development", "heldOut", "historicalDevelopmentExclusions"):
            old, new, proof, inputs = self.fixture()
            inputs[role]["anchors"][0]["sentenceID"] = "old-r"
            with self.assertRaises(ValueError): annotation_views(inputs, old, new, validate_lineage(proof, old, new))

    def test_complete_order_unique_consumption_and_native_counts_are_required(self):
        for mutation in ("missing", "duplicate", "order", "count", "kind", "source", "hash"):
            old, new, proof, _ = self.fixture()
            if mutation == "missing": proof["relations"].pop()
            elif mutation == "duplicate": proof["relations"].append(copy.deepcopy(proof["relations"][0]))
            elif mutation == "order": proof["relations"].reverse()
            elif mutation == "count": proof["originalRows"] = 3
            elif mutation == "kind": proof["relations"][-1]["kind"] = "unchangedPartition"
            elif mutation == "source": proof["relations"][0]["currentIdentitySource"] = {}
            else: proof["relations"][0]["originalTextSHA256"] = ["c" * 64]
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): validate_lineage(proof, old, new)

    def test_missing_input_unknown_references_and_split_collisions_fail(self):
        for mutation in ("missing-history", "schema", "reference", "role", "history-source", "history-time", "duration"):
            old, new, proof, inputs = self.fixture()
            if mutation == "missing-history": inputs.pop("historicalDevelopmentExclusions")
            elif mutation == "schema": inputs["heldOut"]["schema"] = 1
            elif mutation == "reference": inputs["heldOut"]["anchors"][0]["excludedSentenceID"] = "old-r"
            elif mutation == "role": inputs["heldOut"]["anchors"][0]["role"] = "unknown"
            elif mutation == "history-source": inputs["historicalDevelopmentExclusions"]["anchors"][0]["sentenceID"] = "held"
            elif mutation == "history-time": inputs["historicalDevelopmentExclusions"]["anchors"][1]["sampleTime"] = 9.2
            else: inputs["heldOut"]["audioDuration"] = 21
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                annotation_views(inputs, old, new, validate_lineage(proof, old, new))

    def test_expected_input_plan_binds_all_roles_to_prior_frozen_bytes(self):
        old, new, _, inputs = self.fixture()
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            pins, expected = {}, {}
            for role, labels in inputs.items():
                filename = role + ".json"
                data = json.dumps(labels).encode(); (root / filename).write_bytes(data)
                pins[filename] = hashlib.sha256(data).hexdigest()
                expected[role] = {"frozenPath": filename, "sha256": pins[filename], "counts": label_counts(labels)}
            frozen = json.dumps({"inputs": pins}).encode(); (root / "freeze.json").write_bytes(frozen)
            plan = {"schema": 1, "policy": "complete-source-partition-lineage-v2", "pairID": "fixture", "bookSHA256": "a" * 64,
                    "originalIndexSHA256": "0" * 64, "currentIndexSHA256": "1" * 64, "artifactRoot": str(root),
                    "historicalFreeze": {"path": "freeze.json", "sha256": hashlib.sha256(frozen).hexdigest()}, "expectedInputs": expected}
            path = root / "plan.json"; path.write_text(json.dumps(plan))
            bound, _ = load_bound_inputs(path, old, new, "0" * 64, "1" * 64)
            self.assertEqual(bound, inputs)
            for mutation in ("missing", "pin", "distinct", "duplicate"):
                damaged = copy.deepcopy(plan)
                if mutation == "missing": damaged["expectedInputs"].pop("historicalDevelopmentExclusions")
                elif mutation == "pin": damaged["expectedInputs"]["heldOut"]["sha256"] = "c" * 64
                elif mutation == "distinct": damaged["expectedInputs"]["heldOut"]["counts"]["distinctMain"] = 9
                else: damaged["expectedInputs"]["historicalDevelopmentExclusions"] = damaged["expectedInputs"]["development"]
                path.write_text(json.dumps(damaged))
                with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                    load_bound_inputs(path, old, new, "0" * 64, "1" * 64)


if __name__ == "__main__":
    unittest.main()
