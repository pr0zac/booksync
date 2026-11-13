# Public-book listening checks

Status: all development, held-out base and reserve sets are complete and have
been evaluated. No further listening samples are currently requested. All 36
development checks, five independently corrected selections and six confirmed
pauses have separate retained records. Combined Alice/Oz/Pride sets contain
62/62/61 distinct main sentences and two main boundary sentences per pair.
The first candidate was frozen before any held-out labels or scores were consumed.
The instructions below are workflow references, not new requests for annotation.

## Reserve pages

These completed workspaces remain available on this Mac as references. Their
workflow used each page's fixed order through **Required counts reached** and
exported reserve labels/drafts into this directory. No new exports are needed.

| Book | Page | Minimum new uniform main sentences, then boundary sentences | Status |
| --- | --- | ---: | --- |
| Alice | [Alice reserves](http://127.0.0.1:8770) | 8 + 2 | Complete |
| Oz | [Oz reserves](http://127.0.0.1:8771) | 14 + 2 | Complete |
| Pride and Prejudice | [Pride reserves](http://127.0.0.1:8772) | 6 + 2 | Complete |

Quiet, repeated or development-exposed selections may require more fixed samples;
the pages use eligibility only and show the next target as needed. Save each
book's reserve export and keep its original base file unchanged. Distinguish the
three downloaded reserve drafts by book so one backup does not overwrite another. This page is a local development
tool, separate from the iPhone app.

## Fixed-target listening protocol (version 2)

Reload the page before continuing. Held-out samples have an **Exact target · first
0.25 seconds** player and an **Exact target · 5-second context** player. Both are
PCM clips cropped at the unchanged target; they preserve initial quiet. The
primary **Play from target** button uses that exact five-second clip when present.
A live cue follows whichever player is active on the original-media timeline.
The separately labeled original player and **Play earlier context** help find a
sentence's beginning. Only that original player's playhead marks sentence starts.

An initial Alice development set exposed a possible protocol misunderstanding:
the old excerpt began twelve seconds before the target and had no live cue.
The preliminary score and original exports are retained. A long sentence can
start well before the target, so this is an unresolved annotation/matcher mismatch
until independent rechecking. No matcher predictions appear in the listening UI.

Old draft selections, notes and start marks are retained as **needs review**.
They enter the revised export only after individual target confirmation. New
browser storage uses a separate key, preserving the earlier browser draft too.

There are no outstanding development saves or voice checks. Original exports
remain unchanged; subsequent independent corrections/classifications are retained
separately. Historical development sentence IDs remain excluded from held-out
exports even after a correction or a change to “No book sentence.”

## Complete the held-out sets

All three base sets have been exported; these steps document their workflow.
On this Mac, open [the listening page](http://127.0.0.1:8765), reload, choose
**Alice’s Adventures in Wonderland → Held out** and complete its 68 fixed samples.
Then use **Held out** for Oz and Pride. Do not redo Development. Each book exports
separately; you can stop at any point and download a draft backup to resume later.
The sixty-main-sentence minimum is per book, not pooled across books.

1. Play **Exact target · first 0.25 seconds** first. Is there voice immediately at
   its beginning, or initial quiet? If quiet, choose **No book sentence** even if
   voice follows in the longer context. Do not search for the next sentence.
2. If voice is present, play the exact **5-second context**. Narrator credits or
   extra words absent from the EPUB also use **No book sentence**. Otherwise search the words you
   hear, and select the source sentence containing the fixed target. Locate the
   actual occurrence using its chapter/context.
3. Use the original player’s **Play earlier context** and seek controls to find
   the beginning of that same sentence. Mark it using **Use playhead as sentence
   start**, replay the mark, and check that it is at or before the fixed target.
4. Confirm and **Save label and next**. If genuinely uncertain, add a note, leave
   it unfinished and identify its sample ID; do not guess. Silence or extra
   narration is a valid checked negative label.
5. After a book, **Export this label set** and **Download draft backup**, saving
   both in this repository directory. Expected exports:
   `alice-heldOut-v2-labels.json`, `oz-heldOut-v2-labels.json`,
   `pride-heldOut-v2-labels.json`; the backup is `booksync-annotation-draft-v3.json`.

The fixed base set has extra samples, but quiet moments may leave fewer than sixty
distinct main sentences or two main chapter-boundary anchors. If that happens,
keep every checked answer; a predeclared reserve prefix will supply the missing
eligible samples. Reserved targets were selected before any held-out labels or
scores and cannot be chosen to favor matcher success. Every eligible main label
in the consumed prefix remains in the denominator. No held-out score is needed
to decide whether additional independent labels are required.


## Alice supplemental samples

Alice's base and fourteen reserve checks are complete. The combined set contains
62 distinct main sentences and two spoken boundary checks, meeting the label
minimums. No further Alice samples are currently requested; the instructions
below remain as a workflow reference.
Use the separate
[Alice reserve page](http://127.0.0.1:8770) with the same short-clip listening and
start-marking procedure. The original Alice export stays unchanged.

The page reveals the next predeclared target after each saved answer. Follow its
order until the progress message says **Required counts reached**. Quiet and
repeated sentences can require more samples, so there is no fixed ten-sample
completion promise. The minimum is eight new distinct uniform main sentences,
then two main chapter-boundary sentences. This is based only on label eligibility,
never on matcher predictions or success. You can stop and resume using its own
draft. No additional development work is requested.

Export `alice-heldOut-reserve-v2-labels.json` and download
`booksync-annotation-draft-reserve-v3.json` into this directory. Keep the base
Alice held-out file as well. If you clear an already saved reserve answer, its
place remains in the consumed prefix and needs a checked answer again. Previously
development-labeled sentences stay auditable but are excluded from eligibility
and scoring; do not change them into silence. The exporter reports these separately.
If the reserve pool runs out or you cannot identify a voiced sentence, retain the
draft and report its sample ID instead of guessing.


## Oz supplemental samples

Oz's base and twenty-five reserve checks are complete, with 62 distinct main
sentences and two main boundary sentences combined. No further Oz samples are
currently requested; the instructions below remain as a workflow reference. Use the separate
[Oz reserve page](http://127.0.0.1:8771) with the same procedure as Alice's reserves.
Follow its fixed order until **Required counts reached**. It needs at least
fourteen new distinct uniform main sentences and two main boundary sentences;
quiet or repeated samples can require more of the predeclared sequence.

Export `oz-heldOut-reserve-v2-labels.json` and its reserve draft into this
directory, retaining the original Oz base file. Each reserve page has its own
workspace/browser identity; keep the book's draft backup distinguishable when
saving. All base exports are complete; no base-page reload is needed.


## Pride supplemental samples

Pride's base and nine reserve checks are complete. Combined labels retain62 main
moments across61 distinct sentences,15 audio-only moments and two main boundary
sentences. No further Pride samples are currently requested; the instructions
below remain as a workflow reference. The original base contained54 distinct main
sentences,14 audio-only moments and no main boundary anchors. Use the separate
[Pride reserve page](http://127.0.0.1:8772), following the same procedure until
**Required counts reached**. At least six new distinct uniform main sentences
and two main boundary sentences are needed; additional quiet/repeated samples
can extend the predeclared prefix. Export `pride-heldOut-reserve-v2-labels.json`
and the reserve draft into this directory, retaining the original base export.

## Complete a development set

Open [the local listening page](http://127.0.0.1:8765). It runs on this Mac.
Choose the book you are reviewing and **Development**. Each development set has
twelve samples. These general instructions remain for subsequent annotation;
the development sets have already been exported.

For each sample:

1. For a sample without exact previews, click **Play from target · 5 seconds**. Identify what is audible immediately
   when playback begins at the displayed fixed time. The selected book sentence
   must contain that moment. If playback begins with a pause and speech follows,
   the later words do not make the paused target a spoken-book moment.
2. Enter a few words you hear into **Search exact book text**. Click the matching
   sentence. Use the chapter filter and **Show selected sentence in context**
   when similar sentences appear more than once. Choose the actual occurrence.
3. Use **Play earlier context**, the player and the small seek buttons to find
   the beginning of that same sentence. Click **Use playhead as sentence start** at its first spoken
   word. **Replay start mark** helps check it. You can edit seconds directly.
   The start must be at or before the target moment. Seek farther back if the
   sentence starts before the context clip. Replay from the target to verify
   that your selected sentence contains the target moment.
4. If the target falls in silence, a narrator credit or other extra audio, choose
   **No book sentence**. Do not force it onto nearby book prose. A chapter title
   that actually appears in the source can be a normal source sentence.
5. Check the confirmation mentioning the exact target time, then
   **Save label and next**.
   Only saved, confirmed answers enter the label export; draft backups also retain
   pending selections. Add notes for any genuine uncertainty rather than guessing.

Save errors now appear beside **Save label and next**. A start mark even slightly
after the fixed target is rejected: use earlier context and the seek buttons to
locate the first spoken word of the sentence containing the target. The page
reports the exact difference, keeps the selection/start/notes as an unfinished
draft and restores them when navigating or reloading. It never turns an
unfinished draft into an exported checked label. If browser autosave is
unavailable, keep the tab open and download a draft before closing it.

At the end, click **Export this label set** and **Download draft backup**. Keep
both downloaded JSON files; the draft supports restoring work in another browser.
The revised Alice label file is named `alice-development-v2-labels.json`. Tell the agent
when it is ready so it can validate the file and continue evaluation. These are
public materials; nothing needs to be uploaded to a service.

Draft schema 3 (`booksync-annotation-draft-v3.json`) additionally preserves raw
unfinished fields, including incomplete selections or rejected start marks.
Label exports remain schema 2 with the fixed-target listening protocol. Existing
schema-1/2 draft files can still be restored, and their browser storage is kept
under its original keys when migrating to the separate v3 storage key.

Browser storage also saves checked answers when available. If the page warns that
autosave is unavailable, download backups before closing the tab. Keep the same
local URL and generated dataset to resume its browser draft. Clearing browser
storage removes that browser's copy; the downloaded draft can restore it.

## Subsequent sets

Each pair has twelve development samples and 68 held-out samples: 64 uniformly
spaced moments and four chapter-boundary checks. The extra held-out moments aim to
allow some genuine audio-only samples; they do not guarantee sixty distinct
main-narration sentences. Use the predeclared reserve rule above if needed. The same procedure applies to Oz and Pride.

Development and held-out labels export separately. Threshold choices must be
frozen after development evaluation, before looking at held-out results. The
exporter rejects a source sentence shared across the two sets. A partial export
is useful for review but cannot establish the full feasibility gate. If there
are fewer than 60 distinct main-narration sentences, the evaluation remains
incomplete; uncertain matcher output never reduces its denominator.

No ASR transcript, predicted match or predicted start time appears on this page.
Sentence IDs and original text come from the actual protected EPUB index produced
on the phone. Labels bind both file fingerprints and its OS/index signature.

## Reproduce the workspace

Large files and drafts stay under ignored `LocalReports/`. The selected source
identities are documented in
[SOURCES.md](../../BookSyncTests/Fixtures/Alignment/SOURCES.md). Keep the exact
downloaded files and phone-exported sentence indexes; new EPUB editions require
a new workspace and identity check.

The local configuration `LocalReports/T04-PublicSamples/annotation-config.json`
contains the three whitelisted public pair IDs, relative EPUB/audio/index paths,
audio fingerprints, original native audio durations and chapter-start times.
The builder verifies media identities before copying only public audio and source
indexes into a new destination. It refuses to overwrite an existing workspace.

```sh
python3 Scripts/prepare_alignment_annotations.py \
  LocalReports/T04-PublicSamples/annotation-config.json LocalReports/T04-Listening
python3 Scripts/prepare_target_previews.py LocalReports/T04-Listening
python3 Scripts/serve_alignment_annotations.py LocalReports/T04-Listening --port 8765
```

The server binds `127.0.0.1`, supports seeking with bounded HTTP byte ranges and
does not accept label writes. Label JSON files download through the browser.
Restart `serve_alignment_annotations.py` if the listening page is unavailable. Generated
workspace identities include sample times and media/index provenance, so a draft
from another dataset is rejected. Label schema 2 additionally requires the
`fixed-moment-v2` annotation protocol; old exports remain diagnostic records and
cannot silently enter the revised feasibility evaluation.

Exact previews publish under `target-previews/` with a separately bound
`target-previews.json` containing source, producer, PCM, WAV hashes and frame
counts. Generation refuses overwrite or changed audio and does not modify
`dataset.json`, browser storage or exported labels. An optional
`development-exclusions.json` binds the complete historical source-ID union to
the dataset, media and native index signature/version. The original/corrected
label snapshots and exclusion-only CLI inputs are retained in the local
first-candidate freeze. Exclusion-only files are never accuracy ground truth.
