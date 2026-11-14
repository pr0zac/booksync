"""Explicit offline source-lineage views; T02A's strict bijection stays intact."""
import argparse
import hashlib
import math
from pathlib import Path

import prepare_source_index_views as shared
from prepare_source_index_views import require, label_view, digest, load, write_new, resource_job, run_frozen_tool

POLICY = "complete-source-partition-lineage-v2"
WORD_POLICY = "native-exact-or-internal-apostrophe-subdivision-v1"
ROLES = {"development", "heldOut", "historicalDevelopmentExclusions"}
LABEL_KEYS = {"schema", "pairID", "bookSHA256", "audioSHA256", "sourceIndexVersion", "sourceIndexSignature",
              "audioDuration", "split", "method", "annotationProtocol", "anchors", "gaps"}
ANCHOR_KEYS = {"id", "role", "stratum", "sampleTime", "sentenceID", "sentenceStart"}


def text_sha(text):
    return hashlib.sha256(text.encode()).hexdigest()


def word_sha(words):
    value = hashlib.sha256()
    value.update(len(words).to_bytes(8, "big"))
    for word in words:
        encoded = word.encode()
        value.update(len(encoded).to_bytes(8, "big")); value.update(encoded)
    return value.hexdigest()


def validate_word_change(change, original):
    require(change["originalWords"] == original["words"])
    require(change["originalWordsSHA256"] == word_sha(change["originalWords"]))
    require(change["nativeWordsSHA256"] == word_sha(change["nativeWords"]))
    splits = change["subdivisions"]
    require(bool(splits))
    ordinals = [s["nativeWordOrdinal"] for s in splits]
    require(ordinals == sorted(set(ordinals)) and all(type(n) is int and 0 <= n < len(change["nativeWords"]) for n in ordinals))
    by_native = {s["nativeWordOrdinal"]: s for s in splits}
    cursor = 0
    for i, value in enumerate(change["nativeWords"]):
        split = by_native.get(i)
        if split is None:
            require(cursor < len(original["words"]) and original["words"][cursor] == value)
            cursor += 1
        else:
            require(split["originalWordOrdinal"] == cursor and len(split["originalWords"]) == 2)
            pieces = [w["value"] for w in split["originalWords"]]
            require(pieces == original["words"][cursor:cursor + 2])
            require(split["nativeWord"]["value"] == value == pieces[0] + "'" + pieces[1])
            require(all(w["source"] for w in split["originalWords"]) and bool(split["apostrophe"]))
            require(split["nativeWord"]["source"]["start"] == split["originalWords"][0]["source"]["start"])
            require(split["nativeWord"]["source"]["end"] == split["originalWords"][1]["source"]["end"])
            cursor += 2
    require(cursor == len(original["words"]))


def validate_lineage(proof, old, new):
    require(proof["schema"] == 1 and proof["policy"] == POLICY)
    require(proof["originalWordPolicy"] == WORD_POLICY)
    require(old["schema"] == 1 and old["sourceIndexVersion"] == 1 and new["schema"] == 2 and new["sourceIndexVersion"] == 2)
    require(proof["bookSHA256"] == old["bookSHA256"] == new["bookSHA256"])
    require(proof["originalSignature"] == old["sourceIndexSignature"] and proof["currentSignature"] == new["sourceIndexSignature"])
    before, after, relations = old["sentences"], new["sentences"], proof["relations"]
    old_ids, new_ids = [s["id"] for s in before], [s["id"] for s in after]
    require(bool(before) and bool(after) and len(before) <= 100_000 and len(after) <= 100_000)
    require(len(set(old_ids)) == len(old_ids) and len(set(new_ids)) == len(new_ids))
    require(proof["originalRows"] == len(before) and proof["currentRows"] == len(after))
    require([key for r in relations for key in r["originalSentenceIDs"]] == old_ids)
    require([r["currentSentenceID"] for r in relations] == new_ids)
    originals = {s["id"]: s for s in before}
    unchanged, merged = set(), 0
    for row, current in zip(relations, after):
        ids = row["originalSentenceIDs"]
        require(bool(ids) and len(row["originalSources"]) == len(ids))
        require(row["href"] == current["href"] and all(originals[key]["href"] == row["href"] for key in ids))
        require(row["originalTextSHA256"] == [text_sha(originals[key]["text"]) for key in ids])
        require(row["originalWordsSHA256"] == [word_sha(originals[key]["words"]) for key in ids])
        require(len(row["nativeWordsSHA256"]) == len(ids))
        changes = row["wordProjectionChanges"]
        owners = [c["sentenceID"] for c in changes]
        require(len(owners) == len(set(owners)) and set(owners) <= set(ids))
        by_owner = {c["sentenceID"]: c for c in changes}
        for key, native_sha, old_sha in zip(ids, row["nativeWordsSHA256"], row["originalWordsSHA256"]):
            change = by_owner.get(key)
            if change is None: require(native_sha == old_sha)
            else:
                validate_word_change(change, originals[key])
                require(change["nativeWordsSHA256"] == native_sha and native_sha != old_sha)
        require(row["currentTextSHA256"] == text_sha(current["text"]))
        require(row["currentIdentitySource"] == current["identityAnchor"]["source"])
        if row["kind"] == "unchangedPartition":
            require(ids == [row["currentSentenceID"]] and row["originalSources"] == [row["currentIdentitySource"]])
            unchanged.add(ids[0])
        else:
            require(row["kind"] == "mergedPartition" and len(ids) > 1)
            merged += 1
    require(merged == proof["mergedPartitions"])
    require(proof["wordProjectionChanges"] == sum(len(r["wordProjectionChanges"]) for r in relations))
    return unchanged


def label_counts(labels):
    main = [a for a in labels["anchors"] if a["role"] == "mainNarration"]
    return {"anchors": len(labels["anchors"]), "main": len(main), "distinctMain": len({a["sentenceID"] for a in main})}


def validate_labels(labels):
    require(set(labels) == LABEL_KEYS and labels["schema"] == 2 and labels["sourceIndexVersion"] == 1)
    require(labels["method"] == "humanListening" and labels["annotationProtocol"] == "fixed-moment-v2")
    duration = labels["audioDuration"]
    require(type(duration) in (int, float) and math.isfinite(duration) and duration > 0)
    require(0 < len(labels["anchors"]) <= 10_000 and len(labels["gaps"]) <= 10_000)
    ids, times = set(), set()
    for anchor in labels["anchors"]:
        require(set(anchor) <= ANCHOR_KEYS and {"id", "role", "stratum"} <= set(anchor))
        require(isinstance(anchor["id"], str) and bool(anchor["id"]) and anchor["id"] not in ids)
        ids.add(anchor["id"])
        require(anchor["stratum"] in {"beginning", "middle", "end", "chapterBoundary"})
        time, sentence, start = anchor.get("sampleTime"), anchor.get("sentenceID"), anchor.get("sentenceStart")
        if time is not None:
            require(type(time) in (int, float) and math.isfinite(time) and 0 <= time < duration and time not in times)
            times.add(time)
        if sentence is not None: require(isinstance(sentence, str) and bool(sentence))
        if start is not None: require(type(start) in (int, float) and math.isfinite(start) and start >= 0)
        role = anchor["role"]
        if role == "mainNarration": require(time is not None and sentence is not None and start is not None and start <= time)
        elif role == "audioOnly": require(time is not None and sentence is None and start is None)
        else: require(role == "textOnly" and time is None and sentence is not None and start is None)
    for gap in labels["gaps"]:
        require(set(gap) == {"start", "end"})
        require(all(type(gap[key]) in (int, float) and math.isfinite(gap[key]) for key in gap))
        require(0 <= gap["start"] < gap["end"] <= duration)


def annotation_views(inputs, old, new, unchanged):
    require(set(inputs) == ROLES)
    identity = None
    for role, labels in inputs.items():
        validate_labels(labels)
        require(labels["split"] == ("heldOut" if role == "heldOut" else "development"))
        value = tuple(labels[key] for key in ("pairID", "bookSHA256", "audioSHA256", "audioDuration", "sourceIndexSignature"))
        if identity is None: identity = value
        require(identity == value)
        require(all(a.get("sentenceID") is None or a["sentenceID"] in unchanged for a in labels["anchors"]))
    require(label_counts(inputs["development"])["main"] > 0 and label_counts(inputs["heldOut"])["main"] > 0)
    require(label_counts(inputs["historicalDevelopmentExclusions"])["main"] == 0)
    development = inputs["development"]["anchors"] + inputs["historicalDevelopmentExclusions"]["anchors"]
    held = inputs["heldOut"]["anchors"]
    require({a["sentenceID"] for a in held if a.get("sentenceID") is not None}.isdisjoint(
        {a["sentenceID"] for a in development if a.get("sentenceID") is not None}))
    require({a["sampleTime"] for a in held if a.get("sampleTime") is not None}.isdisjoint(
        {a["sampleTime"] for a in development if a.get("sampleTime") is not None}))
    views = {role: label_view(labels, old, new) for role, labels in inputs.items()}
    for role, view in views.items():
        original = inputs[role]
        require(dict(view, sourceIndexVersion=1, sourceIndexSignature=original["sourceIndexSignature"]) == original)
        require(label_counts(view) == label_counts(original))
    return views


def load_bound_inputs(plan_path, old, new, old_sha, new_sha):
    plan = load(plan_path, 1024 * 1024)
    require(set(plan) == {"schema", "policy", "pairID", "bookSHA256", "originalIndexSHA256", "currentIndexSHA256",
                          "artifactRoot", "historicalFreeze", "expectedInputs"})
    require(plan["schema"] == 1 and plan["policy"] == POLICY and set(plan["expectedInputs"]) == ROLES)
    require(plan["bookSHA256"] == old["bookSHA256"] == new["bookSHA256"])
    require(plan["originalIndexSHA256"] == old_sha and plan["currentIndexSHA256"] == new_sha)
    root = Path(plan["artifactRoot"]).resolve()
    reference = plan["historicalFreeze"]
    require(set(reference) == {"path", "sha256"})
    freeze_path = (root / reference["path"]).resolve()
    require(freeze_path.is_relative_to(root) and digest(freeze_path) == reference["sha256"])
    frozen = load(freeze_path, 8 * 1024 * 1024)["inputs"]
    inputs, bindings, paths = {}, {}, set()
    for role, entry in plan["expectedInputs"].items():
        require(set(entry) == {"frozenPath", "sha256", "counts"})
        key = entry["frozenPath"]
        require(key in frozen and frozen[key] == entry["sha256"])
        path = (root / key).resolve()
        require(path.is_relative_to(root) and path not in paths and digest(path) == entry["sha256"])
        paths.add(path)
        labels = load(path, 8 * 1024 * 1024)
        validate_labels(labels)
        require(labels["pairID"] == plan["pairID"] and labels["bookSHA256"] == plan["bookSHA256"])
        require(label_counts(labels) == entry["counts"])
        inputs[role] = labels
        bindings[role] = {"path": str(path), "sha256": entry["sha256"], "counts": entry["counts"]}
    bindings["historicalFreeze"] = {"path": str(freeze_path), "sha256": reference["sha256"]}
    return inputs, bindings


def prepare(epub, original_index, current_index, native_tool, input_plan, output):
    own_path, shared_path = Path(__file__), Path(shared.__file__)
    source_hashes = {str(p.resolve()): digest(p) for p in (own_path, shared_path)}
    hashes = {str(p.resolve()): digest(p) for p in (epub, original_index, current_index, input_plan)}
    old, new = load(original_index), load(current_index)
    old_sha, new_sha = digest(original_index), digest(current_index)
    inputs, bindings = load_bound_inputs(input_plan, old, new, old_sha, new_sha)
    for item in bindings.values():
        hashes[item["path"]] = item["sha256"]
    job = resource_job(epub, old)
    output.mkdir(parents=True, exist_ok=False)
    job_path, proof_path = output / "resource-job.json", output / "lineage-proof.json"
    write_new(job_path, job)
    tool_sha = run_frozen_tool(native_tool, output, ["lineage", str(job_path.resolve()),
        str(original_index.resolve()), str(current_index.resolve()), str(proof_path.resolve())])
    proof = load(proof_path)
    require(proof["jobSHA256"] == digest(job_path) and proof["originalIndexSHA256"] == old_sha and proof["currentIndexSHA256"] == new_sha)
    unchanged = validate_lineage(proof, old, new)
    views = annotation_views(inputs, old, new, unchanged)
    # Atomic directory publication: incomplete views remain hidden staging data.
    staging = output / ".views-staging"
    staging.mkdir()
    published = {}
    for role, view in views.items():
        filename = role + ".source-v2.json"
        write_new(staging / filename, view)
        published[role] = {"file": filename, "sha256": digest(staging / filename), "counts": label_counts(view)}
    require(all(digest(Path(p)) == sha for p, sha in hashes.items()))
    require(all(digest(Path(p)) == sha for p, sha in source_hashes.items()))
    require(digest(output / "native-tool") == tool_sha)
    summary = {"originalRows": proof["originalRows"], "currentRows": proof["currentRows"],
               "mergedPartitions": proof["mergedPartitions"], "unchangedPartitions": len(unchanged),
               "wordProjectionChanges": proof["wordProjectionChanges"],
               "allAnnotationReferencesUnchanged": True}
    write_new(staging / "manifest.json", {"schema": 1, "policy": POLICY,
        "scope": "Source compatibility only; unchanged reused listening labels are not a fresh blind accuracy test.",
        "originals": hashes, "wrapperSources": source_hashes, "expectedInputs": bindings, "inputPlanSHA256": digest(input_plan),
        "originalIndexSHA256": old_sha, "currentIndexSHA256": new_sha, "jobSHA256": digest(job_path),
        "nativeTool": "../native-tool", "nativeToolSHA256": tool_sha, "lineageProof": "../lineage-proof.json",
        "lineageProofSHA256": digest(proof_path), "summary": summary, "views": published})
    require(not (output / "views").exists())
    staging.rename(output / "views")
    print(summary)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("epub", "original-index", "current-index", "native-tool", "input-plan", "output"):
        parser.add_argument("--" + name, required=True, type=Path)
    args = parser.parse_args()
    prepare(args.epub, args.original_index, args.current_index, args.native_tool, args.input_plan, args.output)


if __name__ == "__main__":
    main()
