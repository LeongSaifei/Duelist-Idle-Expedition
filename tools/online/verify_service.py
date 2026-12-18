"""Run with python -m tools.online.verify_service. No account service or live database required."""
import os
import random
import sqlite3
import tempfile
import unittest
from contextlib import closing
from pathlib import Path
from unittest.mock import patch

from fastapi import BackgroundTasks, HTTPException

from . import app as service
from .backup import snapshot


class Rooms(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        database = patch.object(service, "DATABASE", str(Path(tmp.name) / "test.sqlite3"))
        database.start()
        self.addCleanup(database.stop)
        service.rooms.clear()
        service.limits.clear()
        self.tasks = BackgroundTasks()
        self.code = ""

    def do(self, user, action, **fields):
        return service.room_action(user, user, action, dict(code=self.code, **fields), self.tasks)

    def test_email(self):
        for invalid in ["legacy_user", "a@b", "a@b..com", "a@-b.org", "a b@foo.net", "a..b@foo.net",
                        "u@" + "b"*64 + ".net", "a@b@c.org", None]:
            with self.assertRaises(HTTPException):
                service.normalize_email(invalid)
        with tempfile.TemporaryDirectory() as folder, patch.dict(os.environ, CREDENTIALS_DIRECTORY=folder):
            (Path(folder) / "email-key").write_bytes(os.urandom(32))
            email = service.normalize_email("  Test+1@Example.ORG ")
            self.assertEqual(email, "test+1@example.org")
            name = service.email_handle(email)
            self.assertEqual(name, service.email_handle("test+1@example.org"))
            self.assertNotEqual(name, service.email_handle("test@example.org"))
            self.assertRegex(name, r"^e_[a-z2-7]{22}$")
            self.assertEqual(service.public_name({"id":"abcd123456", "username":name}), "P-ABCD1234")
            self.assertEqual(service.public_name({"username":"old_player"}), "old_player")

    def test_draft(self):
        rng = random.Random(31)
        sizes = set()
        seen = set()
        for _ in range(500):
            bans = rng.sample(list(service.JOBS), 2)
            ids = service.draft(bans, rng)
            self.assertFalse(set(ids).intersection(bans))
            self.assertEqual(len(set(ids)), 5)
            jobs = [service.JOBS[x] for x in ids]
            self.assertIn("cleric", jobs)
            self.assertIn("knight", jobs)
            sizes.add(len(set(jobs)))
            seen.update(ids)
        self.assertEqual(sizes, {4, 5})
        self.assertEqual(len(seen), 25)

    def test_two_seats(self):
        self.code = self.do("a", "create", stage=17)["code"]
        with self.assertRaises(HTTPException):
            self.do("a", "join")
        self.do("b", "join")
        with self.assertRaises(HTTPException):
            self.do("c", "join")
        with self.assertRaises(HTTPException):
            self.do("b", "ban", hero="rogue")
        self.do("a", "ban", hero="rogue")
        with self.assertRaises(HTTPException):
            self.do("b", "ban", hero="rogue")
        ready = self.do("b", "ban", hero="ranger")
        self.assertEqual(ready["heroes"], self.do("a", "status")["heroes"])
        gear = {"weapon": list(range(5)), "armor": list(range(5)), "trinket": [4,1,2,3,0]}
        plan = {"cells": [[2,3],[2,4],[0,3],[0,4],[1,2]], "gear": gear}
        with self.assertRaises(HTTPException):
            self.do("a", "lock", plan=dict(plan, gear=dict(gear, armor=[0]*5)))
        with self.assertRaises(HTTPException):
            self.do("a", "lock", plan=dict(plan, cells=[[1,1]]*5))
        self.do("a", "lock", plan=plan)
        service.rooms.clear()
        service.recover_rooms()
        self.assertEqual(self.do("a", "status")["mine"], plan)
        with self.assertRaises(HTTPException):
            self.do("a", "lock", plan=plan)
        other = self.do("b", "status")
        for field in ("mine", "plans", "seed", "scores"):
            self.assertNotIn(field, other)
        both = self.do("b", "lock", plan=plan, ticks=1)
        self.assertEqual(both["phase"], "running")
        self.assertEqual(both["plans"], [plan, plan])
        service.race_slots.release()  # the pending task was lost with the old process
        with patch.object(service, "worker", return_value={"scores": [{"clear":True,"ticks":99}]*2}), \
                patch.object(service, "Thread") as thread:
            service.recover_rooms()
            thread.return_value.start.assert_called_once()
            thread.call_args.kwargs["target"](*thread.call_args.kwargs["args"])
        service.recover_rooms()
        self.assertEqual(self.do("b", "status")["winner"], -1)
        # Keep the room alive for rematch: re-plan with same heroes on a new map, then re-ban.
        same_heroes = self.do("a", "status")["heroes"]
        replan = self.do("a", "rematch", mode="plan", stage=20)
        self.assertEqual(replan["phase"], "plan")
        self.assertEqual(replan["stage"], 20)
        self.assertEqual(replan["round"], 2)
        self.assertEqual(replan["heroes"], same_heroes)
        self.assertEqual(replan["locked"], [False, False])
        service.rooms[self.code]["phase"] = "done"
        service.rooms[self.code]["winner"] = 0
        service.rooms[self.code]["scores"] = [{"clear": True, "ticks": 90}, {"clear": True, "ticks": 100}]
        reban = self.do("b", "rematch", mode="ban", stage=24)
        self.assertEqual(reban["phase"], "ban")
        self.assertEqual(reban["stage"], 24)
        self.assertEqual(reban["round"], 3)
        self.assertEqual(reban["bans"], [])
        self.assertEqual(reban["heroes"], [])
        service.rooms[self.code]["phase"] = "done"
        service.rooms[self.code]["seed"] = 123
        service.rooms[self.code]["winner"] = -1
        service.rooms[self.code]["scores"] = [{"clear": True, "ticks": 99}] * 2
        self.do("a", "leave")
        remaining = self.do("b", "status")
        self.assertEqual(remaining["winner"], -1)
        self.assertEqual(remaining["present"], [False, True])
        with self.assertRaises(HTTPException) as exc:
            self.do("b", "rematch", mode="ban", stage=17)
        self.assertEqual(exc.exception.status_code, 409)
        self.do("b", "leave")
        service.recover_rooms()
        self.assertFalse(service.rooms)

    def test_room_expiry(self):
        self.code = self.do("a", "create", stage=17)["code"]
        with patch.object(service.time, "time", return_value=service.rooms[self.code]["expires"]):
            service.recover_rooms()
            self.assertFalse(service.rooms)

    def test_away(self):
        def simulate(body):
            progress = body["state"]
            if "start" in body:
                progress["ticks"] += body["end"] - body["start"]
            return dict(valid=True, state=progress, runs=body["runs"])

        state = {"version": 17, "five_class": {}, "ticks": 0}
        with patch.object(service, "worker", side_effect=simulate), patch.object(service.time, "time") as now:
            now.return_value = 100
            service.cloud("a", {"revision": 0, "state": state, "runs": [{}], "away": True})
            self.assertEqual(service.due_jobs(159), [])
            job, = service.due_jobs(160)
            self.assertTrue(service.advance_one(job, 160))
            self.assertFalse(service.advance_one(job, 160))
            now.return_value = 225
            delayed, = service.due_jobs(225)
            with self.assertRaises(HTTPException):
                service.cloud("a", with_state=True, expected=1)
            claimed = service.cloud("a", with_state=True, expected=2)
            self.assertEqual(claimed["state"]["ticks"], 125)
            self.assertFalse(service.advance_one(delayed, 225))
            self.assertEqual(service.due_jobs(400), [])
            self.assertEqual(service.cloud("a")["revision"], 3)
            service.cloud("b", {"revision": 0, "state": state, "away": True})
            now.return_value += 50000
            held = service.cloud("b", with_state=True, expected=1)
            self.assertEqual(held["state"]["ticks"], 28800)
            self.assertEqual(held["state"]["last_seen"], now.return_value)
            self.assertEqual(service.cloud("b", with_state=True)["state"], held["state"])

    def test_scoring(self):
        quick, slow, lost = {"clear":True,"ticks":32}, {"clear":True,"ticks":33}, {"clear":False,"ticks":2}
        for a, b, result in [(quick,slow,0),(slow,quick,1),(lost,slow,1),(quick,lost,0),(lost,lost,-2),(quick,quick,-1)]:
            self.assertEqual(service.decide([a,b]), result)

    def test_cloud(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(service, "DATABASE", Path(temp) / "test.db"), \
                patch.object(service, "worker", return_value={"valid":True}):
            state = {"version":17}
            data = {"revision":0, "state":state}
            self.assertEqual(service.cloud("a",data)["revision"], 1)
            with self.assertRaises(HTTPException) as exc:
                service.cloud("a",data)
            self.assertEqual(exc.exception.status_code, 409)
            self.assertEqual(service.cloud("a",with_state=True)["state"], state)
            self.assertEqual(service.cloud("b")["revision"], 0)
            with self.assertRaises(HTTPException):
                service.cloud("b",{"revision":0, "state":{"version":6}})
            for revision in range(1, 5):
                service.cloud("a", {"revision":revision, "state":state})
            folder = Path(temp) / "backups"
            folder.mkdir()
            for day in range(1, 8):
                (folder / f"cloud-2000-01-{day:02}.sqlite3").touch()
            snapshot(service.DATABASE, folder)
            snapshot(service.DATABASE, folder)
            copies = sorted(folder.glob("cloud-*.sqlite3"))
            self.assertEqual(len(copies), 7)
            with closing(sqlite3.connect(copies[-1])) as copy:
                self.assertEqual(copy.execute("SELECT MAX(rev) FROM saves").fetchone(), (5,))


if __name__ == "__main__":
    unittest.main()
