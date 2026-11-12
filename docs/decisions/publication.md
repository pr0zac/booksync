# T02 publication locations and rendering

Status: T02 acceptance passed on Mac, simulator, and the physical iPhone 15 Pro
running iOS 27.2. The task commit records the final independent review outcome.

## Chosen boundaries

- `BookSyncPublication` is a platform-independent Swift package product using
  pinned SwiftSoup 2.14.4 and the system English `NLTokenizer`. It contains source
  extraction, sentence/word indexing, canonical HTML transformation, and immutable
  Codable source records. It can be tested on Mac without the iOS navigator.
- `PublicationSession` owns a Readium publication and its index. `PublicationLoader`
  opens local EPUBs with a file-only resource factory and EPUB-only parser.
- The current app still opens its empty library screen. T02's hosted integration
  tests mount real navigators over bundled synthetic EPUBs. Production file-picker
  import, the reading UI, gesture wiring, and persisted progress are later tasks.
- The owner supplied a private matching EPUB/MP3 pair under ignored `PrivateMedia/`.
  T02 fixtures contain only original synthetic text. Private book text and media
  do not enter fixtures, source control, or test logs.

## Source coordinate contract

An `IndexedSentence` contains an ID, resource HREF, original semantic text, a DOM
start/end span, and normalized words with their own DOM spans. A `DOMTextPoint`
contains the parent CSS selector, index in the parent's **childNodes** array
(including element/comment siblings), and a UTF-16 character offset into the
selected Text node. End offsets are exclusive.

The coordinates refer to the canonical transformed DOM served by this app, not
ZIP byte offsets, rendered page numbers, or normalized matching-string offsets.
The original EPUB bytes remain unchanged. Transform/index schema version 1 and
the SHA-256 source-file fingerprint scope deterministic sentence identities;
changing a file, resource, or source span changes the identity.

The collector walks each block once, retains original text-node runs, excludes
executable/non-prose and explicitly hidden subtrees, and represents `<br>` as a
semantic newline. Its segmentation view coalesces whitespace because the system
sentence tokenizer treats source newlines as boundaries. A reversible UTF-16
boundary map translates that segmentation back to source runs. Matching folds
case/diacritics/width and typographic apostrophes in word values only; it preserves
the original sentence and node coordinates. Run lookup uses binary search.

Reader restore/layout operations must use this source identity. Font, page size,
orientation, and theme are not inputs to the ID. T05 will version and validate
persisted artifacts; Codable round trips here establish representation, not
permission to trust arbitrary imported JSON.

## Why a precise rendering bridge

The pinned Readium JavaScript decoration/navigation resolver uses text quotes
and a containing CSS selector. Repeated occurrences within one container can be
ambiguous. The app's adapter first asks Readium to load the resource, then resolves
the stored DOM endpoints and uses the CSS Custom Highlight API without splitting
or wrapping publisher Text nodes. It snaps the resulting range into the active
viewport and publishes an explicit user anchor only after successful resolution.

The adapter checks document/resource identity, exact semantic text, node type,
offset bounds, and visible geometry. Newer navigation requests cancel stale
completions. Native viewport callbacks alone are not reading-progress events.
Explicit page controls use `turnPage(forward:in:)`; its callback carries a coarse
Readium locator and only follows successful user intent. Request identity and
cancellation are rechecked after awaited locator resolution. Resolving the first
fully visible sentence and wiring the complete reading gestures remain T09.
The toolkit's coarse first-visible locator can remain the same across a page
turn, so integration tests measure actual scroll movement separately.

## Canonical rendering and privacy

The publication's container transforms HTML before both indexing and serving it.
The transformer removes publication scripts, frames, redirects, base elements,
and event attributes. Its CSP denies scripts, network connections, media, frames,
and forms; only local `readium:` resources, permitted inline styles, and image/font
data resources are allowed. This keeps Readium's own injected code and assets
usable. External link requests are handled without opening another application.

XHTML serialization uses XML-compatible entities and preserves text-node
whitespace. Line-ending normalization must cover both literal CR/CRLF and numeric
character references after serialization so browser XML normalization cannot
shift later offsets. These offsets always describe the served canonical text.

Readium trace logging includes evaluated JavaScript, which can contain sentence
text. The app does not enable Readium logging; keep it disabled for private books.
Diagnostics should contain IDs, result codes, and aggregate measurements only.

Current prototype budgets: 64 MiB compressed input, 10,000 archive entries,
64 MiB declared per-entry size, 256 MiB total declared uncompressed size, 4 MiB
HTML, 100,000 parsed nodes, and depth below 128. Unsupported encoding/layout or
unresolvable source returns an error. The prototype decodes UTF-8 HTML only.
Transactional file grants/import validation and user-facing limits belong to T06;
this prototype is not a completed general importer.

## Verification evidence

- Pure source tests cover Unicode/combining marks, original whitespace, inline
  markup, repeated sentences, stable identities, JSON round trips, nested blocks,
  active-content removal, and valid XHTML.
- The first implementation returned no sentences and failed the source assertions.
  A line-wrapped paragraph then exposed incorrect sentence splitting; whitespace
  segmentation with reversible offsets fixed that failure.
- The native adapter stub failed with `unsupportedFixture`, establishing that its
  integration test requires real publication loading/rendering.
- Independent preliminary review found the `<br>`/hidden-inline semantic-range
  mismatch and a CRLF offset risk. The bridge now shares extraction exclusions
  and compares semantic text, including virtual line breaks. The sanitizer
  normalizes line endings both before parsing and after entity decoding and
  serialization. The encoded-CRLF regression failed at offset 8 before the fix and
  passes at the browser's offset 7 afterward.
- Pure SwiftPM verification (`T02-EncodedCRLFGreen.log`) passed all eight publication
  tests and both core tests. The invalid-interval case has ten arguments and the
  canonical-line-ending case has two arguments. XHTML XMLParser checks include
  nonbreaking spaces and accents.
- Native runs showed why coarse block locators and range resolution alone are
  insufficient visual evidence. Screenshot inspection exposed an incorrect font
  unit: this pinned Readium version takes a scale (`1.0`, `1.75`), not a percentage
  (`100`, `175`). `CSSPercentLength` multiplies the scale by 100. Regression checks
  now require normal-size preferences and a reasonable rendered base font.
  Page tests measure scroll displacement and reach the actual viewport boundary;
  the adapter confirms movement before emitting a user page event.
- Both generated EPUB fixtures regenerate byte-for-byte from the included
  generator. Fixture screenshots contain only synthetic text and are attached
  to native test results, not collected from the owner's library.
- Complete hosted simulator suite (`T02-SimulatorAcceptance.xcresult`): **11 tests
  passed, 0 failed, 0 skipped**, including both EPUB parameter cases, on iPhone 18
  Pro simulator / iOS 27.2. This compiles the app and runs all pure and rendering
  suites. Native assertions cover exact repeated occurrences, inline ranges,
  line-break/hidden-text projections, literal and encoded line endings, publisher
  script suppression, user page movement, failed boundary events, font reflow,
  actual UIKit landscape/portrait rotation, and restoration into a fresh session.
- Visually inspected all four exported WKWebView screenshots from the earlier
  `T02-SimulatorFinal3.xcresult` run:
  EPUB 2/3 portrait each highlight the second `Repeat.` occurrence; landscape
  each highlights the second final `The lantern glowed.` paragraph. Text and
  highlights are readable and visible after reflow.
- The font regression (`T02-FontScaleRed.xcresult`) failed specifically on
  `navigator.settings.fontSize` being `100.0` rather than `1.0`; the full run above
  passes with the corrected units. Earlier native failures and an intentionally
  cancelled diagnostic run are not acceptance evidence.
- Complete physical-phone suite (`T02-DeviceAcceptance.xcresult`): **11 tests passed,
  0 failed, 0 skipped** on iPhone 15 Pro / iOS 27.2. Both EPUB versions highlight
  and restore the selected occurrence, including after actual scene rotation and
  reopening. All four final native reader-view PNGs were visually inspected:
  portrait highlights the second `Repeat.`; landscape highlights the second final
  `The lantern glowed.` paragraph. The phone was reconnected and unlocked before
  this run; its earlier disconnected state is resolved.
- Physical diagnostics revealed stale/blank `WKWebView.takeSnapshot` output even
  while the target range was visible before and after capture. Animation-frame
  waits alone did not consistently fix that API's output. The final helper uses
  UIKit `drawHierarchy(afterScreenUpdates: true)` over the native reader, checks
  its success Boolean, and retains the pre/post range visibility assertions.
  It captures only the generated fixture view, not the phone's entire display.
  Production navigation was unchanged by this diagnostic work.
- Independent reviews covered code, tests, dependencies, configuration, privacy,
  and documentation. Material findings were fixed and re-reviewed. The final
  staged review and acceptance outcome are recorded in the T02 commit message.

Reproduce the hosted checks with the simulator test command in `README.md`, using
`-onlyUsePackageVersionsFromResolvedFile` and a fresh `-resultBundlePath`. For a
connected physical phone, select its Xcode destination and omit
`CODE_SIGNING_ALLOWED=NO`; local signing configuration applies to both targets.
Run the same suite and inspect its synthetic fixture screenshot attachments.
Export screenshots using:

```sh
xcrun xcresulttool export attachments --path "$BOOKSYNC_RESULT_BUNDLE" \
  --output-path LocalReports/PublicationScreenshots --filter '*.png'
```

No private book was used for the synthetic rendering proof. General import,
reader gestures, first-fully-visible-sentence selection, and persisted reading
sessions remain later tasks; this acceptance establishes the publication adapter.

Primary references: the pinned Readium
[content guide](https://github.com/readium/swift-toolkit/blob/3.11.1/docs/Guides/Content.md),
[DOM range model](https://github.com/readium/swift-toolkit/blob/3.11.1/Sources/Shared/Publication/Extensions/HTML/DOMRange.swift),
and [quote resolver](https://github.com/readium/swift-toolkit/blob/3.11.1/Sources/Navigator/EPUB/Scripts/src/utils.js).
Local source inspection and compiler/runtime checks take precedence over examples
whose SDK signatures differ from the pinned version.
