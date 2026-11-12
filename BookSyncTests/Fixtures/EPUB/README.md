# Source-mapping fixtures

`SourceMapping2.epub` and `SourceMapping3.epub` contain original synthetic text
created for BookSync. They contain no copyrighted book excerpts or private media.
They may be redistributed and modified with this project.

Regenerate deterministically with `python3 Scripts/generate_epub_fixtures.py`.
The fixtures exercise EPUB 2/3, multiple chapters, inline markup, surrogate pairs,
decomposed accents, source whitespace, repeated sentences/paragraphs, long paginated
content, and ebook-only prose. A publisher script and redirect target the reserved
`example.invalid` domain to verify that sanitization runs before rendering.
