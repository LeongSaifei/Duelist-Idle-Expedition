"""Generate PvE reference files from the single authoritative duel fixture."""
from pathlib import Path
import json
import shutil


def sync(repo: Path) -> None:
    source = repo / "tools/battle_lab/fixtures/normal_7x10_6v10.json"
    base = repo / "tools/battle_lab/pve"
    fixture = json.loads(source.read_text(encoding="utf-8"))
    assert fixture["format"] == "point-circle-battle-v1"
    assert (fixture["map"]["width"], fixture["map"]["height"]) == (7, 10)
    red = [p for p in fixture["placements"] if p["team"] == "red"]
    blue = [p for p in fixture["placements"] if p["team"] == "blue"]
    assert len(red) == 6 and len(blue) == 10

    def cell(placement):
        assert set(placement) == {"id", "team", "class_id", "position"}, "Unsupported per-unit override"
        values = placement["position"]
        assert all(float(v) - int(v) == 0.5 for v in values)
        return [int(v) for v in values]

    fields = ["hp", "damage", "attack_interval", "range", "windup", "backswing", "move_speed", "projectile_speed", "aoe_radius"]
    templates = {}
    for class_id, definition in fixture["classes"].items():
        assert definition.get("hurt_shape", "circle") == "circle"
        stats = {key: definition[key] for key in fields}
        stats["radius"] = definition.get("hurt_radius", min(definition["body_size"]) / 2)
        templates[class_id] = {"class_id": class_id, "stats": stats}
    level_id = "hard_7x10_6v10"  # Preserve the existing PvE level identity.
    level = {
        "schema_version": 1,
        "id": level_id,
        "name": "常规 7×10 · 6v10（红蓝台基准）",
        "description": "以 tools/battle_lab/fixtures/normal_7x10_6v10.json 为唯一基准生成：11格障碍，双方使用相同职业数值；10名敌人0秒按原位置生成，无复活。加载此内置关卡时同时恢复对应红方6人阵容。",
        "map": {
            "width": 7, "height": 10,
            "deployment": ["".join("1" if c == "1" else "0" for c in row) for row in fixture["map"]["deployment"]],
            "terrain": fixture["map"]["terrain"],
        },
        "rules": {"max_units": len(red), "timeout": fixture["options"]["timeout"], "revives": 0, "revive_delay": 5.0, "default_seed": fixture["options"]["random_seed"]},
        "enemy_templates": templates,
        "spawns": [{"id": p["id"], "time": 0.0, "template_id": p["class_id"], "cell": cell(p), "count": 1, "interval": 0.0, "wave": "wave_1"} for p in blue],
    }
    roster = {"schema_version": 1, "level_id": level_id, "placements": [{"id": p["id"], "class_id": p["class_id"], "cell": cell(p)} for p in red]}
    for relative, value in [("data/levels/hard_7x10_6v10.json", level), ("data/rosters/roster_hard_7x10_6v10.json", roster)]:
        target = base / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    target = base / "fixtures/normal_7x10_6v10.json"
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, target)
    assert source.read_bytes() == target.read_bytes()
    print("Synced PvE terrain, enemy stats, 10 spawn cells, 6-player roster and exact fixture copy.")


if __name__ == "__main__":
    sync(Path(__file__).resolve().parents[3])
