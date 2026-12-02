"""
GlitchTip smoke tests (template).

Runs inside the `tests` compose service against the `web` service over the
compose network. Standard library only, so no dependencies are installed.

Environment:
  TEST_BASE_URL       Base URL of GlitchTip (default: http://web:8000)
  GLITCHTIP_TEST_DSN  Optional. Project DSN copied from the GlitchTip UI.
                      Enables the event-ingest test.
"""

import json
import os
import time
import unittest
import urllib.error
import urllib.request
import uuid
from urllib.parse import urlparse

BASE_URL = os.environ.get("TEST_BASE_URL", "http://web:8000").rstrip("/")
DSN = os.environ.get("GLITCHTIP_TEST_DSN", "").strip()
TIMEOUT = 10
READY_TIMEOUT = 180  # migrations on first boot can take a while


def http(method, path, body=None, headers=None):
    """Return (status, body_text, headers). Never raises on HTTP error codes."""
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        BASE_URL + path, data=data, method=method, headers=headers or {}
    )
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
            return resp.status, resp.read().decode("utf-8", "replace"), resp.headers
    except urllib.error.HTTPError as err:
        return err.code, err.read().decode("utf-8", "replace"), err.headers


def wait_until_ready():
    deadline = time.time() + READY_TIMEOUT
    last_error = None
    while time.time() < deadline:
        try:
            status, _, _ = http("GET", "/_health/")
            if status == 200:
                return
            last_error = f"HTTP {status}"
        except OSError as err:  # connection refused while the container boots
            last_error = str(err)
        time.sleep(2)
    raise RuntimeError(f"GlitchTip not ready at {BASE_URL} after {READY_TIMEOUT}s: {last_error}")


def setUpModule():
    wait_until_ready()


class GlitchTipHealthTests(unittest.TestCase):
    """Basic reachability. These need no account and no DSN."""

    def test_health_endpoint_returns_200(self):
        status, _, _ = http("GET", "/_health/")
        self.assertEqual(status, 200)

    def test_home_page_is_served_as_html(self):
        status, body, headers = http("GET", "/")
        self.assertEqual(status, 200)
        self.assertIn("text/html", headers.get("Content-Type", ""))
        self.assertIn("GlitchTip", body)

    def test_api_rejects_anonymous_requests(self):
        status, _, _ = http("GET", "/api/0/organizations/")
        self.assertIn(status, (401, 403), "organizations API must require auth")

    def test_unknown_path_returns_404(self):
        status, _, _ = http("GET", f"/does-not-exist-{uuid.uuid4().hex}/")
        self.assertEqual(status, 404)


@unittest.skipUnless(DSN, "set GLITCHTIP_TEST_DSN in .env to run the ingest test")
class GlitchTipIngestTests(unittest.TestCase):
    """Sends a real event to the store endpoint, the same path an SDK uses."""

    @classmethod
    def setUpClass(cls):
        parsed = urlparse(DSN)
        cls.public_key = parsed.username
        cls.project_id = parsed.path.strip("/").split("/")[-1]
        if not cls.public_key or not cls.project_id:
            raise ValueError("GLITCHTIP_TEST_DSN must look like https://<key>@host/<project_id>")

    def test_store_endpoint_accepts_event(self):
        event_id = uuid.uuid4().hex
        event = {
            "event_id": event_id,
            "message": "glitchtip template test event",
            "level": "error",
            "platform": "python",
            "timestamp": time.time(),
            "tags": {"source": "devops-template-test"},
        }
        headers = {
            "Content-Type": "application/json",
            "X-Sentry-Auth": (
                f"Sentry sentry_version=7, sentry_key={self.public_key}, "
                "sentry_client=devops-template-test/1.0"
            ),
        }
        status, body, _ = http("POST", f"/api/{self.project_id}/store/", event, headers)
        self.assertEqual(status, 200, body)
        self.assertEqual(json.loads(body).get("event_id"), event_id)


if __name__ == "__main__":
    unittest.main()
