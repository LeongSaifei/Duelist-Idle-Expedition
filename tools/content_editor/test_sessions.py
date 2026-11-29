import unittest
from unittest.mock import patch
from uuid import uuid4

from server import EditorSessions


class EditorSessionsTest(unittest.TestCase):
    def setUp(self):
        self.now = 0
        clock = patch("server.monotonic", side_effect=lambda: self.now)
        clock.start()
        self.addCleanup(clock.stop)
        self.sessions = EditorSessions()
        self.first = str(uuid4())
        self.second = str(uuid4())

    def test_idle_startup_expires(self):
        self.now = self.sessions.STARTUP_GRACE - 1
        self.assertFalse(self.sessions.expired())
        self.now += 1
        self.assertTrue(self.sessions.expired())

    def test_last_tab_closes_after_grace(self):
        self.sessions.update(self.first, True)
        self.sessions.update(self.second, True)
        self.sessions.update(self.first, False)
        self.now += self.sessions.CLOSE_GRACE
        self.assertFalse(self.sessions.expired())
        self.sessions.update(self.second, False)
        self.now += self.sessions.CLOSE_GRACE - 1
        self.assertFalse(self.sessions.expired())
        self.now += 1
        self.assertTrue(self.sessions.expired())

    def test_reload_and_heartbeat_replace_expiring_tab(self):
        self.sessions.update(self.first, True)
        self.sessions.update(self.first, False)
        self.now += self.sessions.CLOSE_GRACE - 1
        self.sessions.update(self.second, True)
        self.now += self.sessions.HEARTBEAT_TIMEOUT - 1
        self.assertFalse(self.sessions.expired())
        self.sessions.update(self.second, True)
        self.now += 1
        self.assertFalse(self.sessions.expired())
        self.now += self.sessions.HEARTBEAT_TIMEOUT
        self.assertTrue(self.sessions.expired())
