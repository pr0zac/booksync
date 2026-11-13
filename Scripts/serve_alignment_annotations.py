#!/usr/bin/env python3
"""Serve the generated public listening workspace on localhost, with audio seeking."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import argparse
import re
from urllib.parse import unquote, urlsplit


def make_server(directory, port=8765):
    directory = Path(directory).resolve(strict=True)
    types = {".html":"text/html; charset=utf-8", ".css":"text/css; charset=utf-8", ".mjs":"text/javascript; charset=utf-8",
             ".json":"application/json", ".mp3":"audio/mpeg", ".m4b":"audio/mp4", ".wav":"audio/wav"}
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            self.serve(send_body=True)

        def do_HEAD(self):
            self.serve(send_body=False)

        def serve(self, send_body):
            self.connection.settimeout(15)
            requested = unquote(urlsplit(self.path).path)
            name = "index.html" if requested == "/" else requested.removeprefix("/")
            preview = re.fullmatch(r"target-previews/[A-Za-z0-9-]+\.wav",name) is not None
            if not name or ("/" in name and not preview) or "\\" in name or Path(name).suffix not in types:
                self.send_error(404); return
            path = (directory / name).resolve()
            expected_parent = directory/'target-previews' if preview else directory
            if path.parent != expected_parent or not path.is_file():
                self.send_error(404); return
            try:
                with path.open("rb") as stream:
                    size = path.stat().st_size
                    start, end, partial = 0, size - 1, False
                    requested_range = self.headers.get("Range") if send_body else None
                    if requested_range is not None:
                        match = re.fullmatch(r"bytes=(\d*)-(\d*)", requested_range) if len(requested_range) <= 128 else None
                        valid = bool(match and (match[1] or match[2]) and size)
                        if valid:
                            if match[1]:
                                start = int(match[1]); end = min(size-1, int(match[2])) if match[2] else size-1
                            else:
                                count = int(match[2]); start, end = max(0,size-count), size-1
                                valid = count > 0
                            valid = valid and 0 <= start <= end < size
                        if not valid:
                            self.send_response(416); self.send_header("Content-Range",f"bytes */{size}")
                            self.send_header("Content-Length","0"); self.end_headers(); return
                        partial = True
                    length = end - start + 1
                    self.send_response(206 if partial else 200)
                    self.send_header("Content-Type",types[path.suffix]); self.send_header("Content-Length",str(length))
                    self.send_header("Accept-Ranges","bytes"); self.send_header("X-Content-Type-Options","nosniff")
                    self.send_header("Cache-Control","no-store")
                    if partial: self.send_header("Content-Range",f"bytes {start}-{end}/{size}")
                    self.end_headers()
                    if send_body:
                        stream.seek(start)
                        while length:
                            data = stream.read(min(64*1024,length))
                            if not data: break
                            self.wfile.write(data); length -= len(data)
            except (BrokenPipeError, ConnectionResetError, TimeoutError):
                pass

        def log_message(self, *_):
            pass
    return ThreadingHTTPServer(("127.0.0.1", port), Handler)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory",type=Path)
    parser.add_argument("--port",type=int,default=8765)
    args = parser.parse_args()
    with make_server(args.directory,args.port) as server:
        print(f"Public listening workspace: http://127.0.0.1:{server.server_port}",flush=True)
        try: server.serve_forever()
        except KeyboardInterrupt: pass
