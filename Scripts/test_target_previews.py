import array
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import wave

from prepare_target_previews import pcm_clip, build_previews


class TargetPreviewTests(unittest.TestCase):
    def test_crop_keeps_initial_quiet_and_exact_sample_count_without_padding_or_normalizing(self):
        samples = array.array('f', [0.0] * 12000 + [0.25] * 12000)
        data, first = pcm_clip(samples.tobytes(), 10.0, 10.5, 0.5, rate=16000)
        decoded = array.array('h'); decoded.frombytes(data)
        self.assertEqual(first, 8000)
        self.assertEqual(len(decoded), 8000)
        self.assertEqual(list(decoded[:4000]), [0] * 4000)
        self.assertEqual(set(decoded[4000:]), {8192})
        for origin, target, seconds in [(10, 9, .25), (10, 11.4, .25), (10, float('nan'), .25)]:
            with self.assertRaises(ValueError):
                pcm_clip(samples.tobytes(), origin, target, seconds, rate=16000)

    def test_generation_binds_unchanged_targets_and_refuses_overwrite_or_changed_media(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            media = root / 'alice.mp3'; media.write_bytes(b'public synthetic input')
            digest = hashlib.sha256(media.read_bytes()).hexdigest()
            dataset = {'schema':1, 'id':'test-workspace', 'pairs':[{'id':'alice', 'audio':media.name,
                'audioSHA256':digest, 'audioDuration':20, 'tasks':[{'id':'heldOut-001',
                'split':'heldOut', 'sampleTime':10.500031}]}]}
            (root/'dataset.json').write_text(json.dumps(dataset))
            def decode(path, origin, seconds, rate):
                self.assertEqual(path, media.resolve())
                return array.array('f', [0.0] * int(seconds*rate)).tobytes()
            build_previews(root, decode=decode)
            manifest = json.loads((root/'target-previews.json').read_text())
            self.assertEqual(manifest['datasetID'], dataset['id'])
            preview = manifest['previews'][0]
            self.assertEqual(preview['sampleTime'], 10.500031)
            self.assertEqual(preview['audioSHA256'], digest)
            self.assertLessEqual(preview['sampleTime']-preview['actualFirstFrameSeconds'],1/16000)
            for key, frames in [('short',4000),('context',80000)]:
                with wave.open(str(root/preview[key]),'rb') as stream:
                    self.assertEqual(stream.getnframes(),frames)
                    self.assertEqual(stream.getframerate(),16000)
            with self.assertRaises(ValueError): build_previews(root,decode=decode)
            (root/'target-previews.json').unlink()
            import shutil
            shutil.rmtree(root/'target-previews')
            media.write_bytes(b'changed public media')
            with self.assertRaises(ValueError): build_previews(root,decode=decode)
            self.assertFalse((root/'target-previews').exists())


if __name__ == '__main__': unittest.main()
