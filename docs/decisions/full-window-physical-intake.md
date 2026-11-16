# T04N full-window physical intake

Status: pure path constructors and native batch intake implemented; measured
results and independent reviews are recorded in the
[assessment report](../reports/t04n-operational-joint-proof.md).
No decoder/audio/native model job is authorized by this document alone.
[Parent contract](operational-joint-proof.md),
[retained source/physical policy](joint-source-physical.md).

## Clock and bounded conversion

Use the exact105 original input windows and every bound ASR decoder word. Reuse
the existing `BookSync/Audio/AudioDecoder.swift` implementation, compiled into an
isolated Mac helper from captured unchanged Core/Audio sources. Do not edit those
live sources or rebuild/overwrite old bound binaries. Its AVAudioFile/Converter
path is the one that established the original transcription clock, including
normal converter priming and4096-frame streaming buffers.

Request the captured original input range. Record the original input rate/length,
requested range, absolute native first/last frames, returned sourceStart and actual
CAF sample count. The existing decoder floors/ceils native endpoint samples,
requires full input coverage, and permits at most2 output frames around its
expected conversion count. Preserve those observed values; do not force output
sample counts onto a10ms boundary or drop transcript words at a fractional tail.
A failed range/coverage check withholds the job; do not shorten it to make it pass.

Require returned sourceStart to equal the captured original input start and to
establish an exact common absolute10ms grid from recorded native frames/rate.
For an integral input rate R Hz and actual first frame F, require
`(100 * F) % R == 0` and use integer origin frame`(100 * F) // R`. Verify R is
exactly integral and positive in the SDK representation. Returned sourceStart and
the captured original start must equal that clock's timestamp; a rounded decimal
rendering of a Double is not proof. Withhold unsupported rate/grid cases; do not
round onto that grid. If the source decoder cannot establish
that identity, withhold the job rather than applying a guessed delay correction.
A generated input/codec/priming check still precedes any public-book conversion.

Write the full bounded mono16kHz float CAF, then convert that already selected CAF
to mono16kHz signed16-bit WAV with pinned FFmpeg. No seek, trim, rate change, silence
insertion or timestamp shift is allowed in this second step. Strip metadata/use
bitexact output; verify the actual WAV header/sample count equals the CAF count
and stream/hash its bounded PCM body. Preserve source media, both conversion
identities and original clock metadata. Pin the exact command and library/build
closure before execution. Float-to-integer sample quantization is not time retiming.

The retained input windows have nominal maximum310 seconds; account explicitly for
the inherited decoder's native-sample/output-frame endpoint quantization when
binding actual sample counts. No entire audiobook is decoded into memory. The
future exact producer must state its finite buffer/sample caps and process bounds
before a job; a nominal duration is not a demonstrated memory guarantee.

## Native frame/path semantics

The acoustic feature path remains the pinned I configuration:16kHz,10ms shift,
25ms window, snip_edges=false, dither0,13 MFCCs, per-utterance mean normalization,
variance normalization=false, splice context3/3 and40x91 LDA, no deltas/pitch/fmllr.
Keep the same final.alimdl and graph/decoder transition-model compatibility checks,
alignment scales/beam/retry settings and silence/lexicon parameters. Full-window
CMVN replaces short-clip context intentionally; no successful-variant search.

For offline/flushed snip_edges=false features at16kHz/10ms, the proposed exact row
rule is `(actualSamples + 80) // 160`. Verify this against installed APIs and actual
generated native feature rows before public audio. It permits a nonmultiple of160
sample count; it does not alter that count. LDA/splicing must preserve these rows.
Retain the observed actual rows/columns and all frame transitions, not just a
self-reported expected count.

Bind the grid to the original audio SHA and integer absolute origin frame.
A relative model frame k is the original absolute frame origin+k. Retain actual
whole phone/frame intervals; no endpoint clipping, interpolation, tolerance padding
or post-alignment boundary update is allowed. Ctm grouping must preserve exactly
the original transition-derived intervals and consume every phone/frame.

Native feature boundary extension and a fractional final sample count do not
establish speech beyond the original input. A whole-unit witness is unavailable
if any word touches relative frame0 or the final feature-row boundary, or if its
actual interval lies outside the original input. Keep all words in the model
sequence and the complete native path; withhold that unit's timing/retirement
support rather than deleting or shifting the word. This is not a quiet result.

## Complete physical constructor inputs and checks

`validate_physical` requires the bound LexicalWindow, actual WAV/CAF sample-count
and clock proof, prepared lexicon and acoustic symbol tables, actual executing
native module/producer/config/model evidence and complete captured raw path.
The caller must authorize these leaves through the exact frozen producer/job/input
closure. A caller-supplied field named complete/compatible is not that evidence.

Check every raw field's numeric/wire type, exact job/audio/window/lexicon identity,
feature equation/dimensions, transition-model phone mapping and actual model/table
compatibility. Every transition ID must map to its declared acoustic phone. Phone
chunks partition ALL feature frames in order, and grouped words partition ALL
phone chunks (including silence). Lexical word IDs/order/count equal every original
ASR word, including opaque context. Each lexical bucket's ENTIRE ordered phone
sequence must equal an exact prepared variant; never strip silence before that
comparison. Preserve I's strict rule: no sil phone may be assigned to a non-epsilon
lexical bucket. Prepared lexical variants exclude sil. Separately conserved
epsilon/wordID0 buckets contain exactly one complete sil phone chunk and receive
no word/unit support. Leading, trailing and interior silence-attachment negatives
and an epsilon/silence conservation positive are required generated guards.
No unknown-word substitution is allowed in this
complete prepared vocabulary. Empty ASR, failed/partial paths and missing evidence
stay explicit unavailable outcomes, never successful quiet or a dropped denominator.

`whole_unit_path` then requires every word of one original native run in consecutive
decoder order, its own original media/observation identity, complete actual phones/
frames, a positive interval and no forced edge or ambiguous placement. An opaque
word between native runs breaks adjacency; an opaque word inside a purported whole
run invalidates that binding. Old ASR ranges remain provenance, never a replacement
physical word boundary. Unqualified units can supply corroborating context only;
a complete forced path does not create source identity or map credit.

## Native lexicon prerequisite and gates

M's exact82016-record prepared lexicon must first be compiled/validated with the
pinned direct Kalpy path. Preserve every old/new entry, variant, probability and
silence/correction value, all word/phone IDs and actual native model compatibility.
Do not equate M's pure backend-planned count with this native compilation.
Prospectively bound the compiled lexicon graph at4000000 states/8000000 arcs,
scan its labels/destinations before native verify, and retain actual counts/bytes.
Native allocation and every worker still need the independently checked300s/2GiB
aggregate sampled-RSS process-group supervisor; graph arithmetic is not a memory
proof. No database/high-level CLI or user-wide config is used. Any MFA import
state/cache must use the same precreated byte-checked owned-scratch rule as M.

Before any generated native API/codec probe or public audio/model job, freeze and
independently review its exact producer, allowed operations, inputs/assets/licenses,
SDK/compiler/runtime/module identity, native configuration, bounded IO, OS denials,
limits, checkpoints/cancellation/recovery and diagnostic policy. Generated probes
cannot silently become real-book jobs. Before public audio, the complete source
facts/lexical roster and actual operational source/path/context/occurrence/boundary/
retirement implementation must pass their separate gates. No prediction/scoring
runs or product-route acceptance follow automatically.

## References and current evidence boundary

Inspected the installed source and existing AudioDecoder/AppleTranscriptionProvider;
no new native job has run. Current official primary references (not exact binary/
source identity proof):

- [AVAudioFile](https://developer.apple.com/documentation/avfaudio/avaudiofile)
  describes sequential PCM buffer IO and framePosition access.
- [AVAudioConverter priming](https://developer.apple.com/documentation/avfaudio/avaudioconverterprimemethod)
  describes normal priming; clock/impulse behavior still needs generated checks.
- [Kaldi frame extraction](https://kaldi-asr.org/doc/feature-window_8cc_source.html)
  supplies the offline non-snipped frame-count rule; installed header declares
  offline flush=true behavior. Native verification remains a prerequisite.
- [FFmpeg options](https://ffmpeg.org/ffmpeg.html#Main-options)
  and [filters](https://ffmpeg.org/ffmpeg-filters.html) inform the prospective format
  conversion. Exact pinned command/sample preservation still needs verification.

## First staged native prerequisite probe

The separate proposed`PhysicalPrototype` worker compiles the exact82016 M
pronunciations into both native lexicon graphs and checks graph/selected transition
models and synthetic MFCC/CMVN/splice/LDA rows. It does not decode media, align a
transcript, construct a physical replacement or score predictions. The closed
source snapshot4 and independently reviewed source reproduction are prerequisites;
bound media/transcript files may be streamed for integrity only. Native execution
still needs exact producer/snapshot approval.

Native`LexiconCompiler.align_fst` inserts its internal`#1`/`#2` word-boundary
labels. Preserve and record these appended table IDs, accepting them only in the
alignment graph; the ordinary lexicon graph and acoustic transition phone mapping
must use the original base phone IDs. Reserved appended word IDs receive no
original decoder-word role. Inspect both complete graphs before either native
verify call; preserve original word-label coverage, probabilities/corrections,
variants and prefix symbol IDs. State/arc caps apply independently to each graph.
Each serialized graph is capped at512MiB; all attempt artifacts at1280MiB.
Read-only final verification of original plus current bounded attempts and their
exact captured/computed identity/completion/cache metadata has a2592MiB union cap;
this does not increase the per-attempt artifact or2GiB sampled-RSS limits.

Preserving raw pronunciation probabilities does not mean the native compiled
cost equals the raw prior's negative logarithm. The unchanged pinned Kalpy0.10.5
compiler replaces a missing prior with1 and floors numeric priors below0.01 to
0.01 before applying`abs(log(p))`; M contains numeric alternatives below that
floor. Retain that inherited rule explicitly, without a custom correction or
alternative search. Record the raw unchanged-value digest, floored-record count,
effective floor, and native tropical-float32 first-word-arc cost digest. Check the
complete first-word-arc cost multisets in both native graphs against every original
record and its native before-silence/non-silence correction rule. This is a
prospective compiled-cost check, not a completed native measurement.

Compare in the declared float32 storage domain. The installed OpenFst
`WeightClass::ToString` calls`WeightToStr`, which prints9 significant digits;
the official [Python extension source](https://www.openfst.org/doxygen/fst/html/pywrapfst_8cc_source.html)
implements floating conversion through that string. A Python Double parsed from
those digits can differ from the exact promoted float32 value while recovering
the identical float32 bits. Convert observed finite readback to float32 before
exact comparison; no numeric tolerance or native weight change is allowed. Keep
a negative differing by exactly one float32 ULP. The producer must also emit only
allowlisted failure phases and an optional numeric synthetic-case ordinal, never
exception text, lexical data or a self-reported successful stage.

The exact synthetic PCM sample lengths are80,81,159,160,161,239,240,241,399,400,401,
15999,16000,16001 and4960001 at16kHz. Use a fixed7-sample float32 PCM pattern;
never select a successful subset. Observe13-column raw MFCC rows before CMVN and
40-column transformed rows, require finite values and the fixed offline row rule,
and retain deterministic matrix digests. These array probes exercise the installed
feature path without codec/Segment/priming/absolute-clock proof. The later generated
native decoder/codec probe remains mandatory before book-audio execution.

Use unchanged300s/2GiB membership-aware supervision, one job at a time, clean
offline/write-restricted owned scratch, full prefix/raw-link/input/code pre/post
checks, actual imported-file bindings and precreated byte-checked owned MFA global
configuration. Preserve every partial attempt; restart the indivisible bounded
probe after interruption. Recompute all native products on cached verification
and compare role/digest sets with the immutable original checkpoint. A separate
parent acceptance receipt requires clean actual supervision and strict diagnostics.
Both worker and parent finalize against expected original AND current artifacts
and the captured/computed original completion/identity bytes, after later artifact
verification. Cached recomputation cannot bless a changed earlier checkpoint.
The inherited LLVM OpenMP23.1.5 policy permits empty stderr or its one exact
64-byte temporary-registration warning, after package/library identity checks;
other diagnostics fail. No stderr suppression or sandbox relaxation is allowed.
Two fresh namespaces and cached recomputations are prospective evidence, subject
to independent execution approval; no physical job follows automatically.

## Separate decoder build and codec fixture gates

The next proposed metadata producer captures the unchanged minimum Core sources
(`AudioTimeRange.swift`,`TranscriptionWindow.swift`), unchanged`AudioDecoder.swift`,
the new isolated helper, generated MP3/M4B fixtures and exact reviewed producer/docs
bytes. It first validates the complete review roster and canonical owned namespace,
retains reviewed byte payloads once, inventories the installed SDK/toolchain, then
rechecks every tree and reviewed input before create-only manifest publication.
This metadata operation imports no compiler/codec/model and executes no Swift.

Use separate hierarchical tree manifests: each at most40000 regular files,10000
raw internal unbroken links,100000 entries,1GiB per regular leaf,4GiB regular bytes
and16MiB serialized inventory. The installed metadata counts are SDK33507 regular/
8190 links/949417470 bytes and toolchain5730 regular/83 links/2883809896 bytes;
these are not yet hashed intake evidence. All observed raw links resolve internally.
Keeping tree manifests separate preserves earlier50000-file/16MiB root-input caps.

The drafted Swift helper describes actual native metadata and calls captured
unchanged AudioDecoder for one exact bound range. It reports integer native frames,
integral rate/length, returned sourceStart/sample count, reopened CAF geometry and
streamed file/Float32 PCM digests. It uses4096-frame reads and64KiB hash buffers;
no entire audiobook is materialized. A pre-cancelled Swift Task checks entry-only
cancellation; do not label it as midstream. Known errors use fixed codes/numeric
system codes without native exception text. The helper remains uncompiled and
unexecuted at this checkpoint.

After exact metadata intake review, a NEW frozen build producer must bind actual
SDK/compiler/frontend/linker/module inputs, fixed target/flags/environment and
owned caches, then obtain independent execution approval before compiling.
Capture the resulting exact binary/libraries/build receipts. A later separate
fixture-execution freeze/review must bind those outputs before native codec work.
Neither metadata capture nor successful compilation alone approves codec execution,
public-book conversion, alignment or a product route. All actual jobs retain
one-group300s/2GiB supervision, offline/write denial checks, strict diagnostics,
integrity/fresh/cache/actual cancellation/recovery and independent result review.
Installed compiler help and the official
[Swift driver guide](https://github.com/swiftlang/swift/blob/main/docs/Driver.md)
inform the build direction; exact invocation remains a separate reviewed artifact.

At the build checkpoint, keep requested endpoint calculations explicit. A separate
AVAudioFile post-seek property may corroborate requested frame placement but is not
observation inside the decoder instance or PCM phase/priming proof. No fixture
measurement is replaced by the helper reporting its own arithmetic.

The isolated build producer accepts one completed build per namespace. It preserves
partial work on cancellation and repeats all three bounded compilation stages on
recovery. It refuses to promote a completed build through a later metadata-only
cache worker, which could otherwise bypass original compilation resource/supervision
evidence. The later fixture binds the original clean parent acceptance, complete
expected artifact/identity/completion set and exact executable/library bytes.
Actual processing-fixture fresh/cache/cancel/recovery obligations remain unchanged.


The prospective fixed-generated fixture now explicitly preserves eight cases per
format and26 native commands: two descriptions,16 decoder cases and8 format-only
WAV conversions. It reuses the inherited two-pulse10ms-energy/.002/30ms onset
criterion on six full/interior/fractional outputs. Four separate relative phase
comparisons cover all6400 samples in both fixed pulse bands, each with nonzero
energy, scan exactly ±160 samples and require unique lag0 plus zero-lag SSE no
more than1e-4 of squared signal energy. These are prospective generated-fixture
criteria, not changed book accuracy/onset/quiet limits or an owner choice. Never
apply the measured lag. This tests cross-seek consistency and coarse source epochs;
it does not establish exact absolute priming, phone/player clocks or route proof.
The later physical producer must retain that distinction and independent gates.
Actual cancellation is tested at a completed first-native checkpoint, not inside
the Swift decoder. Recovery retains original partial artifact/receipt mappings;
cache must bind and revalidate the original clean full fresh parent acceptance.
Native warnings retain all outcomes and withhold compatibility; unexpected root
stderr or failed resource/cleanup supervision withholds job acceptance.

The readiness marker must bind a completely successful first decode/WAV/clock/
pulse checkpoint. Parent revalidation reconstructs all15 original checkpoint leaves
plus its marker; failed/no-WAV readiness is never recovery authority. Every parsed
log/receipt/completion must derive its retained SHA from the same captured byte
payload. Current and historical fresh/cancellation/retention receipt hashes remain
in final pre/post-publication expected unions; a later fresh hash cannot replace
consumed evidence. Generic truncated `probeContractFailed` means harness-level
no-PCM rejection only, not a proven codec-corruption detection result.


After failed generated codec freeze1, the proposed conversion diagnostic rule is
narrowly revised before any new job: same original sources/ranges/commands/limits/
thresholds, preserved old stop, and independent same-capture finalized mono16k
Float32LE CAF header/finite-payload/native hashes/count BEFORE conversion, then
actual WAV format/count. Only that conversion role may recognize empty stderr or
the exact ordered once-only ASCII bitrate-duration-estimate + mono-layout pair,
with fixed input0/stream0/pcm_f32le and bounded hex address envelopes. Retain raw
stderr/hash and reject every unknown/extra/reordered/repeated/malformed diagnostic.
Our timing authority does not use those guesses; do not claim FFmpeg itself never
uses them. Its tagged upstream source explains why normal finalized constant-PCM
CAF without a packet table/layout can emit them; this is not exact conda-build
source attestation. This prospective exception requires new guards, exact review,
freeze and execution approval; no old failed result is promoted or rerun in place.


A completion return must be an immutable snapshot of the exact serialized body
and its SHA. Never reserialize a dictionary that aliases a mutable final-check
ledger: adding completion/identity verification entries after publication cannot
change the returned publication fact. Codec freeze2's valid child observations
are retained but its wrong reported digest is refused; no acceptance is repaired
in place. New actual-worker versus saved-publication guards and a fresh reviewed
freeze/execution are required. Source/range/codec/phase/accuracy/resource policies
remain unchanged by this receipt-only fix.

The next prospective integer word-boundary intake uses the lower native lattice
APIs. It preserves the complete original ASR word sequence, including opaque
words, and rejects missing exact prepared IDs before graph compilation (the
wrapper otherwise substitutes an unknown word). The model worker consumes only
the original authorized lexical projection and audio/window identities. Rebuild
the large genuine source snapshot separately, then rejoin the exact raw path to
it before any physical source support; combined source/model memory is unproven.

Do not use the high CTM/TextGrid wrapper, which can adjust final boundaries, or
force a nonlinear lattice through a best path. A native success alone is
insufficient: the integer word extractor can omit a nonempty final transition
string. Before invoking it, independently prove a single acyclic path visiting
every serialized state, equal word labels, empty final string, exact ordered
transition/frame conservation and all original words. Its integer vectors must
then agree exactly; every word boundary must coincide with complete native
SplitToPhones chunks. Epsilon silence stays explicit. Unsupported representations
withhold support; they do not prove physical ambiguity.

The pinned wrapper exposes only partial_word_label, reorder and max_expand.
Prospective values are0,true,10; the expansion formula is1000+10 times observed
initial states, not an arc/RAM guarantee. Native String() exposes a vector without
a pre-copy length accessor, so use fresh owned native Write files and a bounded
same-capture binary parser. Pin vector/version2/compactlattice44, little-endian
widths and supported flags; derive arc totals from state records rather than the
header's default zero. Apply finite state/arc/string/total-work caps and remaining-
byte checks before allocation. Worker RLIMIT_FSIZE64MiB is per-file protection;
aggregate output and existing300s/2GiB native construction supervision still apply.
A separately frozen generated API probe must establish actual serialization,
effective option fields and integer return behavior before public audio. Passing
that small probe would not validate model-dependent word alignment or authorize
the full-window producer. See the pinned
[wrapper bindings](https://raw.githubusercontent.com/mmcauliffe/kalpy/v0.10.5/extensions/lat/lat.cpp)
and upstream [integer extractor](https://kaldi-asr.org/doc/lattice-functions_8cc_source.html).

After the accepted first full-window pilot, a separately reviewed batch may reuse
fixed model/lexicon/compiler owners within12 predetermined groups of at most10
original windows. Preserve all105 windows in original roster order, each complete
word/opaque sequence, range, fresh waveform/Utterance/CMVN/features and graph.
Release per-window objects before the next; group membership grants no new
source or acoustic adjacency. Validate fixed configuration before and after use.
Keep300s/2GiB per supervised group,64MiB per file,128MiB per window and16MiB
additional worker metadata; parent metadata is separately bounded16MiB per leaf/
128MiB per group. Cancelled decoded leaves count against their window allowance.
Earlier windows stay provisional until the entire group and final custody pass.
The one predeclared decode/CAF/WAV/clock cancellation before model setup permits
fresh-path recovery only after validated shutdown and complete partial custody.
No unexpected failure permits another attempt, regrouping, pruning or limit raise.
Two complete fresh namespaces precede two integrity-only cached verifications;
caches retain original native commands/resource/supervision and all historical
receipts. Compare every window's complete nested outcome/product roster before
run2 acceptance and during later history/cache restoration, retaining the original
run1 acceptance and completion hashes. Compare deterministic clock/CAF/WAV facts
separately from fully retained execution diagnostics containing process addresses.
Freeze exact stage-specific semantic products and all49 conditional
jobs before execution. Full predictions/source proof/accuracy/phone gates remain.
