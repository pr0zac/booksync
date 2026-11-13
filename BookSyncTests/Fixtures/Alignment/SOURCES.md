# Public alignment evaluation candidates

The owner selected public-domain samples. These are candidate matched pairs,
not validated alignment results. LibriVox’s catalog links each recording to the
listed Gutenberg text; current EPUB editions and narration still need independent
content/annotation checks. Source pages identify these works/recordings as public
domain in the USA. Original downloaded packages are retained unchanged locally.

| Pair | Text | Recording | Audio format | Container duration |
| --- | --- | --- | --- | --- |
| Alice’s Adventures in Wonderland | [Gutenberg 11](https://www.gutenberg.org/ebooks/11) | [Kara Shallenberg, version 2](https://librivox.org/alices-adventures-in-wonderland-by-lewis-carroll-4/) | MP3 | 10045.886213 seconds |
| The Wonderful Wizard of Oz | [Gutenberg 55](https://www.gutenberg.org/ebooks/55) | [J. Hall](https://librivox.org/the-wonderful-wizard-of-oz/) | M4B | 13501.265000 seconds |
| Pride and Prejudice | [Gutenberg 1342](https://www.gutenberg.org/ebooks/1342) | [Karen Savage, version 3](https://librivox.org/1480) | M4B | 37414.498685 seconds |

Durations above are ffprobe container observations, not the catalog’s rounded
running times. Native preparation and annotations use the actual original-source
processing timeline. Pride and Prejudice supplies a complete recording exceeding
eight hours. Both MP3 and M4B are represented.

Alice’s twelve original 64 kbps MP3 chapters were fetched from the Archive item
linked by LibriVox, then concatenated in numbered order with FFmpeg’s concat
demuxer and audio stream copy. No narration was cut or re-encoded. Its merged
file is the evaluation source; labels must use that file’s own timeline. The
catalog’s generated ZIP URL failed, so individual original chapter files were
used. The other two sources are the directly linked complete M4B files.

## Frozen local file identities

SHA-256 values below pin this public candidate set. Large EPUB/audio files,
transcripts and generated workspaces remain ignored under
`LocalReports/T04-PublicSamples/`. Re-downloading updated editions or regenerating
MP3 metadata may change fingerprints and requires fresh identity checks.

| Pair | EPUB SHA-256 | Evaluation audio SHA-256 |
| --- | --- | --- |
| Alice’s Adventures in Wonderland | `4f81245d31380ac1d6eafb9a321e3691369bc70985736ae4bccf849a4f784036` | `303ee65b0c9276e971c21b2f6b5f43566402347eaf3256e00cf9c2409fd4453b` |
| The Wonderful Wizard of Oz | `800f7cc528cf22ad7c2424bb3d8ebcffcc8f5f3b3453c4e6a0e70957c0150c71` | `447f9f14f05b9953d8beaeb41f1a3af94bd5d5b3364d51292b2679ccf7a1ff2e` |
| Pride and Prejudice | `fd519471687295a8b2492d9e413bc24bee21ade9808d8af29899a16e8599064e` | `8551ca09538db88923355e7afda0c848e63fe50101002d5f63722dadfcfc03b9` |

Native source export uses the same protected Readium resources and sentence
indexer as the reader, preserving actual sentence IDs. Exported source metadata
includes the EPUB fingerprint, index schema and OS/index signature. Synthetic
unit fixtures never count toward the real-data feasibility gate.

Completed held-out baseline and bounded-rerun scores, exact immutable identities
and measurement boundaries are recorded in
[alignment-feasibility.md](../../../docs/reports/alignment-feasibility.md).
