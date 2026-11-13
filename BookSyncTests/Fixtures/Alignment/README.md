# Alignment evaluation data

The executable schema example is in `BookSyncTests/Alignment/Fixtures/` so SwiftPM
bundles it with the pure tests. It is author-created synthetic data with fake
fingerprints and source IDs, not a real-book result or human annotation.

Real label sets identify exact book/audio SHA-256 values and source-index version.
Schema 2 requires the source OS/index signature and annotation protocol:
`fixed-moment-v2` for human listening, `synthetic` for generated fixtures. Earlier
context-first exports remain diagnostic records and require independent target
review before migration. Draft migration preserves their selections/start marks.
Each anchor has a stable annotation ID, role and sampling stratum. Main narration
requires a sample time inside the sentence, its original EPUB sentence ID, and a
manually listened sentence start. Audio-only anchors have a sample time and no
book sentence; text-only anchors have a sentence ID and no audio time. Explicit
unmatched audio intervals are separate gaps. Times are original-source seconds.

The main-narration denominator includes uncertain/unmatched predictions. Held-out
eligibility requires at least 60 distinct declared human-listened sentences,
coverage of beginning/middle/end and at least two chapter-boundary samples.
Development data must use other source sentences/timestamps. Schema checks do not
prove that a human listened, that a chapter label is correct, or that files match.
Do not derive ground truth from the same ASR timings being evaluated.

The owner chose public-domain evaluation samples. Large source files, generated
transcripts, annotation workspaces and completed personal labels remain under
ignored `LocalReports/`; root owner exports are ignored too. Commit source
references and aggregate results only.
