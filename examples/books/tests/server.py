#!/usr/bin/env python3
"""Local stand-in for Open Library, the covers API, Gutenberg, and the
Internet Archive, so the books tests need no network.

Usage: server.py FIXTURES LOG PORT_FILE
Appends one line per request ("METHOD PATH") to LOG and writes the chosen
port to PORT_FILE. Covers, Gutenberg, and Internet Archive answer with a
redirect first, as the real sites do.
"""
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

fixtures, log, port_file = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def send(self, code, body=b"", ctype="text/plain", location=None):
        self.send_response(code)
        if location:
            self.send_header("Location", location)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        path = urlparse(self.path).path
        with log.open("a") as f:
            f.write("GET " + self.path + "\n")
        if path == "/search.json":
            self.send(200, (fixtures / "search-response.json").read_bytes(),
                      "application/json")
        elif path == "/search-broken.json":
            self.send(500, b"broken")
        elif path.startswith("/b/id/") and path.endswith("-L.jpg"):
            self.send(302, b"", location="/files/cover.jpg")
        elif path == "/files/cover.jpg":
            self.send(200, (fixtures / "cover.jpg").read_bytes(), "image/jpeg")
        elif path.startswith("/ebooks/") and path.endswith(".txt.utf-8"):
            ident = path[len("/ebooks/"):-len(".txt.utf-8")]
            self.send(302, b"", location="/cache/pg" + ident + ".txt")
        elif path.startswith("/cache/pg"):
            self.send(200, (fixtures / "gutenberg.txt").read_bytes())
        elif path.startswith("/download/"):
            parts = path.split("/")
            if len(parts) == 4 and parts[3] == parts[2] + "_djvu.txt":
                if parts[2] == "refused":
                    self.send(403, b"lending only")
                else:
                    self.send(302, b"", location="/items" + path)
                return
            self.send(404, b"missing")
        elif path.startswith("/items/download/"):
            self.send(200, (fixtures / "archive.txt").read_bytes())
        else:
            self.send(404, b"missing")


server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
port_file.write_text(str(server.server_address[1]))
server.serve_forever()
