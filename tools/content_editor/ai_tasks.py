"""Save valid editor changes and retain unfinished work outside game data."""

import json
import re

from catalog import Conflict, atomic

AI_ICON = "__ai_icon__"
TERM_FILES = {
    "data/bag_shop.json", "data/camp_npcs.json", "data/characters.json", "data/occasions.json",
    "data/game_balance.json", "data/expedition/campaign.json", "scripts/contracts/glossary.gd",
}


def pending_file(store):
    return store.cache_dir / "ai_tasks.json"


def pending(store):
    file = pending_file(store)
    return json.loads(file.read_bytes()) if file.is_file() else {}


def task_key(module, key):
    return json.dumps([module, key], ensure_ascii=False)


def include_glossary(store, raw, changes):
    from copy_terms import read_terms
    from glossary_markdown import DOCUMENT, render

    file = store.root / DOCUMENT
    if not TERM_FILES.intersection(changes) or not file.is_file():
        return
    original = file.read_bytes()

    def read_text(path):
        if path in changes:
            content = changes[path]
            return content.decode() if isinstance(content, bytes) else content
        if path not in raw:
            raw[path] = (store.root / path).read_bytes()
        return raw[path].decode()

    terms = read_terms(store.root, read_text)
    output, errors = render(store.root, original.decode(), terms, write=True, read_text=read_text)
    if errors:
        raise ValueError("\n".join(errors))
    if output.encode() != original:
        raw[DOCUMENT] = original
        changes[DOCUMENT] = output


def save(store, task):
    request = dict(task["request"])
    module, key = request["module"], request["key"]
    if not isinstance(key, str) or not key.strip():
        raise ValueError("请先填写条目 ID。")
    note = task["note"]
    if not isinstance(note, str):
        raise ValueError("交给 AI 的说明须为文字")
    note = note.strip()
    video = task.get("video") is True
    if len(note) > 4000:
        raise ValueError("交给 AI 的说明最多 4000 字。")
    file = pending_file(store)
    if not file.exists():
        atomic(file, b"{}\n")
    old_tasks = file.read_bytes()
    all_tasks = json.loads(old_tasks)
    token = task_key(module, key)
    previous = all_tasks.get(token, {})
    records = store.index(module)["records"]
    current = next((row for row in records if row["key"] == key), None)
    creating = request.get("create") is True
    if request.get("draft_only") and not creating:
        raise ValueError("只有新条目可使用新建草稿")
    if creating and current:
        raise Conflict("该 ID 已存在，请重新载入再编辑。")
    if not creating and not current:
        raise Conflict("条目已移动或删除，请重新载入。")
    if creating and module == "achievements":
        raw = store.read(["data/game_balance.json"])
        request["revision"] = store.revision(raw)
    if current and current["revision"] != request["revision"]:
        if current["value"] != task["before"]:
            raise Conflict("条目已被其他修改更新，请重新载入。")
        request["revision"] = current["revision"]
    value = dict(request["value"])
    wants_badge = task.get("badge") is True
    request["value"] = value
    icon = previous.get("icon") if current and current["value"].get("icon_id") == value.get("icon_id") else None
    if value.get("icon_id") == AI_ICON:
        if module != "items" or not re.fullmatch(r"[a-z][a-z0-9_]{1,63}", key):
            raise ValueError("新图标需要有效的小写物品 ID。")
        target = f"items/{key}"
        if target in store.icons or key in store.icons:
            value["icon_id"] = target if target in store.icons else key
            icon = None
        else:
            value["icon_id"] = current["value"]["icon_id"] if current else "coin"
            icon = {
                "id": target, "path": f"assets/icons/{target}/icon.png",
                "size": "32 × 32，透明底", "bind": {"item_id": key, "icon_id": target},
                "command": "python3 tools/icons/build_icon_index.py",
            }
    if wants_badge:
        if module != "achievements" or not re.fullmatch(r"[a-z][a-z0-9_]{1,63}", key):
            raise ValueError("新徽章需要有效的小写功绩 ID")
        icon = {
            "id": f"achievements/{key}", "path": f"assets/icons/achievements/{key}/icon.png",
            "size": "透明底，沿用同类徽章的画布和边距",
            "bind": {"achievement_id": key},
            "command": "python3 tools/icons/build_icon_index.py",
        }
    if icon and current and current["value"].get("icon_id") in (icon["id"], icon["id"].removeprefix("items/")):
        icon = None
    if module == "achievements" and not wants_badge:
        icon = None
    before = current["value"] if current else {}
    changed = {
        name: {"before": before.get(name), "after": value.get(name)}
        for name in before.keys() | value.keys()
        if before.get(name) != value.get(name)
    }
    raw = {}
    try:
        if request.get("draft_only"):
            raise ValueError("待补齐注册字段和关联后写入游戏")
        if value.get("use_kind") == "__ai_effect__":
            raise ValueError("待实现新的使用效果，接通模型、动态参数和回归")
        raw, changes, _ = store.proposal(request)
        include_glossary(store, raw, changes)
        error = ""
    except Conflict:
        raise
    except (ValueError, KeyError) as exc:
        if not (note or icon or creating or value.get("use_kind") == "__ai_effect__"):
            raise
        changes, error = {}, str(exc)
    entry = {
        "module": module, "id": key,
        "name": value.get("name") or value.get("名称") or task["title"],
        "state": "已保存草稿，待完善" if error else "已写入工作树",
        "source_files": list(changes) or list(current["files"] if current else task["files"]),
        "changes": dict(sorted(changed.items())),
        "values": task["request"]["value"] if error else value,
        "author_request": note,
        "source_revision": current["revision"] if current else request["revision"],
        "baseline": before,
        "draft_only": bool(request.get("draft_only")),
        "video": video,
        "pending_validation": error,
        "icon": icon,
    }
    old_key = task.get("draft_key")
    if isinstance(old_key, str) and old_key != key:
        old_token = task_key(module, old_key)
        old = all_tasks.get(old_token, {})
        if old.get("pending_validation") and not any(row["key"] == old_key for row in records):
            all_tasks.pop(old_token, None)
    if error or icon or note or video:
        all_tasks[token] = entry
    else:
        all_tasks.pop(token, None)
    task_file = file.relative_to(store.root).as_posix()
    new_tasks = json.dumps(all_tasks, ensure_ascii=False, indent=2) + "\n"
    if new_tasks.encode() != old_tasks:
        raw[task_file] = old_tasks
        changes[task_file] = new_tasks
    store.commit(raw, changes)
    return {"entry": entry, "pending": list(all_tasks.values()), "applied": not error}
