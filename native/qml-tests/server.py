#!/usr/bin/env python3
"""A few answers a site might give, for tst_nooz.qml."""
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

FEED = "<rss><channel><title>Zażółć</title><item><title>One</title></item></channel></rss>".encode()


class Site(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/slow":
            time.sleep(3)
        status, headers, body = {
            "/feed.xml": (200, {"Content-Type": "application/rss+xml; charset=utf-8"}, FEED),
            "/slow": (200, {}, FEED),
            "/moved": (301, {"Location": "/feed.xml"}, b""),
            "/large": (200, {}, b"x" * 300000),
        }.get(self.path, (404, {}, b"no"))
        try:
            self.send_response(status)
            for k, v in headers.items():
                self.send_header(k, v)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def log_message(self, *args):
        pass


ThreadingHTTPServer(("127.0.0.1", 8765), Site).serve_forever()
