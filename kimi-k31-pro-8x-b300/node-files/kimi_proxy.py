#!/usr/bin/env python3
"""Tiny local proxy: forwards to the vLLM server and rewrites the 'developer'
message role to 'system', which Kimi's chat template accepts. Listens on 127.0.0.1 only."""
import json, sys, http.client
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
UP_HOST, UP_PORT, PORT = "127.0.0.1", 8000, 8001
HOP = {"connection","keep-alive","transfer-encoding","content-length","host","proxy-connection","upgrade"}

def fix_roles(obj):
    n = 0
    for key in ("input", "messages"):
        items = obj.get(key)
        if isinstance(items, list):
            for it in items:
                if isinstance(it, dict) and it.get("role") == "developer":
                    it["role"] = "system"; n += 1
    return n

class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def _go(self):
        body = b""
        ln = int(self.headers.get("content-length") or 0)
        if ln: body = self.rfile.read(ln)
        note = ""
        if body and "json" in (self.headers.get("content-type") or ""):
            try:
                obj = json.loads(body); n = fix_roles(obj)
                if n: body = json.dumps(obj).encode(); note = f" [developer->system x{n}]"
            except Exception as e: note = f" [body not rewritten: {e}]"
        hdrs = {k: v for k, v in self.headers.items() if k.lower() not in HOP}
        hdrs["Content-Length"] = str(len(body))
        up = http.client.HTTPConnection(UP_HOST, UP_PORT, timeout=3600)
        up.request(self.command, self.path, body=body or None, headers=hdrs)
        r = up.getresponse()
        self.send_response(r.status)
        for k, v in r.getheaders():
            if k.lower() not in HOP: self.send_header(k, v)
        self.send_header("Transfer-Encoding", "chunked"); self.send_header("Connection", "close")
        self.end_headers()
        try:
            while True:
                chunk = r.read1(65536)
                if not chunk: break
                self.wfile.write(b"%x\r\n%s\r\n" % (len(chunk), chunk)); self.wfile.flush()
            self.wfile.write(b"0\r\n\r\n"); self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError): pass
        finally: up.close(); self.close_connection = True
        sys.stderr.write(f"{self.command} {self.path} -> {r.status}{note}\n"); sys.stderr.flush()
    do_GET = do_POST = do_DELETE = _go
    def log_message(self, *a): pass

ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
