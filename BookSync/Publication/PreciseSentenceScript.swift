import BookSyncPublication
import Foundation

/// Resolves exact DOM addresses without changing publication Text nodes.
/// Readium's quote-based decorations cannot disambiguate every repeated passage.
enum PreciseSentenceScript {
    private struct Payload: Encodable {
        let href: String
        let originalText: String
        let source: DOMTextSpan
        let excludedTags: [String] = PublicationTextPolicy.excludedTags
        let excludedEPUBTypes: [String] = PublicationTextPolicy.excludedEPUBTypes
    }

    static func make(sentence: IndexedSentence, scroll: Bool) throws -> String {
        let value = Payload(href: sentence.href, originalText: sentence.originalText, source: sentence.source)
        let payload = String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
        return #"""
        (() => {
            const p = \#(payload);
            const fail = reason => ({ok: false, reason});
            const path = '/' + decodeURIComponent(p.href).replace(/^\/+/, '');
            if (!decodeURIComponent(location.pathname).endsWith(path)) return fail('resource');
            if (!globalThis.CSS?.highlights || typeof Highlight !== 'function') return fail('highlight-support');
            function point(value) {
                const node = document.querySelector(value.cssSelector)?.childNodes[value.textNodeIndex];
                if (!node || node.nodeType !== Node.TEXT_NODE || value.utf16Offset > node.length) return null;
                return node;
            }
            const start = point(p.source.start), end = point(p.source.end);
            if (!start || !end) return fail('node');
            const range = document.createRange();
            range.setStart(start, p.source.start.utf16Offset);
            range.setEnd(end, p.source.end.utf16Offset);
            function semanticText(node) {
                if (node.nodeType === Node.TEXT_NODE) return node.data;
                if (node.nodeType === Node.ELEMENT_NODE) {
                    const tag = node.localName?.toLowerCase();
                    const types = (node.getAttribute('epub:type') || '').split(/\s+/u);
                    if (p.excludedTags.includes(tag) || node.hasAttribute('hidden') ||
                        node.getAttribute('aria-hidden')?.toLowerCase() === 'true' ||
                        types.some(t => p.excludedEPUBTypes.includes(t))) return '';
                    if (tag === 'br') return '\n';
                }
                return [...node.childNodes].map(semanticText).join('');
            }
            const normalized = text => text.replace(/\s+/gu, ' ').trim();
            if (normalized(semanticText(range.cloneContents())) !== normalized(p.originalText)) return fail('text');
            let style = document.getElementById('booksync-highlight-style');
            if (!style) {
                style = document.createElementNS('http://www.w3.org/1999/xhtml', 'style');
                style.id = 'booksync-highlight-style';
                style.textContent = '::highlight(booksync-current) { background-color: #ffdc4d; color: #151515; }';
                document.head.appendChild(style);
            }
            CSS.highlights.set('booksync-current', new Highlight(range));
            const rect = range.getClientRects()[0];
            if (!rect || !rect.width) return fail('geometry');
            if (\#(scroll ? "true" : "false")) {
                document.scrollingElement.scrollTo({top: rect.top + scrollY, behavior: 'instant'});
            } else {
                const left = Math.floor((rect.left + scrollX) / innerWidth) * innerWidth;
                document.scrollingElement.scrollTo({left, top: 0, behavior: 'instant'});
            }
            const visible = range.getClientRects()[0];
            if (!visible || visible.right <= 0 || visible.left >= innerWidth || visible.bottom <= 0 || visible.top >= innerHeight) return fail('viewport');
            return {ok: true, reason: 'resolved'};
        })()
        """#
    }
}
