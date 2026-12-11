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
            self._proxy_request("GET")
            return
        super().do_GET()

    def do_HEAD(self):
        if self.path.startswith("/api/") or self.path.startswith("/uploads/"):
            self._proxy_request("HEAD")
            return
        super().do_HEAD()

    def _proxy_request(self, method):
        target = f"{BACKEND_URL}{self.path}"
        headers = {
            "Accept": self.headers.get("Accept", "*/*"),
            "User-Agent": "CanakkaleAtlasi-DevProxy/1.0",
        }
        for hdr in ("Range", "If-None-Match", "If-Modified-Since"):
            val = self.headers.get(hdr)
            if val:
                headers[hdr] = val

        req = urllib.request.Request(target, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                self.send_response(resp.status)
                for hdr in (
                    "Content-Type",
                    "Content-Length",
                    "Content-Range",
                    "Accept-Ranges",
                    "ETag",
                    "Last-Modified",
                ):
                    val = resp.headers.get(hdr)
                    if val:
                        self.send_header(hdr, val)
                self.send_header(
                    "Cache-Control",
                    resp.headers.get("Cache-Control", "no-cache"),
                )
                self.end_headers()
                if method != "HEAD":
                    while True:
                        chunk = resp.read(65536)
                        if not chunk:
                            break
                        self.wfile.write(chunk)
        except (BrokenPipeError, ConnectionResetError):
            # Tarayıcı video/medya aralığını değiştirirken bağlantıyı kapatabilir.
            return
        except urllib.error.HTTPError as e:
            body = b"" if method == "HEAD" else e.read()
            self.send_response(e.code)
            self.send_header("Content-Type", e.headers.get("Content-Type", "application/json"))
            for hdr in ("Content-Range", "Accept-Ranges"):
                val = e.headers.get(hdr)
                if val:
                    self.send_header(hdr, val)
            if method != "HEAD":
                self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            if method != "HEAD" and body:
                self.wfile.write(body)
        except Exception as e:
            msg = f'{{"message":"Proxy hatasi: {e}"}}'.encode("utf-8")
            self.send_response(502)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(msg)))
            self.end_headers()
            if method != "HEAD":
                self.wfile.write(msg)


class ReusableTCPServer(socketserver.ThreadingMixIn, socketserver.TCPServer):
    allow_reuse_address = True


if __name__ == "__main__":
    with ReusableTCPServer(("0.0.0.0", PORT), AtlasDevHandler) as httpd:
        print(f"Canakkale Atlasi -> http://localhost:{PORT} (API: {BACKEND_URL})", flush=True)
        httpd.serve_forever()
