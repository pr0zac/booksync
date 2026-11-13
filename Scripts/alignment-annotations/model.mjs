function answerFields(pair, task, answer, sentences) {
  if (!answer || !['mainNarration','audioOnly'].includes(answer.role)) {
    throw new Error('Choose what is spoken at the target moment.');
  }
  if (!Number.isFinite(task.sampleTime) || task.sampleTime < 0 || task.sampleTime >= pair.audioDuration) {
    throw new Error('The sample timeline is invalid.');
  }
  if (answer.notes !== undefined && (typeof answer.notes !== 'string' || answer.notes.length > 4000)) {
    throw new Error('Notes must be text, up to 4,000 characters.');
  }
  const result = {role:answer.role, notes:answer.notes ?? ''};
  if (answer.role === 'mainNarration') {
    if (!sentences.some(s => s.id === answer.sentenceID)) throw new Error('Select the spoken source sentence.');
    if (!Number.isFinite(answer.sentenceStart) || answer.sentenceStart < 0) throw new Error('Mark the first spoken word using earlier context.');
    if (answer.sentenceStart > task.sampleTime) throw new Error(
      `The start mark (${answer.sentenceStart.toFixed(6)} s) is ${(answer.sentenceStart-task.sampleTime).toFixed(6)} seconds AFTER the fixed target (${task.sampleTime.toFixed(6)} s). Use earlier context to mark the beginning of the sentence already spoken at the target. Your unfinished entry is retained.`);
    result.sentenceID = answer.sentenceID;
    result.sentenceStart = answer.sentenceStart;
  }
  return result;
}

export function validateAnswer(pair, task, answer, sentences) {
  const fields = answerFields(pair,task,answer,sentences);
  if (answer.listened !== true || answer.targetConfirmed !== true || answer.targetTime !== task.sampleTime || answer.annotationProtocol !== 'fixed-moment-v2') {
    throw new Error('Play from the fixed target and confirm its sentence and start mark before saving.');
  }
  return {...fields,listened:true,targetConfirmed:true,targetTime:task.sampleTime,annotationProtocol:'fixed-moment-v2'};
}

export function makeLabelSet(pair, split, answers, sentences) {
  if (!['development','heldOut'].includes(split)) throw new Error('Unknown label split.');
  const selected = [], otherSources = new Set();
  for (const [id, raw] of Object.entries(answers)) {
    const task = pair.tasks.find(t => t.id === id);
    if (!task) throw new Error('The draft contains an unknown task.');
    const answer = validateAnswer(pair, task, raw, sentences);
    if (task.split !== split) {
      if (answer.sentenceID) otherSources.add(answer.sentenceID);
      continue;
    }
    const anchor = {id,role:answer.role,stratum:task.stratum,sampleTime:task.sampleTime};
    if (answer.role === 'mainNarration') {
      anchor.sentenceID = answer.sentenceID; anchor.sentenceStart = answer.sentenceStart;
    }
    selected.push(anchor);
  }
  if (!selected.length) throw new Error('No checked labels to export. Download a draft to save unfinished work.');
  const excluded = split === 'heldOut' ? selected.filter(a => a.sentenceID && (pair.developmentExcludedSentenceIDs ?? []).includes(a.sentenceID)) : [];
  if (excluded.length && !pair.reservePlan) {
    throw new Error('A source sentence was previously labeled in development. Retain this draft; ask for the predeclared reserve samples.');
  }
  if (selected.some(a => a.sentenceID && otherSources.has(a.sentenceID))) {
    throw new Error('A source sentence occurs in both sets. Keep development and held-out sentences separate.');
  }
  const eligible = selected.filter(a=>!excluded.includes(a));
  if (!eligible.length) throw new Error('Only development-exposed sentences are checked so far. Keep the draft and continue the fixed reserve sequence.');
  const result = {schema:2,annotationProtocol:'fixed-moment-v2',pairID:pair.id,bookSHA256:pair.bookSHA256,audioSHA256:pair.audioSHA256,
    sourceIndexVersion:pair.sourceIndexVersion,sourceIndexSignature:pair.sourceIndexSignature,
    audioDuration:pair.audioDuration,split,method:'humanListening',anchors:eligible,gaps:[]};
  if (excluded.length) result.excludedDevelopmentAnchors = excluded;
  return result;
}

export function partitionDraftAnswers(pair, answers, sentences, forms = {}) {
  if (!forms || typeof forms !== 'object' || Array.isArray(forms)) throw new Error('Invalid unfinished forms.');
  const verified = {}, pending = {}, restoredForms = {};
  for (const [id,raw] of Object.entries(answers)) {
    const task = pair.tasks.find(t => t.id === id);
    if (!task) throw new Error('Unknown sample in draft.');
    const fields = answerFields(pair,task,raw,sentences);
    if (raw.listened === true && raw.targetConfirmed === true && raw.targetTime === task.sampleTime && raw.annotationProtocol === 'fixed-moment-v2') {
      verified[id] = validateAnswer(pair,task,raw,sentences);
    } else {
      pending[id] = {...fields,listened:false,targetConfirmed:false,targetTime:task.sampleTime,annotationProtocol:'fixed-moment-v2'};
    }
  }
  for (const [id,form] of Object.entries(forms)) {
    if (!pair.tasks.some(t => t.id === id)) throw new Error('Unknown unfinished sample.');
    if (!form || !['mainNarration','audioOnly'].includes(form.role) ||
        (form.sentenceID !== null && !sentences.some(s => s.id === form.sentenceID)) ||
        typeof form.sentenceStart !== 'string' || form.sentenceStart.length > 64 ||
        (form.sentenceStart !== '' && !Number.isFinite(Number(form.sentenceStart))) ||
        typeof form.notes !== 'string' || form.notes.length > 4000) throw new Error('Invalid unfinished entry.');
    // An unfinished form may be incomplete or have an invalid start mark. Keep
    // its exact field text for correction; never promote it to a checked answer.
    restoredForms[id] = {role:form.role,sentenceID:form.sentenceID,sentenceStart:form.sentenceStart,notes:form.notes};
    if (verified[id]) {
      pending[id] = {...verified[id],listened:false,targetConfirmed:false};
      delete verified[id];
    }
  }
  return {verified,pending,forms:restoredForms};
}
export function targetPreview(manifest, datasetID, pair, task) {
  if (!manifest) return null;
  if (manifest.schema !== 1 || manifest.datasetID !== datasetID || !Array.isArray(manifest.previews) || manifest.previews.length > 1000) throw new Error('Exact-target preview workspace mismatch.');
  const matches = manifest.previews.filter(p => p.pairID === pair.id && p.taskID === task.id);
  if (!matches.length) return null;
  const p = matches[0], prefix = `target-previews/${pair.id}-${task.id}`;
  if (matches.length !== 1 || p.audioSHA256 !== pair.audioSHA256 || p.sampleTime !== task.sampleTime ||
      p.short !== `${prefix}-short.wav` || p.context !== `${prefix}-context.wav`) throw new Error('Exact-target preview identity mismatch.');
  return p;
}

export function reservePlan(pair, answers, unfinishedIDs = []) {
  const plan = pair.reservePlan;
  if (!plan) return null;
  const main = new Set(plan.baselineSentenceIDs), boundary = new Set(plan.baselineBoundarySentenceIDs);
  const exposed = new Set([...Object.keys(answers),...unfinishedIDs]);
  const uniformTasks = pair.tasks.filter(t => t.split === 'heldOut' && t.stratum !== 'chapterBoundary');
  const boundaryTasks = pair.tasks.filter(t => t.split === 'heldOut' && t.stratum === 'chapterBoundary');
  function prefix(tasks, enough, mayExpand = true) {
    const consumed = tasks.reduce((n,t,i) => exposed.has(t.id) ? i+1 : n,0), selected = [];
    for (let i=0;i<tasks.length;i++) {
      if (i >= consumed && (!mayExpand || enough())) break;
      const t=tasks[i], a=answers[t.id]; selected.push(t);
      if (a?.role === 'mainNarration' && !(pair.developmentExcludedSentenceIDs ?? []).includes(a.sentenceID)) {
        main.add(a.sentenceID);
        if (t.stratum === 'chapterBoundary') boundary.add(a.sentenceID);
      }
      if (!a && i+1 >= consumed) break;
    }
    return selected;
  }
  const uniform = prefix(uniformTasks,()=>main.size >= plan.minimumDistinctMain);
  const uniformAnswered = uniform.every(t=>answers[t.id]);
  const uniformComplete = uniformAnswered && main.size >= plan.minimumDistinctMain;
  const boundaries = prefix(boundaryTasks,()=>boundary.size >= plan.minimumBoundary,uniformComplete);
  const boundaryAnswered = boundaries.every(t=>answers[t.id]);
  const complete = uniformComplete && boundaryAnswered && boundary.size >= plan.minimumBoundary;
  const exhausted = !complete && ((uniform.length === uniformTasks.length && uniformAnswered && !uniformComplete) ||
    (uniformComplete && boundaries.length === boundaryTasks.length && boundaryAnswered));
  return {tasks:[...uniform,...boundaries],distinctMain:main.size,mainBoundary:boundary.size,complete,exhausted};
}
