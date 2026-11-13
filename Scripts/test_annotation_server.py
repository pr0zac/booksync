import http.client
from pathlib import Path
import tempfile
import threading
import unittest
from serve_alignment_annotations import make_server


class AnnotationServerTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        (self.root / "alice.m4b").write_bytes(b"0123456789")
        (self.root / "index.html").write_text("public annotation page")
        (self.root / "not-public.txt").write_text("do not serve")
        self.server = make_server(self.root, 0)
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()

    def tearDown(self):
        self.server.shutdown(); self.server.server_close(); self.thread.join()
        self.temporary.cleanup()

    def request(self, path, method="GET", headers=None):
        connection = http.client.HTTPConnection("127.0.0.1", self.server.server_port, timeout=3)
        connection.request(method, path, headers=headers or {})
        response = connection.getresponse()
        result = response.status, dict(response.getheaders()), response.read()
        connection.close()
        return result

    def test_audio_seek_returns_only_requested_bytes_and_mp4_type(self):
        status, headers, body = self.request("/alice.m4b", headers={"Range":"bytes=2-5"})
        self.assertEqual((status, body), (206, b"2345"))
        self.assertEqual(headers["Content-Range"], "bytes 2-5/10")
        self.assertEqual(headers["Content-Type"], "audio/mp4")
        self.assertEqual(headers["Accept-Ranges"], "bytes")
        self.assertEqual(self.request("/alice.m4b", headers={"Range":"bytes=-3"})[2], b"789")
        self.assertEqual(self.request("/alice.m4b", headers={"Range":"bytes=7-"})[2], b"789")

    def test_invalid_or_multiple_ranges_fail_without_sending_media(self):
        for value in ["bytes=10-", "bytes=4-2", "bytes=-0", "bytes=0-1,4-5", "bytes=x-3"]:
            status, headers, _ = self.request("/alice.m4b", headers={"Range":value})
            self.assertEqual(status, 416)
            self.assertEqual(headers["Content-Range"], "bytes */10")

    def test_exact_pcm_diagnostic_clips_are_served_as_wav_with_bounded_ranges(self):
        (self.root / "moment.wav").write_bytes(b"RIFF012345WAVE")
        status, headers, body = self.request("/moment.wav", headers={"Range":"bytes=0-3"})
        self.assertEqual((status, body), (206, b"RIFF"))
        self.assertEqual(headers["Content-Type"], "audio/wav")
        self.assertEqual(headers["Content-Length"], "4")

    def test_target_preview_subdirectory_allows_only_contained_named_wavs(self):
        clips = self.root / 'target-previews'; clips.mkdir()
        (clips/'alice-heldOut-001-short.wav').write_bytes(b'RIFFtestWAVE')
        status, headers, body = self.request('/target-previews/alice-heldOut-001-short.wav',headers={'Range':'bytes=0-3'})
        self.assertEqual((status,body),(206,b'RIFF'))
        self.assertEqual(headers['Content-Type'],'audio/wav')
        (clips/'alice-escape.wav').symlink_to(self.root/'index.html')
        for name in ['target-previews/../index.html','target-previews/%2e%2e/index.html',
                     'target-previews/alice-escape.wav','other/alice.wav','target-previews/nested/alice.wav']:
            self.assertEqual(self.request('/'+name)[0],404)

    def test_only_workspace_assets_are_readable_and_head_has_no_body(self):
        self.assertEqual(self.request("/")[2], b"public annotation page")
        status, headers, body = self.request("/alice.m4b", "HEAD")
        self.assertEqual((status, body), (200, b""))
        self.assertEqual(headers["Content-Length"], "10")
        for path in ["/../index.html", "/%2e%2e/index.html", "/not-public.txt", "/missing.json"]:
            self.assertEqual(self.request(path)[0], 404)
        self.assertEqual(self.request("/index.html", "POST")[0], 501)
        self.assertEqual((self.root / "index.html").read_text(), "public annotation page")


if __name__ == "__main__":
    unittest.main()
