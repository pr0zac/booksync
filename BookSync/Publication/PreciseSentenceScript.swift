import BookSyncPublication
import Foundation

/// Resolves exact DOM addresses without changing publication Text nodes.
/// Readium's quote-based decorations cannot disambiguate every repeated passage.
enum PreciseSentenceScript {
    private struct Payload: Encodable {
        let href: String
        let originalText: String
        let source: DOMTextSpan
        let imageLetters: [ImageLetterContribution]
        let imageLetterAttribute = DropCapImagePolicy.attribute
        let excludedTags: [String] = PublicationTextPolicy.excludedTags
        let excludedEPUBTypes: [String] = PublicationTextPolicy.excludedEPUBTypes
    }

    enum ReaderOperation { case select, navigate, checkStart }

    static func make(sentence: IndexedSentence, scroll: Bool, follow: Bool = true, query: Bool = false,
                     compareHighlight: Bool = false, readerOperation: ReaderOperation? = nil, selectionToken: UUID? = nil) throws -> String {
        let value = Payload(href: sentence.href, originalText: sentence.originalText, source: sentence.source, imageLetters: sentence.imageLetters)
        let payload = String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
        return #"""
        (() => {
            const p = \#(payload);
            const fail = reason => ({ok: false, reason});
            const path = '/' + decodeURIComponent(p.href).replace(/^\/+/, '');
            if (!decodeURIComponent(location.pathname).endsWith(path)) return fail('resource');
            if (!globalThis.CSS?.highlights || typeof Highlight !== 'function') return fail('highlight-support');
            function point(value) {
                if (!Number.isInteger(value.textNodeIndex) || value.textNodeIndex < 0 ||
                    !Number.isInteger(value.utf16Offset) || value.utf16Offset < 0) return null;
                const parent = document.querySelector(value.cssSelector), node = parent?.childNodes[value.textNodeIndex];
                if (!node) return null;
                const kind = value.kind || 'text';
                if (kind === 'text') {
                    if (node.nodeType !== Node.TEXT_NODE || value.utf16Offset > node.length) return null;
                    return {node, offset: value.utf16Offset};
                }
                if (!['beforeNode', 'afterNode'].includes(kind) || value.utf16Offset !== 0 ||
                    node.nodeType !== Node.ELEMENT_NODE || node.localName !== 'img') return null;
                return {node: parent, offset: value.textNodeIndex + (kind === 'afterNode' ? 1 : 0), image: node};
            }
            const start = point(p.source.start), end = point(p.source.end);
            if (!start || !end) return fail('node');
            const range = document.createRange();
            range.setStart(start.node, start.offset);
            range.setEnd(end.node, end.offset);
            function excluded(element) {
                const types = (element.getAttribute('epub:type') || '').split(/\s+/u);
                return p.excludedTags.includes(element.localName?.toLowerCase()) || element.hasAttribute('hidden') ||
                    element.getAttribute('aria-hidden')?.toLowerCase() === 'true' || types.some(t => p.excludedEPUBTypes.includes(t));
            }
            if (\#(readerOperation == .select ? "true" : "false")) {
                const selected = getSelection();
                if (!selected || selected.rangeCount !== 1 || selected.isCollapsed) return fail('selection');
                const live = selected.getRangeAt(0);
                const side = range.comparePoint(live.startContainer, live.startOffset);
                if (side !== 0) return {ok: false, side};
                if (range.comparePoint(live.endContainer, live.endOffset) !== 0) {
                    const end = range.cloneRange(), begin = live.cloneRange();
                    end.collapse(false); begin.collapse(true);
                    if (end.compareBoundaryPoints(Range.START_TO_START, begin) === 0) return {ok: false, side: 1};
                    return fail('selection');
                }
                for (const endpoint of [live.startContainer, live.endContainer]) {
                    for (let n = endpoint.nodeType === Node.ELEMENT_NODE ? endpoint : endpoint.parentElement; n; n = n.parentElement) {
                        if (excluded(n)) return fail('excluded-selection');
                    }
                }
                const fragment = live.cloneContents();
                if ([...fragment.querySelectorAll('*')].some(excluded) ||
                    (!fragment.textContent.trim() && !fragment.querySelector('img[' + p.imageLetterAttribute + ']'))) return fail('excluded-selection');
                if (![...live.getClientRects()].some(r => r.width > 0 && r.height > 0 && r.right > 0 && r.left < innerWidth &&
                      r.bottom > 0 && r.top < innerHeight)) return fail('viewport');
            }
            const seenImages = new Set();
            for (const letter of p.imageLetters) {
                const a = point(letter.source.start), b = point(letter.source.end);
                if (letter.source.start.kind !== 'beforeNode' || letter.source.end.kind !== 'afterNode' ||
                    !a?.image || a.image !== b?.image || a.node !== b.node || b.offset !== a.offset + 1 ||
                    !/^[A-Za-z]$/u.test(letter.character) || a.image.getAttribute('alt') !== letter.character ||
                    a.image.getAttribute(p.imageLetterAttribute) !== letter.character || seenImages.has(a.image) ||
                    range.comparePoint(a.node, a.offset) !== 0 || range.comparePoint(b.node, b.offset) !== 0) return fail('image-source');
                seenImages.add(a.image);
                if (!a.image.complete || a.image.naturalWidth <= 0 || a.image.naturalHeight <= 0) return fail('image-unavailable');
                const rect = a.image.getBoundingClientRect();
                if (rect.width <= 0 || rect.height <= 0) return fail('image-visibility');
                for (let n = a.image; n; n = n.parentElement) {
                    const style = getComputedStyle(n);
                    if (n.hasAttribute('hidden') || n.getAttribute('aria-hidden')?.toLowerCase() === 'true' ||
                        style.display === 'none' || style.visibility !== 'visible' || Number(style.opacity) <= 0 ||
                        style.contentVisibility === 'hidden') return fail('image-visibility');
                }
            }
            let semantic = '', projectedLetters = [];
            function semanticText(node) {
                if (node.nodeType === Node.TEXT_NODE) { semantic += node.data; return; }
                if (node.nodeType === Node.ELEMENT_NODE) {
                    const tag = node.localName?.toLowerCase();
                    if (excluded(node)) return;
                    if (tag === 'br') { semantic += '\n'; return; }
                    if (tag === 'img' && node.hasAttribute(p.imageLetterAttribute)) {
                        const character = node.getAttribute(p.imageLetterAttribute);
                        projectedLetters.push({character, utf16Offset: semantic.length}); semantic += character; return;
                    }
                }
                for (const child of node.childNodes) semanticText(child);
            }
            const normalized = text => text.replace(/\s+/gu, ' ').trim();
            semanticText(range.cloneContents());
            if (projectedLetters.length !== p.imageLetters.length || projectedLetters.some((v,i) =>
                v.character !== p.imageLetters[i].character || v.utf16Offset !== p.imageLetters[i].utf16Offset)) return fail('image-source');
            if (normalized(semantic) !== normalized(p.originalText)) return fail('text');
            if (\#(readerOperation == .select ? "true" : "false")) {
                const token = '\#(selectionToken?.uuidString ?? "")';
                if (token) document.__bookSyncPendingSentence = {token, range};
                return {ok: true, reason: 'selection'};
            }
            if (\#(compareHighlight ? "true" : "false")) {
                const current = CSS.highlights.get('booksync-current');
                const shown = current && [...current][0];
                return {ok: !!shown && shown.startContainer === range.startContainer && shown.startOffset === range.startOffset &&
                    shown.endContainer === range.endContainer && shown.endOffset === range.endOffset, reason: 'comparison'};
            }
            if (\#(readerOperation == .checkStart ? "true" : "false")) {
                const r = [...range.getClientRects()].find(r => r.width > 0 && r.height > 0);
                return {ok: !!r && r.right > 0 && r.left < innerWidth && r.bottom > 0 && r.top < innerHeight};
            }
            if (\#(query ? "true" : "false")) {
                const rects = [...range.getClientRects()].filter(r => r.width > 0 && r.height > 0);
                for (const image of seenImages) rects.push(image.getBoundingClientRect());
                const fits = rects.length > 0 && rects.every(r => r.left >= -1 && r.top >= -1 && r.right <= innerWidth + 1 && r.bottom <= innerHeight + 1);
                return fits ? {ok: true, reason: 'visible'} : fail('viewport');
            }
            if (\#(readerOperation != .navigate ? "true" : "false")) {
                let style = document.getElementById('booksync-highlight-style');
                if (!style) {
                    style = document.createElementNS('http://www.w3.org/1999/xhtml', 'style');
                    style.id = 'booksync-highlight-style';
                    style.textContent = '::highlight(booksync-current) { background-color: #ffdc4d; color: #151515; }';
                    document.head.appendChild(style);
                }
                CSS.highlights.set('booksync-current', new Highlight(range));
            }
            const rect = range.getClientRects()[0];
            if (!rect || !rect.width) return fail('geometry');
            if (!\#(follow ? "true" : "false")) return {ok: true, reason: 'resolved'};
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
