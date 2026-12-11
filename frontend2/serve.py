#!/usr/bin/env python3
"""
Çanakkale Atlası (frontend2) yerel geliştirme sunucusu.

Statik HTML/CSS/JS dosyalarını sunar ve /api/* ile /uploads/* isteklerini
mevcut backend sunucusuna yönlendirir (varsayılan: https://api.adimadimcanakkale.com.tr).

Kullanım:
  python3 serve.py
  BACKEND_URL=http://localhost:5240 PORT=8765 python3 serve.py
"""

import http.server
import os
import socketserver
import urllib.error
import urllib.request

PORT = int(os.environ.get("PORT", "8765"))
BACKEND_URL = os.environ.get("BACKEND_URL", "https://api.adimadimcanakkale.com.tr").rstrip("/")
ROOT_DIR = os.path.dirname(os.path.abspath(__file__))


class AtlasDevHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=ROOT_DIR, **kwargs)

    def end_headers(self):
        self.send_header("Cache-Control", "no-store, no-cache, must-revalidate")
        super().end_headers()

    def do_GET(self):
        if self.path.startswith("/api/") or self.path.startswith("/uploads/"):
            self._proxy_get()
            return
        super().do_GET()

    def _proxy_get(self):
        target = f"{BACKEND_URL}{self.path}"
        req = urllib.request.Request(
            target,
            headers={
                "Accept": self.headers.get("Accept", "*/*"),
                "User-Agent": "CanakkaleAtlasi-DevProxy/1.0",
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=15) as resp:
                body = resp.read()
                self.send_response(resp.status)
                content_type = resp.headers.get("Content-Type")
                if content_type:
                    self.send_header("Content-Type", content_type)
                self.send_header("Content-Length", str(len(body)))
                self.send_header("Cache-Control", "no-cache")
                self.end_headers()
                self.wfile.write(body)
        except urllib.error.HTTPError as e:
            body = e.read()
            self.send_response(e.code)
            self.send_header("Content-Type", e.headers.get("Content-Type", "application/json"))
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        except Exception as e:
            msg = f'{{"message":"Proxy hatasi: {e}"}}'.encode("utf-8")
            self.send_response(502)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(msg)))
            self.end_headers()
            self.wfile.write(msg)


class ReusableTCPServer(socketserver.ThreadingMixIn, socketserver.TCPServer):
    allow_reuse_address = True


if __name__ == "__main__":
    with ReusableTCPServer(("0.0.0.0", PORT), AtlasDevHandler) as httpd:
        print(f"Canakkale Atlasi -> http://localhost:{PORT} (API: {BACKEND_URL})", flush=True)
        httpd.serve_forever()
