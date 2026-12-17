"""Single-process HTTPS upstream. Reuse the existing auth service, never its save table."""

import base64
import hmac
import json
import os
import random
import re
import secrets
import sqlite3
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
from collections import defaultdict, deque
from contextlib import closing
from pathlib import Path
from threading import BoundedSemaphore, RLock

from fastapi import BackgroundTasks, FastAPI, Header, HTTPException, Request


ROOT = Path(__file__).resolve().parents[2]
RULES = json.loads((ROOT / "data/expedition/race.json").read_text("utf-8"))
ROLES = json.loads((ROOT / "data/five_class.json").read_text("utf-8"))["roles"]
MAPS = json.loads((ROOT / "data/expedition/layouts.json").read_text("utf-8"))["maps"]
BOARDS = {n: MAPS[json.loads((ROOT / f"data/expedition/stages/stage_{n:03d}.json").read_text("utf-8"))["board"]]
          for n in RULES["stages"]}
JOBS = {hero: role for role, info in ROLES.items() for hero in info["ids"]}
DATABASE = os.getenv("RACE_DB", "/var/lib/duel-race/cloud.sqlite3")
ENGINE = os.getenv("GODOT_BIN", "/opt/duel-race/godot")
AUTH = "http://127.0.0.1:18080/api/v1/"
app = FastAPI(openapi_url=None, docs_url=None, redoc_url=None)
rooms = {}
limits = defaultdict(deque)
mutex = RLock()
workers = BoundedSemaphore(2)
race_slots = BoundedSemaphore(8)
TTL = 1800


def require(ok, code="invalid", status=422):
    if not ok:
        raise HTTPException(status, detail=code)


def normalize_email(value):
    require(isinstance(value, str), "email")
    address = value.strip().lower()
    local, _, domain = address.partition("@")
    require(address.isascii() and len(address) <= 254 and 1 <= len(local) <= 64, "email")
    require(re.fullmatch(r"[a-z0-9!#$%&'*+/=?^_{}|~.-]+", local)
            and all(local.split(".")), "email")
    labels = domain.split(".")
    require(len(labels) >= 2 and len(labels[-1]) >= 2 and not labels[-1].isdigit()
            and all(re.fullmatch(r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?", s) for s in labels), "email")
    return address


def email_handle(address):
    # Keep the existing account IDs and password verification service. Never send it the address.
    try:
        key = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "email-key").read_bytes()
    except (KeyError, OSError) as exc:
        raise HTTPException(503, "busy") from exc
    require(len(key) == 32, "busy", 503)
    digest = hmac.digest(key, address.encode("ascii"), "sha256")
    return "e_" + base64.b32encode(digest).decode("ascii")[:22].lower()


def public_name(user):
    if re.fullmatch(r"e_[a-z2-7]{22}", user["username"]):
        return "P-" + user["id"][:8].upper()
    return user["username"]


@app.post("/api/v2/auth/{action}")
def email_auth(action: str, data: dict, request: Request):
    require(action in ("register", "login"), "invalid", 404)
    address = normalize_email(data.get("email"))
    password = data.get("password")
    require(isinstance(password, str) and 10 <= len(password) <= 128, "invalid_user")
    body = {"username": email_handle(address), "password": password}
    req = urllib.request.Request(AUTH + "auth/" + action, data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json",
                                          "X-Forwarded-For": request.client.host})
    try:
        with urllib.request.urlopen(req, timeout=10) as reply:
            result = json.load(reply)
    except urllib.error.HTTPError as exc:
        reasons = {401: "credentials", 409: "taken", 422: "invalid_user", 429: "busy"}
        raise HTTPException(exc.code if exc.code in reasons else 503, reasons.get(exc.code, "busy")) from exc
    except (OSError, ValueError) as exc:
        raise HTTPException(503, "busy") from exc
    user = result["user"]
    return {"user": {"id": user["id"], "username": public_name(user)}, "access_token": result["access_token"]}


def account(token, route="auth/me"):
    require(token.startswith("Bearer ") and len(token) < 200 and token.isascii(), "auth", 401)
    req = urllib.request.Request(AUTH + route, headers={"Authorization": token})
    try:
        with urllib.request.urlopen(req, timeout=4) as reply:
            return json.load(reply)
    except urllib.error.HTTPError as exc:
        require(exc.code != 401, "auth", 401)
        raise HTTPException(503, "busy") from exc
    except (OSError, ValueError) as exc:
        raise HTTPException(503, "busy") from exc


def limit(key, count):
    now = time.monotonic()
    with mutex:
        line = limits[key]
        while line and line[0] < now - 60:
            line.popleft()
        require(len(line) < count, "busy", 429)
        line.append(now)
        if len(limits) > 1024:
            for old in [k for k, q in limits.items() if not q or q[-1] < now - 60]:
                del limits[old]


def worker(payload):
    with workers, tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / "input.json"
        path.write_text(json.dumps(payload, ensure_ascii=False, allow_nan=False), "utf-8")
        cmd = [ENGINE, "--headless", "--path", str(ROOT), "--log-file", str(Path(temp) / "engine.log"),
               "--script", "res://tools/online/adjudicate.gd", "--", str(path)]
        proc = subprocess.run(cmd, capture_output=True, timeout=75, env={**os.environ,
                              "DUELIST_BATTLE_CORE": "v2", "XDG_DATA_HOME": temp, "HOME": temp})
        lines = [s[8:] for s in proc.stdout.splitlines() if s.startswith(b"VERDICT ")]
        if proc.returncode or len(lines) != 1 or b"SCRIPT ERROR" in proc.stderr:
            raise RuntimeError("engine")
        return json.loads(lines[0])


def cloud(uid, data=None, with_state=False):
    if data is not None:
        limit((uid, "write"), 6)
        state = data.get("state")
        base = data.get("revision")
        require(type(base) is int and base >= 0 and isinstance(state, dict) and state.get("version") == 17, "save")
        try:
            raw = json.dumps(state, separators=(",", ":"), ensure_ascii=False, allow_nan=False)
            require(len(raw.encode()) <= 1024 * 1024, "save", 413)
            require(worker({"state": state}).get("valid"), "save")
        except (OverflowError, ValueError, RecursionError) as exc:
            raise HTTPException(422, "save") from exc
        except (OSError, RuntimeError, subprocess.SubprocessError) as exc:
            raise HTTPException(503, "busy") from exc
    with closing(sqlite3.connect(DATABASE, timeout=5)) as db, db:
        db.execute("CREATE TABLE IF NOT EXISTS saves (uid TEXT, rev INTEGER, stamp INTEGER, payload TEXT, PRIMARY KEY(uid,rev))")
        if data is not None:
            db.execute("BEGIN IMMEDIATE")
        row = db.execute("SELECT rev,stamp,payload FROM saves WHERE uid=? ORDER BY rev DESC LIMIT 1", (uid,)).fetchone()
        rev, stamp, content = row or (0, 0, None)
        if data is not None:
            require(base == rev, "conflict", 409)
            rev, stamp, content = rev + 1, int(time.time()), raw
            db.execute("INSERT INTO saves VALUES(?,?,?,?)", (uid, rev, stamp, content))
            db.execute("DELETE FROM saves WHERE uid=? AND rev<=?", (uid, rev - 5))
        result = {"revision": rev, "stamp": stamp}
        if with_state:
            require(content is not None, "empty", 404)
            result["state"] = json.loads(content)
        return result


def draft(bans, rng):
    # One of each, or two frontline / damage dealers with a guaranteed healer.
    jobs = ["rogue", "knight", "mage", "ranger", "cleric"]
    if rng.randrange(2):
        jobs[rng.choice([2, 3])] = rng.choice(["rogue", "knight"])
    result = []
    for job in jobs:
        pool = [h for h in ROLES[job]["ids"] if h not in bans and h not in result]
        result.append(rng.choice(pool))
    return result


def validate_plan(room, plan):
    require(isinstance(plan, dict) and set(plan) == {"gear", "cells"})
    gear, cells = plan["gear"], plan["cells"]
    require(isinstance(gear, dict) and gear.keys() == RULES["gear"].keys())
    for order in gear.values():
        require(isinstance(order, list) and len(order) == 5 and all(type(x) is int for x in order)
                and sorted(order) == list(range(5)))
    board = BOARDS[room["stage"]]
    require(isinstance(cells, list) and len(cells) == 5)
    for i, hero in enumerate(room["heroes"]):
        c = cells[i]
        require(isinstance(c, list) and len(c) == 2 and all(type(x) is int for x in c) and c not in cells[:i])
        x, y = c
        require(0 <= x < board["width"] and 0 <= y < board["height"] and board["deployment"][y][x] == "1")
        terrain = board["terrain"][y][x]
        require(terrain != "#" and (terrain != "F" or JOBS[hero] in ("mage", "ranger")))
        require(JOBS[hero] != "cleric" or RULES["gear"]["trinket"][gear["trinket"][i]] != 1, "priest")


def decide(scores):
    a, b = scores
    if not a["clear"] and not b["clear"]:
        return -2
    if a["clear"] != b["clear"]:
        return 0 if a["clear"] else 1
    if a["ticks"] == b["ticks"]:
        return -1
    return 0 if a["ticks"] < b["ticks"] else 1


def adjudicate(room):
    try:
        scores = worker({"room": {k: room[k] for k in ("stage", "heroes", "seed")},
                         "plans": room["plans"]})["scores"]
        with mutex:
            room.update(scores=scores, winner=decide(scores), phase="done", expires=time.monotonic() + TTL)
    except (ValueError, KeyError, RuntimeError, OSError, subprocess.SubprocessError):
        with mutex:
            room["phase"] = "error"
    finally:
        race_slots.release()


def public(room, index):
    result = {k: room[k] for k in ("code", "names", "phase", "stage", "bans", "heroes")}
    result.update(seat=index, locked=[bool(p) for p in room["plans"]])
    if room["plans"][index]:
        result["mine"] = room["plans"][index]
    if room["phase"] in ("running", "done"):
        result.update(plans=room["plans"], seed=room["seed"])
    if room["phase"] == "done":
        result.update(winner=room["winner"], scores=room["scores"])
    return result


def room_action(uid, username, action, data, tasks):
    now = time.monotonic()
    for key in [k for k, r in rooms.items() if r["expires"] < now]:
        del rooms[key]
    current = next((r for r in rooms.values() if uid in r["uids"]), None)
    if action == "status":
        return public(current, current["uids"].index(uid)) if current else {}
    code = data.get("code")
    require(isinstance(code, str) and len(code) <= 8)
    if action in ("create", "join"):
        require(current is None, "already", 409)
        limit((uid, "entry"), 15)
        if action == "create":
            require(len(rooms) < 300, "busy", 503)
            stage = data.get("stage", 0)
            require(type(stage) is int and stage in [0] + RULES["stages"])
            while True:
                code = "".join(secrets.choice("ABCDEFGHJKLMNPQRSTUVWXYZ23456789") for _ in range(6))
                if code not in rooms:
                    break
            current = rooms[code] = dict(code=code, uids=[], names=[], phase="wait", heroes=[],
                stage=stage or secrets.choice(RULES["stages"]), bans=[], plans=[None, None], expires=now + TTL)
        else:
            current = rooms.get(code)
            require(current and current["phase"] == "wait", "missing", 404)
            current["phase"] = "ban"
        current["uids"].append(uid)
        current["names"].append(username)
    require(current and current["code"] == code, "missing", 404)
    seat = current["uids"].index(uid)
    phase = current["phase"]
    if action == "leave":
        if phase in ("done", "error", "closed"):
            current["uids"][seat] = None
        elif phase == "running":
            raise HTTPException(409, "locked")
        else:
            current["phase"] = "closed"
            current["uids"][seat] = None
        if not any(current["uids"]):
            del rooms[code]
        return {}
    if action == "ban":
        hero = data.get("hero")
        require(phase == "ban" and seat == len(current["bans"]), "turn", 409)
        require(isinstance(hero, str) and hero in JOBS and hero not in current["bans"])
        current["bans"].append(hero)
        if len(current["bans"]) == 2:
            current.update(phase="plan", seed=secrets.randbelow(2147483646) + 1,
                           heroes=draft(current["bans"], random.SystemRandom()))
    elif action == "lock":
        require(phase == "plan" and current["plans"][seat] is None, "locked", 409)
        plan = data.get("plan")
        validate_plan(current, plan)
        if current["plans"][1 - seat] is not None:
            require(race_slots.acquire(False), "busy", 503)
            current["phase"] = "running"
            tasks.add_task(adjudicate, current)
        current["plans"][seat] = plan
    else:
        require(action in ("create", "join"))
    current["expires"] = now + TTL
    return public(current, seat)


@app.get("/api/v2/ready")
def ready():
    return {"protocol": RULES["protocol"], "stages": RULES["stages"], "version": 17}


@app.post("/api/v2/{action}")
def dispatch(action: str, data: dict, tasks: BackgroundTasks, authorization: str = Header(default="")):
    require(data.get("protocol") == RULES["protocol"], "version", 409)
    user = account(authorization)["user"]
    uid = user["id"]
    limit((uid, "all"), 120)
    if action in ("upload", "download", "info"):
        result = cloud(uid, data if action == "upload" else None, action == "download")
        if action == "info":
            with mutex:
                result["room"] = room_action(uid, public_name(user), "status", {}, tasks)
        return result
    with mutex:
        return {"room": room_action(uid, public_name(user), action, data, tasks)}
