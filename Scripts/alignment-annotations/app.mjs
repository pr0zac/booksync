import {validateAnswer, makeLabelSet, partitionDraftAnswers, targetPreview, reservePlan} from './model.mjs';

const $ = id => document.getElementById(id);
const state = {dataset:null, pair:null, sentences:[], tasks:[], position:0, selected:null, answers:{}, pending:{}, forms:{}, reserveConsumed:{}, clipEnd:null, storageAvailable:true};
let previews = null, previewError = '';
let activePlayer = 'audio';
const players = () => [$('audio'),$('previewShort'),$('previewContext')];
const normalized = text => text.normalize('NFKD').replace(/\p{M}/gu,'').replaceAll('’',"'").toLowerCase();
const say = (message,error=false) => {
  const text = message + (state.storageAvailable ? '' : ' Browser autosave is unavailable. Download a draft backup before closing this tab.');
  $('status').textContent = text; $('saveStatus').textContent = text;
  $('saveStatus').dataset.kind = error ? 'error' : 'info';
  if (error) { $('saveStatus').scrollIntoView({block:'nearest'}); $('saveStatus').focus({preventScroll:true}); }
};
const task = () => state.tasks[state.position];
const answers = () => state.answers[state.pair.id] ??= {};
const pending = () => state.pending[state.pair.id] ??= {};
const forms = () => state.forms[state.pair.id] ??= {};
const consumed = () => state.reserveConsumed[state.pair.id] ??= [];
const retainedReserveIDs = () => [...consumed(),...Object.keys(pending()),...Object.keys(forms())];
function retainReserveTask() {
  if (!state.pair?.reservePlan || !task() || consumed().includes(task().id)) return false;
  consumed().push(task().id); return true;
}
const timestamp = value => `${Math.floor(value / 3600)}:${String(Math.floor(value / 60) % 60).padStart(2,'0')}:${(value % 60).toFixed(3).padStart(6,'0')}`;
const guarded = fn => async (...args) => { try { await fn(...args); } catch(error) { say(error.message,true); } };

function download(value, name) {
  const url = URL.createObjectURL(new Blob([JSON.stringify(value,null,2)],{type:'application/json'}));
  const link = document.createElement('a'); link.href = url; link.download = name; link.click();
  setTimeout(() => URL.revokeObjectURL(url),1000);
}
function backup() { return {schema:3,datasetID:state.dataset.id,answers:state.answers,pending:state.pending,forms:state.forms,reserveConsumed:state.reserveConsumed}; }
function persist() {
  try { localStorage.setItem(`booksync-annotations-v3-${state.dataset.id}`,JSON.stringify(backup())); state.storageAvailable = true; }
  catch { state.storageAvailable = false; }
}
function rememberForm() {
  if (!state.pair || !task()) return;
  retainReserveTask();
  if (answers()[task().id]) {
    pending()[task().id] = {...answers()[task().id],listened:false,targetConfirmed:false};
    delete answers()[task().id];
  }
  forms()[task().id] = {role:$('role').value,sentenceID:state.selected,
    sentenceStart:$('sentenceStart').value,notes:$('notes').value};
  persist(); refreshProgress();
  if (!state.storageAvailable) say('This unfinished entry is retained in this tab. Download a draft backup before closing.');
}
let busyCount = 0;
async function withBusy(action) {
  busyCount++;
  for (const control of document.querySelectorAll('button,input,select,textarea')) control.disabled = true;
  for (const player of players()) { player.pause(); player.controls = false; }
  try { return await action(); }
  finally {
    busyCount--;
    if (busyCount === 0 && state.pair) {
      for (const control of document.querySelectorAll('button,input,select,textarea')) control.disabled = false;
      for (const player of players()) player.controls = true;
    }
  }
}
function refreshProgress() {
  const reserve = reservePlan(state.pair,answers(),retainedReserveIDs());
  $('reserveProgress').textContent = reserve ? `Combined with the base export: ${reserve.distinctMain} / ${state.pair.reservePlan.minimumDistinctMain} distinct main sentences; ${reserve.mainBoundary} / ${state.pair.reservePlan.minimumBoundary} main chapter-boundary sentences. ${reserve.complete ? 'Required counts reached. Export this reserve set and its draft.' : reserve.exhausted ? 'Predeclared reserve pool exhausted. Download this set and tell the agent.' : 'Save each target in order; the next fixed target appears only as needed.'}` : '';
  const saved = state.tasks.filter(t => answers()[t.id]).length;
  const review = state.tasks.filter(t => !answers()[t.id] && (pending()[t.id] || forms()[t.id])).length;
  $('position').textContent = `${state.position + 1} / ${state.tasks.length} · ${saved} confirmed · ${review} to review`;
  for (const option of $('task').options) {
    const t = state.tasks[Number(option.value)]; option.textContent = `${answers()[t.id] ? '✓ ' : forms()[t.id] ? 'Draft ' : pending()[t.id] ? 'Review ' : ''}${t.id} · ${timestamp(t.sampleTime)}`;
  }
}
function clearConfirmation() {
  $('listened').checked = false;
  const id = task()?.id;
  if (id && answers()[id]) {
    pending()[id] = {...answers()[id],listened:false,targetConfirmed:false};
    delete answers()[id]; persist(); refreshProgress();
    say('Changed label needs target confirmation before export. Its previous selection is retained for review.');
  }
  rememberForm();
}
function updateTargetCue() {
  if (!task()) return;
  const time = activePlayer === 'audio' ? $('audio').currentTime : task().sampleTime+$(activePlayer).currentTime;
  const delta = time-task().sampleTime;
  $('targetCue').dataset.phase = delta >= 0 && delta < .5 ? 'target' : delta < 0 ? 'before' : 'after';
  $('targetCue').textContent = delta < 0 ? `${(-delta).toFixed(2)} seconds BEFORE the target` : delta < .5 ? 'TARGET MOMENT — identify the sentence spoken now' : `${delta.toFixed(2)} seconds AFTER the target. Label what was spoken at ${timestamp(task().sampleTime)}.`;
}
function restoredMessage() {
  const count = state.dataset.pairs.reduce((n,p) => n+new Set([...Object.keys(state.pending[p.id] ?? {}),...Object.keys(state.forms[p.id] ?? {})]).size,0);
  say(count ? `Restored selections and start marks. ${count} previous labels need target review using “Play from target”.` : 'Confirmed draft restored.');
}
function showSelection() {
  const s = state.sentences.find(s => s.id === state.selected);
  $('selection').textContent = s ? `Selected: ${s.text}` : 'No source sentence selected.';
}
function renderSentences(context = false) {
  const terms = normalized($('search').value.trim()).split(/\s+/).filter(Boolean);
  const chapter = $('chapter').value;
  let found;
  if (context && state.selected) {
    const i = state.sentences.findIndex(s => s.id === state.selected);
    found = state.sentences.slice(Math.max(0,i-3),i+4);
  } else {
    found = state.sentences.filter(s => (!chapter || s.href === chapter) && terms.every(t => normalized(s.text).includes(t)));
  }
  $('searchSummary').textContent = `${found.length} sentences${found.length > 60 ? ' · Showing first 60. Narrow the search.' : ''}`;
  $('sentences').replaceChildren();
  for (const s of found.slice(0,60)) {
    const button = document.createElement('button'); button.className = 'sentence'; button.disabled = busyCount > 0;
    button.textContent = `${s.href} — ${s.text}`; button.setAttribute('aria-pressed',String(s.id === state.selected));
    button.onclick = () => { if (busyCount) return; if (state.selected !== s.id) { state.selected = s.id; $('sentenceStart').value = ''; clearConfirmation(); } showSelection(); renderSentences(context); };
    $('sentences').append(button);
  }
}
function openTask(position) {
  for (const player of players()) player.pause(); state.clipEnd = null;
  activePlayer = 'audio';
  state.position = Math.max(0,Math.min(state.tasks.length-1,position));
  const current = task(), form = forms()[current.id], saved = form ?? answers()[current.id] ?? pending()[current.id];
  for (const id of ['previewShort','previewContext']) { $(id).removeAttribute('src'); $(id).load(); }
  let preview;
  try { preview = targetPreview(previews,state.dataset.id,state.pair,current); }
  catch (error) { previewError = error.message; }
  $('previewPanel').hidden = !preview;
  $('previewStatus').textContent = preview ? 'Play the first 0.25 seconds before the 5-second context. Quiet at the target stays “No book sentence,” even if speech follows.' :
    `${previewError || 'Exact-target preview unavailable for this sample.'} Use the original player carefully; do not label later speech as the target.`;
  if (preview) { $('previewShort').src = preview.short; $('previewContext').src = preview.context; }
  state.selected = saved?.sentenceID ?? null;
  $('task').value = String(state.position);
  $('target').textContent = `Target moment: ${timestamp(current.sampleTime)} (${current.sampleTime.toFixed(3)} s) · ${current.stratum}`;
  $('role').value = saved?.role ?? 'mainNarration'; $('sentenceStart').value = saved?.sentenceStart ?? '';
  $('notes').value = saved?.notes ?? ''; $('listened').checked = !form && (answers()[current.id]?.listened ?? false);
  $('confirmationText').textContent = `I listened at ${timestamp(current.sampleTime)} and checked its source sentence (or extra audio) and sentence-start mark.`;
  $('search').value = ''; showSelection(); refreshProgress(); renderSentences(); updateTargetCue();
  $('saveStatus').textContent = (form ? 'Unfinished entry restored. Check its fields, confirm the target and save.' : '') +
    (state.storageAvailable ? '' : ' Browser autosave is unavailable. Download a draft backup before closing this tab.');
  $('saveStatus').dataset.kind = 'info';
}
function openSplit() {
  const reserve = reservePlan(state.pair,answers(),retainedReserveIDs());
  state.tasks = reserve ? reserve.tasks : state.pair.tasks.filter(t => t.split === $('split').value).sort((a,b) => a.sampleTime-b.sampleTime);
  $('task').replaceChildren(...state.tasks.map((t,i) => { const option = document.createElement('option'); option.value = String(i); return option; }));
  openTask(Math.max(0,state.tasks.findIndex(t => !answers()[t.id])));
}
async function openPair() {
  await withBusy(async () => {
    const next = state.dataset.pairs.find(p => p.id === $('pair').value);
    try {
      const response = await fetch(next.index);
      if (!response.ok) throw new Error('Book text could not load. The previous book is still selected; try again.');
      const index = await response.json();
      if (index.bookSHA256 !== next.bookSHA256 || index.sourceIndexSignature !== next.sourceIndexSignature) throw new Error('Source index identity mismatch.');
      // Commit the pair and its complete source index together, after all awaits.
      state.pair = next; state.sentences = index.sentences;
      $('audio').src = next.audio; $('chapter').replaceChildren();
      for (const href of ['',...new Set(state.sentences.map(s => s.href))]) {
        const option = document.createElement('option'); option.value = href; option.textContent = href || 'All chapters'; $('chapter').append(option);
      }
      openSplit(); say('Ready. Listen before selecting and marking a sentence.');
    } catch(error) {
      if (state.pair) $('pair').value = state.pair.id;
      throw error;
    }
  });
}
async function restore(value) {
  if (![1,2,3].includes(value.schema) || value.datasetID !== state.dataset.id || !value.answers || typeof value.answers !== 'object' || Array.isArray(value.answers)) throw new Error('This draft belongs to another workspace.');
  const previousPending = value.pending ?? {};
  const previousForms = value.schema === 3 ? value.forms ?? {} : {};
  const previousConsumed = value.schema === 3 ? value.reserveConsumed ?? {} : {};
  if ([previousPending,previousForms,previousConsumed].some(v => !v || typeof v !== 'object' || Array.isArray(v))) throw new Error('Invalid pending draft.');
  const clean = {}, reviews = {}, unfinished = {}, consumedIDs = {};
  for (const id of new Set([...Object.keys(value.answers),...Object.keys(previousPending),...Object.keys(previousForms),...Object.keys(previousConsumed)])) {
    const verifiedEntries = value.answers[id] ?? {}, pendingEntries = previousPending[id] ?? {}, formEntries = previousForms[id] ?? {};
    const pair = state.dataset.pairs.find(p => p.id === id);
    if (!pair || [verifiedEntries,pendingEntries,formEntries].some(entries => !entries || typeof entries !== 'object' || Array.isArray(entries))) throw new Error('Unknown book in draft.');
    const history = previousConsumed[id] ?? [];
    if (!Array.isArray(history) || history.length > 1000 || history.some(taskID=>!pair.tasks.some(t=>t.id===taskID))) throw new Error('Invalid consumed reserve history.');
    consumedIDs[id] = pair.reservePlan ? [...new Set([...history,...Object.keys(verifiedEntries),...Object.keys(pendingEntries),...Object.keys(formEntries)])] : [];
    const index = await (await fetch(pair.index)).json();
    const restored = partitionDraftAnswers(pair,{...pendingEntries,...verifiedEntries},index.sentences,formEntries);
    clean[id] = restored.verified; reviews[id] = restored.pending; unfinished[id] = restored.forms;
  }
  state.answers = clean; state.pending = reviews; state.forms = unfinished; state.reserveConsumed=consumedIDs; persist();
}
function seek(delta) { state.clipEnd = null; $('audio').currentTime = Math.max(0,Math.min(state.pair.audioDuration,$('audio').currentTime + delta)); }

$('pair').onchange = guarded(openPair); $('split').onchange = openSplit;
$('task').onchange = () => openTask(Number($('task').value));
$('previous').onclick = () => openTask(state.position-1); $('next').onclick = () => openTask(state.position+1);
$('search').oninput = () => renderSentences(); $('chapter').onchange = () => renderSentences(); $('context').onclick = () => renderSentences(true);
$('audio').ontimeupdate = () => { $('playhead').textContent = $('audio').currentTime.toFixed(3); updateTargetCue(); if (state.clipEnd !== null && $('audio').currentTime >= state.clipEnd) { $('audio').pause(); state.clipEnd = null; } };
for (const id of ['audio','previewShort','previewContext']) {
  $(id).onplay = () => {
    activePlayer=id; for (const other of players()) if (other !== $(id)) other.pause();
    if (retainReserveTask()) {
      persist(); refreshProgress();
      if (!state.storageAvailable) say('This playback check is retained only in this tab. Download a draft backup before closing.');
    }
    updateTargetCue();
  };
  if (id !== 'audio') $(id).ontimeupdate = () => { if (activePlayer === id) updateTargetCue(); };
}
$('excerpt').onclick = guarded(async () => {
  if ($('previewContext').getAttribute('src')) { $('previewContext').currentTime=0; await $('previewContext').play(); }
  else { $('audio').currentTime = task().sampleTime; state.clipEnd = Math.min(state.pair.audioDuration,task().sampleTime+5); await $('audio').play(); }
});
$('audioContext').onclick = guarded(async () => { $('audio').currentTime = Math.max(0,task().sampleTime-12); state.clipEnd = Math.min(state.pair.audioDuration,task().sampleTime+8); await $('audio').play(); });
$('backTwo').onclick = () => seek(-2); $('backQuarter').onclick = () => seek(-.25); $('forwardQuarter').onclick = () => seek(.25);
$('role').onchange = clearConfirmation; $('sentenceStart').oninput = clearConfirmation;
$('listened').onchange = () => { if (!$('listened').checked) clearConfirmation(); };
$('markStart').onclick = () => { $('sentenceStart').value = String($('audio').currentTime); clearConfirmation(); };
$('notes').oninput = clearConfirmation;
$('replayStart').onclick = guarded(async () => { const start = Number($('sentenceStart').value); if ($('sentenceStart').value === '' || !Number.isFinite(start) || start < 0) throw new Error('Mark a start first.'); $('audio').currentTime = start; state.clipEnd = task().sampleTime+8; await $('audio').play(); });
$('save').onclick = guarded(() => {
  rememberForm();
  const raw = {role:$('role').value,sentenceID:state.selected,sentenceStart:$('sentenceStart').value === '' ? NaN : Number($('sentenceStart').value),listened:$('listened').checked,notes:$('notes').value,
    targetConfirmed:$('listened').checked,targetTime:task().sampleTime,annotationProtocol:'fixed-moment-v2'};
  answers()[task().id] = validateAnswer(state.pair,task(),raw,state.sentences); delete pending()[task().id]; delete forms()[task().id];
  retainReserveTask();
  persist();
  if (state.pair.reservePlan) { openSplit(); say('Reserve label kept. Follow the required counts above; export when reached.'); return; }
  const last = state.position === state.tasks.length-1; openTask(state.position+1); say(last ? 'Last sample kept in this tab. Check the saved count, then export this set and download a draft backup.' : 'Label kept in this tab.');
});
$('clear').onclick = () => { delete answers()[task().id]; delete pending()[task().id]; delete forms()[task().id]; persist(); if (state.pair.reservePlan) openSplit(); else openTask(state.position); say('Label cleared in this tab.'); };
$('downloadDraft').onclick = () => download(backup(),state.pair.reservePlan ? 'booksync-annotation-draft-reserve-v3.json' : 'booksync-annotation-draft-v3.json');
$('restore').onchange = guarded(async () => { const file = $('restore').files[0]; if (!file || file.size > 2*1024*1024) throw new Error('Choose a draft JSON file smaller than 2 MB.'); await withBusy(async () => { await restore(JSON.parse(await file.text())); openSplit(); restoredMessage(); }); });
$('export').onclick = guarded(() => {
  const split = $('split').value, labels = makeLabelSet(state.pair,split,answers(),state.sentences);
  if (state.pair.reservePlan) labels.reserveProtocol = {baseLabelsSHA256:state.pair.reservePlan.baseLabelsSHA256,
    consumedTaskIDs:consumed(),eligibleComplete:reservePlan(state.pair,answers(),retainedReserveIDs()).complete};
  download(labels,`${state.pair.id}-${split}${state.pair.reservePlan ? '-reserve' : ''}-v2-labels.json`);
  const main = new Set(labels.anchors.filter(a => a.role === 'mainNarration').map(a => a.sentenceID)).size;
  say(`Exported ${labels.anchors.length} checked labels (${main} distinct book sentences). ${state.pair.reservePlan ? `This supplements the unchanged base export; keep both files. ${labels.excludedDevelopmentAnchors?.length ?? 0} previously exposed selections retained separately in the export and draft, outside the held-out denominator.` : split === 'heldOut' && main < 60 ? 'At least 60 distinct main-narration sentences are needed for evaluation.' : ''}`);
});

await guarded(() => withBusy(async () => {
  state.dataset = await (await fetch('dataset.json',{cache:'no-store'})).json();
  if (state.dataset.schema !== 1) throw new Error('Unsupported workspace.');
  if (state.dataset.defaultSplit) $('split').value=state.dataset.defaultSplit;
  try {
    const response = await fetch('target-previews.json',{cache:'no-store'});
    if (response.ok) previews = await response.json();
    else if (response.status !== 404) throw new Error('Exact-target previews could not load.');
  } catch (error) { previewError = error.message; }
  const exclusionsResponse = await fetch('development-exclusions.json',{cache:'no-store'});
  if (exclusionsResponse.ok) {
    const exclusions = await exclusionsResponse.json();
    if (exclusions.schema !== 1 || exclusions.datasetID !== state.dataset.id || !Array.isArray(exclusions.pairs)) throw new Error('Development exclusion workspace mismatch.');
    for (const pair of state.dataset.pairs) {
      const entry = exclusions.pairs.find(p => p.pairID === pair.id);
      if (!entry || entry.audioSHA256 !== pair.audioSHA256 || entry.bookSHA256 !== pair.bookSHA256 ||
          entry.sourceIndexVersion !== pair.sourceIndexVersion || entry.sourceIndexSignature !== pair.sourceIndexSignature ||
          !Array.isArray(entry.sentenceIDs) || entry.sentenceIDs.some(id => typeof id !== 'string') || entry.sentenceIDs.length > 10000) throw new Error('Development exclusion identity mismatch.');
      pair.developmentExcludedSentenceIDs = entry.sentenceIDs;
    }
  } else if (exclusionsResponse.status !== 404) throw new Error('Development exclusions could not load.');
  $('pair').replaceChildren(...state.dataset.pairs.map(p => { const option = document.createElement('option'); option.value=p.id; option.textContent=p.title; return option; }));
  await openPair();
  let stored;
  try { stored = localStorage.getItem(`booksync-annotations-v3-${state.dataset.id}`) ?? localStorage.getItem(`booksync-annotations-v2-${state.dataset.id}`) ?? localStorage.getItem(`booksync-annotations-${state.dataset.id}`); }
  catch { state.storageAvailable = false; say('Ready.'); }
  if (stored) { await restore(JSON.parse(stored)); openSplit(); restoredMessage(); }
}))();
