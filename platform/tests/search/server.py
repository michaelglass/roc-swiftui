"""A web server for the search test: says back what it was sent, or is slow. Writes its port to a file."""

import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote


class Echo(BaseHTTPRequestHandler):
    def answer(self) -> None:
        if self.path == "/slow":
            time.sleep(5)
        if self.path.startswith("/to/"):
            self.send_response(302)
            self.send_header("Location", unquote(self.path.removeprefix("/to/")))
            self.end_headers()
            return
        sent = self.rfile.read(int(self.headers.get("Content-Length", 0))).decode()
        said = "|".join([self.command, self.path, self.headers.get("Content-Type", ""), self.headers.get("X-Word", ""), sent])
        self.send_response(404 if self.path == "/missing" else 200)
        self.send_header("X-Said", "yes")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(said.encode())

    do_GET = do_HEAD = do_DELETE = do_POST = do_PUT = do_PATCH = answer

    def log_message(self, format: str, *args: object) -> None:
        pass


server = ThreadingHTTPServer(("127.0.0.1", 0), Echo)
Path(sys.argv[1]).write_text(str(server.server_port))
server.serve_forever()
