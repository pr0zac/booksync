import test from 'node:test';
import assert from 'node:assert/strict';
import { validateAnswer, makeLabelSet, partitionDraftAnswers, targetPreview } from './alignment-annotations/model.mjs';
import * as model from './alignment-annotations/model.mjs';

const pair = {id:'alice', bookSHA256:'a'.repeat(64), audioSHA256:'b'.repeat(64), sourceIndexVersion:1,
  sourceIndexSignature:'native-test', audioDuration:100,
  tasks:[{id:'dev', split:'development', stratum:'beginning', sampleTime:10},
         {id:'held', split:'heldOut', stratum:'end', sampleTime:90}]};
const sentences = [{id:'s1'}, {id:'s2'}];
const answer = {role:'mainNarration', sentenceID:'s1', sentenceStart:8.25, listened:true, notes:'checked',
  targetConfirmed:true,targetTime:10,annotationProtocol:'fixed-moment-v2'};

const reservePair = {...pair,reservePlan:{baselineSentenceIDs:['base'],baselineBoundarySentenceIDs:[],minimumDistinctMain:3,minimumBoundary:2},
  tasks:[1,2,3,4].map(i=>({id:`reserve-${i}`,split:'heldOut',stratum:'middle',sampleTime:i*10})).concat(
    [1,2,3].map(i=>({id:`boundary-${i}`,split:'heldOut',stratum:'chapterBoundary',sampleTime:i*10+1})))};
const main = id => ({role:'mainNarration',sentenceID:id});
test('reserve frontier advances in predeclared order using label eligibility only, preserving quiet and duplicate samples',()=>{
  assert.equal(typeof model.reservePlan,'function');
  assert.deepEqual(model.reservePlan(reservePair,{}).tasks.map(t=>t.id),['reserve-1']);
  const checked = {'reserve-1':{role:'audioOnly'},'reserve-2':main('new-1'),'reserve-3':main('new-1')};
  const next=model.reservePlan(reservePair,checked);
  assert.deepEqual(next.tasks.map(t=>t.id),['reserve-1','reserve-2','reserve-3','reserve-4']);
  assert.equal(next.distinctMain,2);assert.equal(next.complete,false);
  checked['reserve-4']=main('new-2');
  assert.equal(model.reservePlan(reservePair,checked).tasks.at(-1).id,'boundary-1');
  checked['boundary-1']={role:'audioOnly'};checked['boundary-2']=main('new-3');checked['boundary-3']=main('new-4');
  const done=model.reservePlan(reservePair,checked);
  assert.equal(done.complete,true);assert.equal(done.distinctMain,5);assert.equal(done.mainBoundary,2);
  assert.deepEqual(done.tasks.map(t=>t.id),reservePair.tasks.map(t=>t.id));
});
test('reserve plan retains consumed prefixes and unfinished fields after edits, and reports pool exhaustion',()=>{
  assert.equal(typeof model.reservePlan,'function');
  const checked={'reserve-1':main('one'),'reserve-2':main('two'),'reserve-4':{role:'audioOnly'}};
  const pending=model.reservePlan(reservePair,checked,['reserve-3','boundary-1']);
  assert.deepEqual(pending.tasks.map(t=>t.id),['reserve-1','reserve-2','reserve-3','reserve-4','boundary-1']);
  assert.equal(pending.complete,false);
  const empty=Object.fromEntries(reservePair.tasks.map(t=>[t.id,{role:'audioOnly'}]));
  assert.equal(model.reservePlan(reservePair,empty).exhausted,true);
});
test('development-exposed reserve selections stay auditable but cannot satisfy or enter the held-out denominator',()=>{
  const history={...reservePair,developmentExcludedSentenceIDs:['exposed']};
  const plan=model.reservePlan(history,{'reserve-1':main('exposed'),'reserve-2':main('new')});
  assert.equal(plan.distinctMain,2);
  assert.equal(plan.tasks.at(-1).id,'reserve-3');
  const exportPair={...pair,reservePlan:{},developmentExcludedSentenceIDs:['s2'],tasks:[
    {id:'r1',split:'heldOut',stratum:'middle',sampleTime:10},
    {id:'r2',split:'heldOut',stratum:'end',sampleTime:90}]};
  const exported=makeLabelSet(exportPair,'heldOut',{r1:{...answer,sentenceID:'s2'},r2:{...answer,targetTime:90}},sentences);
  assert.deepEqual(exported.anchors.map(a=>a.id),['r2']);
  assert.deepEqual(exported.excludedDevelopmentAnchors.map(a=>a.id),['r1']);
});

test('exact preview is bound to workspace, original media, task and unshifted sample', () => {
  const preview = {pairID:'alice',taskID:'dev',audioSHA256:pair.audioSHA256,sampleTime:10,
    short:'target-previews/alice-dev-short.wav',context:'target-previews/alice-dev-context.wav'};
  const manifest = {schema:1,datasetID:'workspace',previews:[preview]};
  assert.equal(targetPreview(manifest,'workspace',pair,pair.tasks[0]),preview);
  for (const changed of [{datasetID:'other'},{schema:2},{previews:[{...preview,audioSHA256:'c'.repeat(64)}]},
    {previews:[{...preview,sampleTime:10.001}]},{previews:[{...preview,short:'https://example.com/audio.wav'}]},
    {previews:[{...preview,short:'target-previews/../audio.wav'}]}]) {
    assert.throws(()=>targetPreview({...manifest,...changed},'workspace',pair,pair.tasks[0]));
  }
  assert.equal(targetPreview(manifest,'workspace',pair,pair.tasks[1]),null);
});

test('exports manually checked source and timing bound to the exact files and index', () => {
  const labels = makeLabelSet(pair, 'development', {dev:answer}, sentences);
  assert.deepEqual(labels, {schema:2,annotationProtocol:'fixed-moment-v2',pairID:'alice',bookSHA256:'a'.repeat(64),audioSHA256:'b'.repeat(64),
    sourceIndexVersion:1,sourceIndexSignature:'native-test',audioDuration:100,split:'development',method:'humanListening',
    anchors:[{id:'dev',role:'mainNarration',stratum:'beginning',sampleTime:10,sentenceID:'s1',sentenceStart:8.25}],gaps:[]});
});
test('unheard, unknown-source and impossible timing labels cannot be exported', () => {
  for (const changed of [{listened:false},{sentenceID:'absent'},{sentenceStart:11},{sentenceStart:NaN},{sentenceStart:-1}]) {
    assert.throws(() => validateAnswer(pair,pair.tasks[0],{...answer,...changed},sentences));
  }
});
test('extra audio does not receive a source sentence or a fabricated sentence start', () => {
  const labels = makeLabelSet(pair,'development',{dev:{...answer,role:'audioOnly'}},sentences);
  assert.deepEqual(labels.anchors,[{id:'dev',role:'audioOnly',stratum:'beginning',sampleTime:10}]);
});
test('threshold data and held-out data cannot reuse a labelled sentence', () => {
  assert.throws(() => makeLabelSet(pair,'heldOut',{dev:answer,held:{...answer,sentenceStart:89,targetTime:90}},sentences));
  const labels = makeLabelSet(pair,'heldOut',{dev:answer,held:{...answer,sentenceID:'s2',sentenceStart:89,targetTime:90}},sentences);
  assert.equal(labels.anchors.length,1);
  assert.equal(labels.anchors[0].sentenceID,'s2');
});
test('unknown tasks and empty label sets are rejected rather than silently imported', () => {
  assert.throws(() => makeLabelSet(pair,'development',{unknown:answer},sentences));
  assert.throws(() => makeLabelSet(pair,'development',{},sentences));
});
test('legacy context labels require individual target confirmation before export', () => {
  const legacy = {role:'mainNarration',sentenceID:'s1',sentenceStart:8.25,listened:true,notes:'checked'};
  assert.throws(() => validateAnswer(pair,pair.tasks[0],legacy,sentences));
  const migrated = partitionDraftAnswers(pair,{dev:legacy},sentences);
  assert.deepEqual(migrated.verified,{});
  assert.equal(migrated.pending.dev.sentenceID,'s1');
  assert.equal(migrated.pending.dev.sentenceStart,8.25);
  assert.equal(migrated.pending.dev.listened,false);
});
test('new protocol proof is specific to the unchanged target moment', () => {
  const current = {...answer,targetConfirmed:true,targetTime:10,annotationProtocol:'fixed-moment-v2'};
  assert.equal(validateAnswer(pair,pair.tasks[0],current,sentences).annotationProtocol,'fixed-moment-v2');
  assert.throws(() => validateAnswer(pair,pair.tasks[0],{...current,targetTime:9},sentences));
  assert.throws(() => validateAnswer(pair,pair.tasks[0],{...current,targetConfirmed:false},sentences));
});

test('unfinished sentence selections and rejected start marks survive a draft round trip without entering exports', () => {
  const form = {role:'mainNarration',sentenceID:'s1',sentenceStart:'10.032',notes:'check the onset'};
  const snapshot = JSON.parse(JSON.stringify({dev:form}));
  const restored = partitionDraftAnswers(pair,{},sentences,snapshot);
  assert.deepEqual(restored.forms,{dev:form});
  assert.deepEqual(restored.verified,{});
  assert.throws(() => makeLabelSet(pair,'development',restored.verified,sentences));
  assert.throws(() => validateAnswer(pair,pair.tasks[0],{...answer,sentenceStart:Number(form.sentenceStart)},sentences));
});
test('an incomplete form retains empty fields for later completion', () => {
  const form = {role:'mainNarration',sentenceID:null,sentenceStart:'',notes:'still listening'};
  assert.deepEqual(partitionDraftAnswers(pair,{},sentences,{dev:form}).forms,{dev:form});
});
test('unfinished edits invalidate a previously confirmed answer on restoration', () => {
  const form = {role:'mainNarration',sentenceID:'s2',sentenceStart:'',notes:''};
  const restored = partitionDraftAnswers(pair,{dev:answer},sentences,{dev:form});
  assert.deepEqual(restored.verified,{});
  assert.equal(restored.pending.dev.listened,false);
  assert.deepEqual(restored.forms.dev,form);
});
test('restoring unfinished forms rejects unknown tasks, sources and malformed fields atomically', () => {
  const form = {role:'mainNarration',sentenceID:'s1',sentenceStart:'10.032',notes:''};
  for (const forms of [{absent:form},{dev:{...form,sentenceID:'absent'}},{dev:{...form,role:'absent'}},
                       {dev:{...form,sentenceStart:'Infinity'}},{dev:{...form,notes:'x'.repeat(4001)}}]) {
    assert.throws(() => partitionDraftAnswers(pair,{dev:answer},sentences,forms));
  }
});

test('held-out exports exclude every historically exposed development sentence after a role correction', () => {
  const withHistory = {...pair,developmentExcludedSentenceIDs:['s2']};
  const checked = {...answer,sentenceID:'s2',sentenceStart:88,targetTime:90};
  assert.throws(()=>makeLabelSet(withHistory,'heldOut',{held:checked},sentences),/development/i);
  assert.equal(makeLabelSet(withHistory,'heldOut',{held:{...checked,sentenceID:'s1'}},sentences).anchors.length,1);
});
