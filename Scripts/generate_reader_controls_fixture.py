"""Build the original BookSync Reader Controls EPUB, with fixed ZIP metadata."""
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo


def generate(destination):
    def xhtml(content):
        return f'''<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" lang="en">
<head><title>Reader Controls</title></head><body>{content}</body></html>'''

    passage = 'The <em>café</em> lantern shines.'
    filler = ''.join(f'<p>Along the river, marker {i} stood beside a stone.</p>' for i in range(50))
    files = {
        'mimetype': 'application/epub+zip',
        'META-INF/container.xml': '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container" version="1.0"><rootfiles><rootfile full-path="EPUB/package.opf" media-type="application/oebps-package+xml"/></rootfiles></container>',
        'EPUB/package.opf': '''<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">urn:booksync:reader-controls</dc:identifier>
<dc:title>BookSync Reader Controls</dc:title><dc:language>en</dc:language><meta property="dcterms:modified">2026-11-17T00:00:00Z</meta></metadata>
<manifest><item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
<item id="one" href="one.xhtml" media-type="application/xhtml+xml"/><item id="two" href="two.xhtml" media-type="application/xhtml+xml"/></manifest>
<spine><itemref idref="one"/><itemref idref="two"/></spine></package>''',
        'EPUB/nav.xhtml': xhtml('''<nav epub:type="toc"><ol><li><span>Part One</span><ol>
<li><a href="one.xhtml">River Walk</a></li><li><a href="one.xhtml#bend%27s">Lantern Bend</a></li>
</ol></li><li><a href="two.xhtml#home">Homecoming</a></li></ol></nav>'''),
        'EPUB/one.xhtml': xhtml(f'''<h1>River Walk</h1><p id="first">{passage}</p>{filler}
<h2 id="bend's" style="break-before:column">Lantern Bend</h2><p id="second">{passage}</p><p id="next">The boat came home.</p>{filler}'''),
        'EPUB/two.xhtml': xhtml('<h1 id="home">Homecoming</h1><p>At last the river was still.</p>'),
    }
    with ZipFile(destination, 'w') as archive:
        for name, content in files.items():
            entry = ZipInfo(name, (2026, 11, 17, 0, 0, 0))
            entry.compress_type = ZIP_STORED if name == 'mimetype' else ZIP_DEFLATED
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, content.encode('utf-8'))


if __name__ == '__main__':
    generate(Path(__file__).resolve().parents[1] / 'BookSyncTests/Fixtures/EPUB/ReaderControls.epub')
