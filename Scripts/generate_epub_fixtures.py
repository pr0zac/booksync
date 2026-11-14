"""Generate deterministic, original-text EPUB 2/3 fixtures. No private media."""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED, ZIP_STORED

DESTINATION = Path(__file__).resolve().parents[1] / "BookSyncTests/Fixtures/EPUB"


def generate(version: int) -> None:
    title = f"BookSync Source Mapping EPUB {version}"
    filler = "".join(
        f'<p>A lantern marked the quiet path number <em>{i}</em>. The river flowed beside the path.</p>'
        for i in range(80)
    )
    one = f'''<h1>First Chapter</h1>
<p id="unicode">A 🌙 café. The <em>lantern</em> glowed. Repeat. Repeat.</p>
<p id="linebreak">One<br/>two.</p><p id="hidden">Before <span hidden="hidden">omitted </span>after.</p>
<p id="crlf">First.\r\nSecond.</p>
<p id="encoded-crlf">Encoded first.&#13;&#10;Encoded second.</p>
<p id="spaces">Quietly,\n   the <strong>silver</strong> bird&#160;returned.</p>
{filler}<p id="again-a">The lantern glowed.</p><p id="again-b">The lantern glowed.</p>
<p id="dropcap"><span>\n<img id="letter" alt="W" src="letter.svg" style="width:2em;height:2em;vertical-align:baseline"/></span><!-- original comment -->HEN the blue lantern glowed. A café 🌙 gleamed.</p>'''
    two = '''<h1>Last Chapter</h1><p id="destination">After many pages, the silver bird returned.</p>
<p id="decomposed">Café\n   returned.</p><p>Only the ebook contains this sentence.</p>'''

    def xhtml(body: str) -> str:
        return f'''<?xml version="1.0" encoding="utf-8"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" lang="en">
<head><title>{title}</title><meta http-equiv="refresh" content="0;url=https://example.invalid/blocked"/></head>
<body><script type="text/javascript">window.publisherScriptExecuted=true;</script>{body}</body></html>'''

    nav_item = ('<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>'
                if version == 3 else '<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>')
    modified = '<meta property="dcterms:modified">2026-11-12T00:00:00Z</meta>' if version == 3 else ''
    spine_attributes = ' toc="ncx"' if version == 2 else ''
    files = {
        'mimetype': 'application/epub+zip',
        'META-INF/container.xml': '''<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="EPUB/package.opf" media-type="application/oebps-package+xml"/></rootfiles></container>''',
        'EPUB/package.opf': f'''<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="{version}.0" unique-identifier="uid"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="uid">urn:booksync:fixture:{version}</dc:identifier><dc:title>{title}</dc:title><dc:language>en</dc:language>{modified}</metadata><manifest><item id="one" href="one.xhtml" media-type="application/xhtml+xml"/><item id="two" href="two.xhtml" media-type="application/xhtml+xml"/><item id="letter" href="letter.svg" media-type="image/svg+xml"/>{nav_item}</manifest><spine{spine_attributes}><itemref idref="one"/><itemref idref="two"/></spine></package>''',
        'EPUB/one.xhtml': xhtml(one),
        'EPUB/two.xhtml': xhtml(two),
        'EPUB/letter.svg': '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80" viewBox="0 0 80 80"><text x="1" y="65" font-family="serif" font-size="72">W</text></svg>',
    }
    if version == 3:
        files['EPUB/nav.xhtml'] = xhtml('<nav epub:type="toc"><ol><li><a href="one.xhtml">First Chapter</a></li><li><a href="two.xhtml">Last Chapter</a></li></ol></nav>')
    else:
        files['EPUB/toc.ncx'] = '''<?xml version="1.0"?><ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1"><head><meta name="dtb:uid" content="urn:booksync:fixture:2"/></head><docTitle><text>Source Mapping</text></docTitle><navMap><navPoint id="one" playOrder="1"><navLabel><text>First Chapter</text></navLabel><content src="one.xhtml"/></navPoint><navPoint id="two" playOrder="2"><navLabel><text>Last Chapter</text></navLabel><content src="two.xhtml"/></navPoint></navMap></ncx>'''
    DESTINATION.mkdir(parents=True, exist_ok=True)
    with ZipFile(DESTINATION / f'SourceMapping{version}.epub', 'w') as archive:
        for name, content in files.items():
            info = ZipInfo(name, (2026, 11, 12, 0, 0, 0))
            info.compress_type = ZIP_STORED if name == 'mimetype' else ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            archive.writestr(info, content.encode('utf-8'))


if __name__ == '__main__':
    for version in (2, 3):
        generate(version)
