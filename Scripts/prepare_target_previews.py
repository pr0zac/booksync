#!/usr/bin/env python3
"""Add exact-target PCM listening previews without changing a workspace or draft ID."""
import argparse
import array
import hashlib
import json
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import wave

RATE = 16000


def pcm_clip(raw, origin, target, seconds, rate=RATE):
    if sys.byteorder != 'little' or any(not math.isfinite(x) for x in [origin, target, seconds]) or target < origin or seconds <= 0:
        raise ValueError('Invalid PCM crop')
    values = array.array('f'); values.frombytes(raw)
    first, count = math.floor((target-origin)*rate), math.floor(seconds*rate)
    if count < 1 or first+count > len(values): raise ValueError('Truncated exact-target excerpt')
    selected = values[first:first+count]
    if any(not math.isfinite(v) or abs(v) > 1 for v in selected): raise ValueError('Invalid or clipped decoded PCM')
    return array.array('h', [round(v*32767) for v in selected]).tobytes(), first


def decode_excerpt(path, origin, seconds, rate):
    result = subprocess.run(['ffmpeg','-v','error','-ss',str(origin),'-i',str(path),'-t',str(seconds),
        '-ac','1','-ar',str(rate),'-c:a','pcm_f32le','-f','f32le','pipe:1'], check=True, capture_output=True)
    return result.stdout


def build_previews(workspace, decode=decode_excerpt):
    workspace = Path(workspace).resolve()
    destination, manifest_path = workspace/'target-previews', workspace/'target-previews.json'
    if destination.exists() or manifest_path.exists(): raise ValueError('Previews already exist; preserve their provenance')
    dataset_bytes = (workspace/'dataset.json').read_bytes(); dataset = json.loads(dataset_bytes)
    if dataset.get('schema') != 1 or not 1 <= len(dataset.get('pairs', [])) <= 3: raise ValueError('Unsupported workspace')
    inputs = []
    for pair in dataset['pairs']:
        if pair['id'] not in {'alice','oz','pride'}: raise ValueError('Only selected public samples are allowed')
        path = (workspace/pair['audio']).resolve()
        if not path.is_relative_to(workspace) or path.suffix not in {'.mp3','.m4b'}: raise ValueError('Invalid public audio path')
        with path.open('rb') as stream: digest = hashlib.file_digest(stream,'sha256').hexdigest()
        if digest != pair['audioSHA256']: raise ValueError('Changed public media')
        for task in pair['tasks']:
            if task['split'] != 'heldOut': continue
            time = task['sampleTime']
            if not all(c.isascii() and (c.isalnum() or c == '-') for c in task['id']) or not task['id'] or not math.isfinite(time) or not 0 <= time < pair['audioDuration']:
                raise ValueError('Invalid fixed target')
            inputs.append((pair,path,task))
    previews = []
    with tempfile.TemporaryDirectory(dir=workspace,prefix='.preview-staging-') as temporary:
        staging = Path(temporary)/'clips'; staging.mkdir()
        for pair, path, task in inputs:
            time = task['sampleTime']; origin = max(0,math.floor(time)-2)
            context = min(5.0,pair['audioDuration']-time)
            raw = decode(path,origin,min(8.0,pair['audioDuration']-origin),RATE)
            if len(raw) > 8*RATE*4: raise ValueError('Excessive decoded excerpt')
            record = {'pairID':pair['id'],'taskID':task['id'],'audioSHA256':pair['audioSHA256'],
                'sampleTime':time,'decodedExcerptOrigin':origin,'decodedPCMSHA256':hashlib.sha256(raw).hexdigest(),
                'sampleRate':RATE,'normalizationApplied':False,'silenceTrimmed':False}
            for name,seconds in [('short',min(.25,context)),('context',context)]:
                data, first = pcm_clip(raw,origin,time,seconds)
                filename = f"{pair['id']}-{task['id']}-{name}.wav"; output = staging/filename
                with wave.open(str(output),'wb') as stream:
                    stream.setnchannels(1); stream.setsampwidth(2); stream.setframerate(RATE); stream.writeframes(data)
                record[name] = 'target-previews/'+filename
                record[name+'SHA256'] = hashlib.sha256(output.read_bytes()).hexdigest()
                record[name+'Frames'] = len(data)//2
                record['inputFirstFrame'] = first; record['actualFirstFrameSeconds'] = origin+first/RATE
            previews.append(record)
        manifest = {'schema':1,'datasetID':dataset['id'],'datasetSHA256':hashlib.sha256(dataset_bytes).hexdigest(),
            'producerSHA256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            'ffmpegVersion':subprocess.run(['ffmpeg','-version'],check=True,capture_output=True,text=True).stdout.splitlines()[0],
            'method':'Accurate-seek original media to bounded mono F32 excerpt; floor target frame then PCM16 WAV; no silence removal or normalization',
            'previews':previews}
        pending = Path(temporary)/'manifest.json'; pending.write_text(json.dumps(manifest,indent=2)+'\n')
        # Publish clips first; a page can only discover the complete set afterward.
        staging.rename(destination); pending.rename(manifest_path)
    return manifest


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__); parser.add_argument('workspace',type=Path)
    args = parser.parse_args(); result = build_previews(args.workspace)
    print(f"Prepared {len(result['previews'])} unchanged held-out targets.")
