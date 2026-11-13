import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import vm from 'node:vm';
import {validateAnswer,makeLabelSet,partitionDraftAnswers,targetPreview} from './alignment-annotations/model.mjs';
import * as model from './alignment-annotations/model.mjs';

const source = (await fs.readFile(new URL('./alignment-annotations/app.mjs',import.meta.url),'utf8')).replace(/^import .*;\n/,'');
const pair = {id:'alice',title:'Synthetic UI test',audio:'fixture.mp3',index:'index.json',bookSHA256:'a'.repeat(64),
  audioSHA256:'b'.repeat(64),sourceIndexVersion:1,sourceIndexSignature:'synthetic',audioDuration:100,
  tasks:[{id:'one',split:'development',stratum:'beginning',sampleTime:10},{id:'two',split:'development',stratum:'end',sampleTime:90}]};
const dataset = {schema:1,id:'synthetic-ui',pairs:[pair]};
const index = {bookSHA256:pair.bookSHA256,sourceIndexSignature:pair.sourceIndexSignature,
  sentences:[{id:'s1',href:'one.xhtml',text:'Synthetic sentence.'}]};
const tick = () => new Promise(resolve => setImmediate(resolve));

function page({stored=null,failStorage=false,restoration=null,previews=null,exclusions=null,datasetOverride=dataset}={}) {
  const elements = new Map(), created=[];
  class Element {
    value=''; textContent=''; checked=false; disabled=false; dataset={}; children=[]; currentTime=0;
    append(child) { this.children.push(child); }
    replaceChildren(...children) { this.children=children;if(children.length)this.value=children[0].value; }
    get options() { return this.children; }
    setAttribute() {} getAttribute(name) {return this[name]??null;} pause() {this.paused=true;} async play() {this.paused=false;this.onplay?.();} load() {} removeAttribute(name) {delete this[name];} focus() {} scrollIntoView() {}
  }
  function element(id) { if (!elements.has(id)) elements.set(id,new Element()); return elements.get(id); }
  element('split').value='development'; element('role').value='mainNarration';
  let indexFetches=0, saved=stored;
  const document = {getElementById:element,createElement:()=>{ const e=new Element();created.push(e);return e; },
    querySelectorAll:()=>[...elements.values(),...created]};
  const context = vm.createContext({document,validateAnswer,makeLabelSet,partitionDraftAnswers,targetPreview,reservePlan:model.reservePlan,
    localStorage:{getItem:()=>saved,setItem:(_key,value)=>{ if(failStorage)throw new Error('quota');saved=value; }},
    fetch:async name=>({ok:(name!=='development-exclusions.json'||exclusions!==null)&&(name!=='target-previews.json'||previews!==null),status:(name==='development-exclusions.json'&&exclusions===null)||(name==='target-previews.json'&&previews===null)?404:200,json:async()=>{
      if(name.startsWith('dataset'))return structuredClone(datasetOverride);
      if(name==='target-previews.json')return structuredClone(previews);
      if(name==='development-exclusions.json')return structuredClone(exclusions);
      indexFetches++;
      if(indexFetches>1 && restoration)await restoration;
      return structuredClone(index);
    }}),setTimeout,URL,Blob});
  const initialized=vm.runInContext('(async()=>{'+source+'})()',context);
  return {element,initialized,get saved(){return saved;},get indexFetches(){return indexFetches;}};
}

test('an autosave failure is visible beside Save immediately while editing', async()=>{
  const p=page({failStorage:true});await p.initialized;
  p.element('notes').value='unfinished note';p.element('notes').oninput();
  assert.match(p.element('saveStatus').textContent,/autosave is unavailable/i);
});

test('saving a quiet reserve sample reveals the next fixed target without changing base workspace behavior',async()=>{
  const reserve={...dataset,defaultSplit:'heldOut',pairs:[{...pair,reservePlan:{baselineSentenceIDs:['base'],baselineBoundarySentenceIDs:[],minimumDistinctMain:2,minimumBoundary:1},
    tasks:[{id:'r1',split:'heldOut',stratum:'middle',sampleTime:20},{id:'r2',split:'heldOut',stratum:'middle',sampleTime:30},{id:'b1',split:'heldOut',stratum:'chapterBoundary',sampleTime:50}]}]};
  const p=page({datasetOverride:reserve});await p.initialized;
  assert.equal(p.element('task').options.length,1);
  assert.match(p.element('target').textContent,/20.000/);
  p.element('role').value='audioOnly';p.element('listened').checked=true;
  await p.element('save').onclick();
  assert.equal(p.element('task').options.length,2);
  assert.match(p.element('target').textContent,/30.000/);
  assert.match(p.element('reserveProgress').textContent,/1.*2/);
  assert.equal(JSON.parse(p.saved).answers.alice.r1.role,'audioOnly');
  assert.deepEqual(JSON.parse(p.saved).reserveConsumed.alice,['r1']);
});

test('clearing an already consumed reserve sample cannot truncate its prefix after reload',async()=>{
  const reserve={...dataset,defaultSplit:'heldOut',pairs:[{...pair,reservePlan:{baselineSentenceIDs:['base'],baselineBoundarySentenceIDs:[],minimumDistinctMain:2,minimumBoundary:1},
    tasks:[{id:'r1',split:'heldOut',stratum:'middle',sampleTime:20},{id:'r2',split:'heldOut',stratum:'middle',sampleTime:30},{id:'b1',split:'heldOut',stratum:'chapterBoundary',sampleTime:50}]}]};
  const checked=time=>({role:'mainNarration',sentenceID:'s1',sentenceStart:10,notes:'',listened:true,targetConfirmed:true,targetTime:time,annotationProtocol:'fixed-moment-v2'});
  const stored=JSON.stringify({schema:3,datasetID:dataset.id,answers:{alice:{r1:checked(20),r2:checked(30)}},pending:{},forms:{},reserveConsumed:{alice:['r1','r2']}});
  const p=page({stored,datasetOverride:reserve});await p.initialized;
  p.element('task').value='1';p.element('task').onchange();p.element('clear').onclick();
  const reloaded=page({stored:p.saved,datasetOverride:reserve});await reloaded.initialized;
  assert.equal(reloaded.element('task').options.length,2);
  assert.match(reloaded.element('target').textContent,/30.000/);
  assert.deepEqual(JSON.parse(reloaded.saved).reserveConsumed.alice,['r1','r2']);
  assert.match(reloaded.element('reserveProgress').textContent,/next fixed target/);
});

test('a development collision remains a checked raw reserve answer while the next target is still required',async()=>{
  const reserve={...dataset,defaultSplit:'heldOut',pairs:[{...pair,developmentExcludedSentenceIDs:['s1'],
    reservePlan:{baselineSentenceIDs:['base'],baselineBoundarySentenceIDs:[],minimumDistinctMain:2,minimumBoundary:1},
    tasks:[{id:'r1',split:'heldOut',stratum:'middle',sampleTime:20},{id:'r2',split:'heldOut',stratum:'middle',sampleTime:30},{id:'b1',split:'heldOut',stratum:'chapterBoundary',sampleTime:50}]}]};
  const p=page({datasetOverride:reserve});await p.initialized;
  p.element('sentences').children[0].onclick();p.element('sentenceStart').value='10';p.element('listened').checked=true;
  await p.element('save').onclick();
  const checked=JSON.parse(p.saved).answers.alice.r1;
  assert.equal(checked.role,'mainNarration');assert.equal(checked.sentenceID,'s1');
  assert.match(p.element('reserveProgress').textContent,/1 \/ 2 distinct/);
  assert.match(p.element('target').textContent,/30.000/);
});

test('unfinished and played reserve targets remain in the prefix after earlier corrections and Clear',async()=>{
  for (const exposure of ['unfinished','played']) {
    const reserve={...dataset,defaultSplit:'heldOut',pairs:[{...pair,
      reservePlan:{baselineSentenceIDs:['base'],baselineBoundarySentenceIDs:[],minimumDistinctMain:2,minimumBoundary:1},
      tasks:[{id:'r1',split:'heldOut',stratum:'middle',sampleTime:20},{id:'r2',split:'heldOut',stratum:'middle',sampleTime:30},{id:'b1',split:'heldOut',stratum:'chapterBoundary',sampleTime:50}]}]};
    const stored=JSON.stringify({schema:3,datasetID:dataset.id,answers:{alice:{r1:{role:'audioOnly',notes:'',listened:true,targetConfirmed:true,targetTime:20,annotationProtocol:'fixed-moment-v2'}}},pending:{},forms:{},reserveConsumed:{alice:['r1']}});
    const p=page({stored,datasetOverride:reserve});await p.initialized;
    assert.match(p.element('target').textContent,/30.000/);
    if (exposure==='unfinished') {p.element('notes').value='still listening';p.element('notes').oninput();}
    else await p.element('excerpt').onclick();
    p.element('task').value='0';p.element('task').onchange();
    p.element('role').value='mainNarration';p.element('sentences').children[0].onclick();
    p.element('sentenceStart').value='10';p.element('listened').checked=true;await p.element('save').onclick();
    assert.match(p.element('target').textContent,/30.000/,exposure);
    p.element('clear').onclick();
    const reload=page({stored:p.saved,datasetOverride:reserve});await reload.initialized;
    assert.match(reload.element('target').textContent,/30.000/,exposure);
    assert.deepEqual(JSON.parse(reload.saved).reserveConsumed.alice,['r1','r2'],exposure);
  }
});

test('playback-only reserve exposure immediately warns when browser autosave fails',async()=>{
  const reserve={...dataset,defaultSplit:'heldOut',pairs:[{...pair,
    reservePlan:{baselineSentenceIDs:['base'],baselineBoundarySentenceIDs:[],minimumDistinctMain:2,minimumBoundary:1},
    tasks:[{id:'r1',split:'heldOut',stratum:'middle',sampleTime:20},{id:'b1',split:'heldOut',stratum:'chapterBoundary',sampleTime:50}]}]};
  const p=page({datasetOverride:reserve,failStorage:true});await p.initialized;
  await p.element('excerpt').onclick();
  assert.match(p.element('saveStatus').textContent,/autosave is unavailable/i);
  assert.match(p.element('saveStatus').textContent,/draft backup/i);
});

test('historical exclusions fail closed for a different native sentence index',async()=>{
  const p=page({exclusions:{schema:1,datasetID:dataset.id,pairs:[{pairID:pair.id,
    audioSHA256:pair.audioSHA256,bookSHA256:pair.bookSHA256,sourceIndexVersion:1,
    sourceIndexSignature:'other-index',sentenceIDs:['s1']}]}});await p.initialized;
  assert.match(p.element('status').textContent,/exclusion identity mismatch/i);
  assert.equal(p.element('audio').src,undefined);
});

test('task navigation clears exact clips and stops playback instead of retaining another target', async()=>{
  const preview = {pairID:'alice',taskID:'one',audioSHA256:pair.audioSHA256,sampleTime:10,
    short:'target-previews/alice-one-short.wav',context:'target-previews/alice-one-context.wav'};
  const p=page({previews:{schema:1,datasetID:dataset.id,previews:[preview]}});await p.initialized;
  assert.equal(p.element('previewShort').src,preview.short);
  assert.equal(p.element('previewContext').src,preview.context);
  p.element('next').onclick();
  assert.equal(p.element('previewShort').src,undefined);
  assert.equal(p.element('previewShort').paused,true);
  assert.match(p.element('previewStatus').textContent,/unavailable/i);
});

test('primary target playback uses the exact clip and the cue follows its original-media timeline',async()=>{
  const preview = {pairID:'alice',taskID:'one',audioSHA256:pair.audioSHA256,sampleTime:10,
    short:'target-previews/alice-one-short.wav',context:'target-previews/alice-one-context.wav'};
  const p=page({previews:{schema:1,datasetID:dataset.id,previews:[preview]}});await p.initialized;
  p.element('audio').currentTime=2;
  await p.element('excerpt').onclick();
  assert.equal(p.element('previewContext').paused,false);
  assert.equal(p.element('audio').currentTime,2);
  assert.equal(p.element('targetCue').dataset.phase,'target');
  p.element('previewContext').currentTime=1;p.element('previewContext').ontimeupdate();
  assert.match(p.element('targetCue').textContent,/1.00 seconds AFTER/);
});

test('source buttons remain disabled until asynchronous draft restoration completes', async()=>{
  let release;const restoration=new Promise(resolve=>{release=resolve;});
  const stored=JSON.stringify({schema:3,datasetID:dataset.id,answers:{alice:{}},pending:{},forms:{}});
  const p=page({stored,restoration});
  for(let i=0;i<20 && p.indexFetches<2;i++)await tick();
  assert.equal(p.indexFetches,2);
  const button=p.element('sentences').children[0];
  assert.equal(button.disabled,true);
  release();await p.initialized;
  assert.equal(p.element('sentences').children[0].disabled,false);
});
