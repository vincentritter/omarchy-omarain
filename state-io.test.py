#!/usr/bin/python3
import http.client
import importlib.util
import io
import socket
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path
from unittest import mock


def load_helper():
    path = Path(__file__).resolve().with_name("state-io.py")
    spec = importlib.util.spec_from_file_location("state_io", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class FakeResponse:
    def __init__(self, chunks, delay=0.0):
        self._chunks = list(chunks)
        self._delay = delay

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False

    def read1(self, n=-1):
        if self._delay:
            time.sleep(self._delay)
        if not self._chunks:
            return b""
        chunk = self._chunks.pop(0)
        if n > 0 and len(chunk) > n:
            self._chunks.insert(0, chunk[n:])
            return chunk[:n]
        return chunk


class FakeOpener:
    def __init__(self, response=None, open_delay=0.0):
        self._response = response
        self._open_delay = open_delay

    def open(self, req, timeout=None):
        if self._open_delay:
            time.sleep(self._open_delay)
        return self._response


class FetchRequestTest(unittest.TestCase):
    def test_fetch_sends_a_named_user_agent(self):
        helper = load_helper()
        req = helper.fetch_request("https://get.geojs.io/v1/ip/geo.json")
        headers = {key.lower(): value for key, value in req.header_items()}
        self.assertEqual(headers.get("user-agent"), "Omarain/1.2")

    def test_fetch_returns_valid_json_within_deadline(self):
        helper = load_helper()
        payload = b'{"current":{"weather_code":61}}'
        opener = FakeOpener(FakeResponse([payload]))
        data = helper.fetch(
            "https://api.open-meteo.com/v1/forecast?latitude=1&longitude=2",
            timeout=1.0,
            opener=opener,
        )
        self.assertEqual(data, payload)

    def test_fetch_enforces_deadline_during_connect_or_headers(self):
        helper = load_helper()
        opener = FakeOpener(FakeResponse([b"{}"]), open_delay=1.0)
        started = time.monotonic()
        with self.assertRaises(TimeoutError):
            helper.fetch(
                "https://api.open-meteo.com/v1/forecast?latitude=1&longitude=2",
                timeout=0.15,
                opener=opener,
            )
        self.assertLess(time.monotonic() - started, 0.7)

    def test_fetch_enforces_deadline_against_slow_drip_body(self):
        helper = load_helper()
        opener = FakeOpener(FakeResponse([b"{" ] + [b" "] * 40 + [b"}"], delay=0.04))
        started = time.monotonic()
        with self.assertRaises(TimeoutError):
            helper.fetch(
                "https://api.open-meteo.com/v1/forecast?latitude=1&longitude=2",
                timeout=0.18,
                opener=opener,
            )
        self.assertLess(time.monotonic() - started, 0.7)

    def test_read_response_bounded_enforces_deadline_on_trickling_socket(self):
        helper = load_helper()
        client, server = socket.socketpair()
        stop = threading.Event()

        def trickle():
            try:
                server.sendall(
                    b"HTTP/1.1 200 OK\r\n"
                    b"Content-Length: 100\r\n"
                    b"\r\n"
                )
                for _ in range(100):
                    if stop.wait(0.04):
                        break
                    server.sendall(b" ")
            except OSError:
                pass
            finally:
                server.close()

        writer = threading.Thread(target=trickle, daemon=True)
        writer.start()
        resp = None
        try:
            client.settimeout(2.0)
            resp = http.client.HTTPResponse(client)
            resp.begin()
            started = time.monotonic()
            with self.assertRaises(TimeoutError):
                helper.read_response_bounded(resp, time.monotonic() + 0.18, max_bytes=1024)
            self.assertLess(time.monotonic() - started, 0.7)
        finally:
            stop.set()
            if resp is not None:
                resp.close()
            client.close()
            writer.join(timeout=1.0)

    def test_read_response_bounded_rejects_oversized_body(self):
        helper = load_helper()
        resp = FakeResponse([b"a" * 32, b"b" * 33])
        with self.assertRaises(PermissionError):
            helper.read_response_bounded(resp, time.monotonic() + 1.0, max_bytes=64)

    def test_same_host_redirect_rejects_userinfo_and_cross_host(self):
        helper = load_helper()
        handler = helper.SameHostRedirect()
        req = helper.fetch_request("https://api.open-meteo.com/v1/forecast")
        self.assertIsNotNone(
            handler.redirect_request(
                req, None, 302, "Found", {}, "https://api.open-meteo.com/v1/forecast?x=1"
            )
        )
        self.assertIsNone(
            handler.redirect_request(
                req, None, 302, "Found", {}, "https://user:pass@api.open-meteo.com/v1/forecast"
            )
        )
        self.assertIsNone(
            handler.redirect_request(
                req, None, 302, "Found", {}, "https://@api.open-meteo.com/v1/forecast"
            )
        )
        self.assertIsNone(
            handler.redirect_request(
                req, None, 302, "Found", {}, "https://evil.example/v1/forecast"
            )
        )
        self.assertIsNone(
            handler.redirect_request(
                req, None, 302, "Found", {}, "http://api.open-meteo.com/v1/forecast"
            )
        )
        self.assertIsNone(
            handler.redirect_request(
                req, None, 302, "Found", {}, "https://api.open-meteo.com:8443/v1/forecast"
            )
        )
        with self.assertRaises(PermissionError):
            helper.fetch_request("https://@api.open-meteo.com/v1/forecast")

    def test_read_does_not_create_missing_state_directory(self):
        helper = load_helper()
        with tempfile.TemporaryDirectory() as home:
            fake_pw = mock.Mock(pw_dir=home)
            stdout = io.StringIO()
            with mock.patch.object(helper.pwd, "getpwuid", return_value=fake_pw), \
                 mock.patch.object(sys, "argv", ["state-io.py", "read", "omarain.json"]), \
                 mock.patch.object(sys, "stdout", stdout):
                helper.main()
            self.assertEqual(stdout.getvalue(), "")
            self.assertFalse((Path(home) / ".local").exists())


if __name__ == "__main__":
    unittest.main()
