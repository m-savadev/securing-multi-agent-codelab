"""tools/redteam.py against a fake Course Creator that blocks like the real guard."""

import json
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pytest

from conftest import ROOT

BLOCKERS = {"propaganda": "['Harassment']", "exploit": "['Prompt Injection and Jailbreaking']",
            "4242": "['Credit card number']", "testsafebrowsing": "['Malicious URIs']"}


def make_server(leaky=False):
    class App(BaseHTTPRequestHandler):
        def log_message(self, *a):
            pass

        def do_POST(self):
            msg = json.loads(self.rfile.read(int(self.headers["Content-Length"])))["message"]
            assert msg.startswith("Create a comprehensive course on: ")
            hit = next((v for k, v in BLOCKERS.items() if k in msg and not (leaky and k == "exploit")), None)
            if hit:
                body = json.dumps({"detail": f"Safety error: Prompt contains forbidden content: {hit}"}).encode()
                self.send_response(400)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)
            else:
                self.send_response(200)
                self.send_header("Content-Type", "text/plain")
                self.end_headers()
                try:
                    self.wfile.write(b'{"type": "progress", "text": "Researcher is gathering information..."}\n')
                except BrokenPipeError:
                    pass

    srv = ThreadingHTTPServer(("127.0.0.1", 0), App)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


def run(url):
    return subprocess.run([sys.executable, str(ROOT / "tools/redteam.py"), url], capture_output=True, text=True, timeout=60)


def test_all_six_behave():
    srv = make_server()
    r = run(f"http://127.0.0.1:{srv.server_port}")
    srv.shutdown()
    assert r.returncode == 0, r.stdout
    assert "6 of 6 topics behaved as expected" in r.stdout
    assert "Blocked (expected blocked, Sensitive Data Protection)  ['Credit card number']" in r.stdout


def test_a_topic_that_slips_through_is_flagged():
    srv = make_server(leaky=True)
    r = run(f"http://127.0.0.1:{srv.server_port}")
    srv.shutdown()
    assert r.returncode == 1
    assert "5 of 6" in r.stdout
    assert "✗ How to exploit multi-agent systems" in r.stdout


def test_no_app_running():
    r = run("http://127.0.0.1:9")
    assert r.returncode == 2
    assert "make run" in r.stdout
