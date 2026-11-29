"""Validate the character registry, its gameplay classes and its runtime assets."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def validate(root=ROOT):
    records = json.loads((root / "data/characters.json").read_text())
    heroes = json.loads((root / "data/game_balance.json").read_text())["heroes"]
    jobs = {hero["id"] for hero in heroes}
    assets = root / "assets/characters"
    roles = json.loads((assets / "gallery_catalog.json").read_text())["roles"]
    assert set(records) == {r["id"] for r in roles if "parent_id" not in r}
    assert len({v["name"] for v in records.values()}) == len(records)
    for category in ("Humans", "Monsters"):
        expected = {key.rsplit("/", 1)[-1] for key in records if key.startswith(category + "/")}
        actual = {p.name for p in (assets / category).iterdir() if p.is_dir()}
        assert actual == expected, (category, actual ^ expected)
    for hero in heroes:
        assert records[hero["visual_id"]]["job"] == hero["id"], hero
    for role in roles:
        owner = role.get("parent_id", role["id"])
        category = owner.split("/")[0]
        row = records[owner]
        assert row["name"].strip(), owner
        profile = row["profile"]
        assert all(isinstance(profile[k], str) for k in ("skill_name", "story")), owner
        assert not {"role", "skill", "summary", "advice"}.intersection(profile), owner
        if category == "Humans":
            assert row["job"] in jobs and "family" not in row and "lore" not in row, owner
        else:
            assert category == "Monsters" and row["family"] and "job" not in row, owner
            assert isinstance(row.get("lore", ""), str), owner
        path = assets / category / owner.split("/")[-1]
        if "parent_id" in role:
            path /= role["id"].removeprefix(owner + "/")
        for field, filename in (("resource", "sprite_frames.tres"), ("scene", "animated_sprite.tscn")):
            assert role[field] == "res://" + (path / filename).relative_to(root).as_posix()
            assert (path / filename).is_file(), path
    print(f"CHARACTERS OK: {len(records)} characters, {len(jobs)} jobs, {len(roles)} animation resources")


if __name__ == "__main__":
    validate()
