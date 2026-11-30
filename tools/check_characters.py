"""Validate the character registry, its gameplay classes and its runtime assets."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def validate(root=ROOT):
    records = json.loads((root / "data/characters.json").read_text())
    heroes = json.loads((root / "data/game_balance.json").read_text())["heroes"]
    jobs = {hero["id"] for hero in heroes}
    assets = root / "assets/characters"
    roles = json.loads((assets / "gallery_catalog.json").read_text())["roles"]
    attacks = json.loads((root / "data/expedition/basic_attacks.json").read_text())
    projectiles = json.loads((root / "data/expedition/projectile_art.json").read_text())
    melee = json.loads((root / "data/expedition/melee_art.json").read_text())
    held_lights = json.loads((root / "data/expedition/held_lights.json").read_text())
    assert set(held_lights) <= set(projectiles), "unknown light emitter"
    contact_types = {"blade", "shaft", "metal", "fire", "ice", "electric", "water", "toxin", "arcane", "blunt", "claw"}
    trails = set("fletch tracer splinter wake fork powder fuse cinder vapor wisp iron feather spray glass crystal glyph echo".split())
    melee_effects = set("sweep chop double glint thrust bash punch gust steam rake pounce pinch spectral splash ember venom".split())
    for visual, projectile in projectiles.items():
        for variant in (projectile, *projectile.get("actions", {}).values()):
            assert variant["contact"] in contact_types, visual
            assert variant.get("emission", "") in {"", "fire", "burst", "electric", "arcane"}, visual
            assert variant["trail"] in trails and 0.5 <= variant["accent"] <= 1.75, visual
            assert re.fullmatch(r"#[a-fA-F0-9]{6}", variant["pigment"]), visual
    for visual, recipe in melee.items():
        assert set(recipe.get("actions", {})) <= attacks[visual].keys(), visual
        for variant in (recipe, *recipe.get("actions", {}).values()):
            assert variant["effect"] in melee_effects, visual
            assert re.fullmatch(r"#[a-fA-F0-9]{6}", variant["pigment"]), visual
            if "anchor" in variant:
                assert len(variant["anchor"]) == 2 and all(0 <= axis <= 1 for axis in variant["anchor"]), visual
    assert set(records) == {r["id"] for r in roles if "parent_id" not in r}
    assert set(attacks) == set(records), "every combatant needs a basic attack"
    assert set(projectiles) <= set(attacks), "unknown projectile owner"
    assert set(melee) == attacks.keys() - projectiles.keys(), "every melee fighter needs a contact recipe"
    assert len({v["name"] for v in records.values()}) == len(records)
    for category in ("Humans", "Monsters"):
        expected = {key.rsplit("/", 1)[-1] for key in records if key.startswith(category + "/")}
        actual = {p.name for p in (assets / category).iterdir() if p.is_dir()}
        assert actual == expected, (category, actual ^ expected)
    for hero in heroes:
        assert "role" not in hero, hero["id"]
        assert records[hero["visual_id"]]["job"] == hero["id"], hero
    for role in roles:
        owner = role.get("parent_id", role["id"])
        category = owner.split("/")[0]
        row = records[owner]
        assert row["name"].strip(), owner
        profile = row["profile"]
        assert all(isinstance(profile[k], str) for k in ("skill_name", "story")), owner
        assert not {"role", "skill", "summary", "advice"}.intersection(profile), owner
        assert row.get("expedition_class", "") in {"", "tank", "warrior", "archer", "mage"}, owner
        if category == "Humans":
            assert row["job"] in jobs and "family" not in row and "lore" not in row, owner
        else:
            assert category == "Monsters" and row["family"] and "job" not in row, owner
            assert isinstance(row.get("lore", ""), str), owner
        path = assets / category / owner.split("/")[-1]
        if "parent_id" in role:
            path /= role["id"].removeprefix(owner + "/")
        else:
            animations = {clip["name"]: clip["frame_count"] for clip in role["animations"]}
            for action, (first, last, *points) in held_lights.get(owner, {}).items():
                assert 0 <= first <= last < animations[action], (owner, action)
                assert len(points) in {2, 4}, (owner, action)
                assert all(-2 <= x <= 2 and -2 <= y <= 0 for x, y in zip(points[::2], points[1::2])), (owner, action)
                projectile = projectiles[owner]
                variant = projectile.get("actions", {}).get(action, projectile)
                assert variant.get("emission") in {"fire", "electric", "arcane"}, (owner, action)
                assert action == "idle" or last < attacks[owner][action], (owner, action)
            assert attacks[owner] and set(attacks[owner]) <= animations.keys(), owner
            assert all(type(frame) is int and frame > 0 for frame in attacks[owner].values()), owner
            assert set(projectiles.get(owner, {}).get("actions", {})) <= set(attacks[owner]), owner
        for field, filename in (("resource", "sprite_frames.tres"), ("scene", "animated_sprite.tscn")):
            assert role[field] == "res://" + (path / filename).relative_to(root).as_posix()
            assert (path / filename).is_file(), path
    print(f"CHARACTERS OK: {len(records)} characters, {len(jobs)} jobs, {len(roles)} animation resources")


if __name__ == "__main__":
    validate()
