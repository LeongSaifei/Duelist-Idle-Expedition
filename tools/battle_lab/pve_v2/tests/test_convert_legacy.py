#!/usr/bin/env python3
"""convert_legacy.py 的独立回归测试：临时目录 + 子进程，不写仓库。"""

from __future__ import annotations

import copy
import hashlib
import json
import os
import subprocess
import sys
import unittest
import uuid

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
CONVERTER = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "convert_legacy.py"))
# 系统临时目录在 DSH 沙箱下不可写；测试临时目录放在仓库约定的 artifacts 根。
ARTIFACT_ROOT = os.path.abspath(
    os.path.join(SCRIPT_DIR, "..", "..", "..", "..", ".local", "artifacts", "pve_v2_20261028", "convert_tests")
)

WARRIOR_STATS = {
    "hp": 60.0,
    "damage": 5.0,
    "attack_interval": 1.4,
    "range": 0.3,
    "windup": 0.0,
    "backswing": 0.15,
    "move_speed": 1.2,
    "radius": 0.3,
    "projectile_speed": 0.0,
    "aoe_radius": 0.0,
}

TANK_STATS = {
    "hp": 120.0,
    "damage": 8.0,
    "attack_interval": 1.6,
    "range": 0.45,
    "windup": 0.0,
    "backswing": 0.2,
    "move_speed": 0.9,
    "radius": 0.4,
    "projectile_speed": 0.0,
    "aoe_radius": 0.0,
}


def sha256_file(path):
    with open(path, "rb") as handle:
        return hashlib.sha256(handle.read()).hexdigest()


def spawn(spawn_id, time_value, cell, count=1, interval=0.0, template_id="grunt", wave="a"):
    return {
        "id": spawn_id,
        "time": time_value,
        "template_id": template_id,
        "cell": list(cell),
        "count": count,
        "interval": interval,
        "wave": wave,
    }


def base_level():
    return {
        "schema_version": 1,
        "id": "legacy_test",
        "name": "旧格式测试关",
        "description": "仅供 convert_legacy.py 测试",
        "map": {
            "width": 8,
            "height": 6,
            "deployment": ["11000000"] * 6,
        },
        "rules": {
            "max_units": 4,
            "timeout": 90,
            "revives": 2,
            "revive_delay": 3,
            "default_seed": 42,
        },
        "enemy_templates": {
            "grunt": {"class_id": "warrior", "name": "步兵", "description": "低血近战", "stats": copy.deepcopy(WARRIOR_STATS)},
            "brute": {"class_id": "tank", "stats": copy.deepcopy(TANK_STATS)},
        },
        "spawns": [
            spawn("s1", 1.0, (6, 2), count=3, interval=0.5),
            spawn("s2", 1.0, (6, 3), count=2, interval=0.0),
            spawn("s3", 2.0, (6, 4), count=1, interval=0.0),
            spawn("s4", 1.0, (6, 2), count=1, interval=0.0, template_id="brute"),
            spawn("s5", 0.5, (6, 5), count=2, interval=0.2, wave="b"),
        ],
        "waves": [
            {"id": "a", "name": "第一波", "wait_after_clear": 1.5},
            {"id": "b", "name": "第二波", "wait_after_clear": 0},
        ],
    }


class ConvertLegacyTests(unittest.TestCase):
    def setUp(self):
        os.makedirs(ARTIFACT_ROOT, exist_ok=True)
        # DSH 沙箱下新建子目录的 ACL 会拒绝写入；因此直接复用已有 artifacts 目录，
        # 只创建带唯一前缀的普通文件，并在 tearDown 清理。
        self.root = ARTIFACT_ROOT
        self.prefix = "case_%s_" % uuid.uuid4().hex
        self.addCleanup(self._cleanup)

    def _cleanup(self):
        for name in os.listdir(ARTIFACT_ROOT):
            if not name.startswith(self.prefix):
                continue
            target = os.path.join(ARTIFACT_ROOT, name)
            try:
                os.remove(target)
            except OSError:
                pass

    def path(self, name):
        return os.path.join(self.root, self.prefix + name)

    def write_json(self, name, data):
        target = self.path(name)
        with open(target, "w", encoding="utf-8") as handle:
            json.dump(data, handle, ensure_ascii=False, indent=2)
            handle.write("\n")
        return target

    def read_json(self, name):
        with open(self.path(name), "r", encoding="utf-8") as handle:
            return json.load(handle)

    def run_converter(self, *arguments):
        return subprocess.run(
            [sys.executable, CONVERTER, *arguments],
            cwd=self.root,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            timeout=120,
        )

    def convert_base(self):
        input_path = self.write_json("old.json", base_level())
        before = sha256_file(input_path)
        result = self.run_converter(input_path, self.path("new.json"))
        self.assertEqual(result.returncode, 0, result.stderr)
        after = sha256_file(input_path)
        return input_path, before, after, self.read_json("new.json"), self.read_json("new.json.report.json")

    def test_earliest_batch_dedup_and_report(self):
        input_path, before, after, output, report = self.convert_base()
        self.assertEqual(before, after, "输入文件必须逐字节不变")
        self.assertEqual(output["schema_version"], 2)
        self.assertEqual(set(output.keys()), {"schema_version", "id", "name", "description", "map", "rules", "enemy_templates", "waves"})
        self.assertEqual(len(output["waves"]), 2)
        self.assertEqual([enemy["cell"] for enemy in output["waves"][0]["enemies"]], [[6, 2], [6, 3]])
        self.assertEqual([enemy["cell"] for enemy in output["waves"][1]["enemies"]], [[6, 5]])
        self.assertEqual([enemy["id"] for wave in output["waves"] for enemy in wave["enemies"]], ["e1", "e2", "e3"])
        # 同时间同格按源顺序第一个胜出：s1 的 grunt 保留，s4 的 brute 被丢弃。
        self.assertEqual(output["waves"][0]["enemies"][0]["template_id"], "grunt")
        self.assertNotIn("spawns", output)
        self.assertEqual(output["rules"], {"max_units": 4, "timeout": 90, "default_seed": 42})
        self.assertEqual(output["enemy_templates"]["grunt"]["name"], "步兵")
        self.assertEqual(output["enemy_templates"]["grunt"]["stats"], WARRIOR_STATS)
        self.assertEqual(output["enemy_templates"]["brute"]["stats"]["radius"], 0.3)
        self.assertTrue(any("0.3" in notice and "brute" in notice for notice in report["notices"]))

        self.assertEqual(report["counts"]["kept_enemies"], 3)
        self.assertEqual(report["counts"]["dropped_entities"], 6)
        self.assertTrue(all(item["reason"] for item in report["dropped"]))
        reasons = [item["reason"] for item in report["dropped"]]
        self.assertTrue(any("晚于本波最早实际生成时间" in reason for reason in reasons))
        self.assertTrue(any("同一生成批次只保留最早" in reason for reason in reasons))
        self.assertTrue(any("同时间同格" in reason for reason in reasons))
        # s3（较晚、其它格）整体丢弃。
        self.assertEqual([item["source_spawn_id"] for item in report["dropped"] if item["source_spawn_id"] == "s3"], ["s3"])
        # s2 使用 interval=0 的 count=2，只留 1。
        kept_ids = {item["source_spawn_id"] for item in report["kept"]}
        self.assertEqual(kept_ids, {"s1", "s2", "s5"})
        self.assertEqual(len([item for item in report["dropped"] if item["source_spawn_id"] == "s2"]), 1)
        self.assertTrue(all(item["source_time"] == 1.0 for item in report["kept"] if item["wave_id"] == "a"))

        removed_paths = {item["path"] for item in report["removed_fields"]}
        self.assertIn("rules.revives", removed_paths)
        self.assertIn("rules.revive_delay", removed_paths)
        self.assertIn("waves[a].wait_after_clear", removed_paths)
        self.assertIn("waves[b].wait_after_clear", removed_paths)
        self.assertIn("spawns", removed_paths)

    def test_input_never_overwritten(self):
        input_path = self.write_json("old.json", base_level())
        before = sha256_file(input_path)
        result = self.run_converter(input_path, input_path)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(sha256_file(input_path), before)

    def test_existing_output_requires_force(self):
        input_path = self.write_json("old.json", base_level())
        first = self.run_converter(input_path, self.path("new.json"))
        self.assertEqual(first.returncode, 0, first.stderr)
        second = self.run_converter(input_path, self.path("new.json"))
        self.assertNotEqual(second.returncode, 0)
        self.assertIn("--force", second.stderr)
        third = self.run_converter(input_path, self.path("new.json"), "--force")
        self.assertEqual(third.returncode, 0, third.stderr)

    def test_deployment_overlap_is_rejected(self):
        level = base_level()
        level["spawns"] = [spawn("s1", 1.0, (1, 2))]
        level["waves"] = [{"id": "a", "name": "第一波"}]
        input_path = self.write_json("old.json", level)
        result = self.run_converter(input_path, self.path("new.json"))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("部署区", result.stderr)
        self.assertFalse(os.path.exists(self.path("new.json")), "校验失败时不得写输出")

    def test_diagonal_seam_is_rejected(self):
        level = base_level()
        level["map"] = {"width": 2, "height": 2, "deployment": ["10", "00"], "terrain": ["#.", ".#"]}
        level["spawns"] = [spawn("s1", 1.0, (1, 1))]
        level["waves"] = [{"id": "a", "name": "第一波"}]
        input_path = self.write_json("old.json", level)
        result = self.run_converter(input_path, self.path("new.json"))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("对角缝", result.stderr)

    def test_disconnected_map_is_rejected(self):
        level = base_level()
        level["map"]["terrain"] = ["...#...."] * 6
        input_path = self.write_json("old.json", level)
        result = self.run_converter(input_path, self.path("new.json"))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("不连通", result.stderr)
        self.assertFalse(os.path.exists(self.path("new.json")))

    def test_absolute_timeline_becomes_single_wave(self):
        level = base_level()
        level.pop("waves")
        level["spawns"] = [
            spawn("s1", 3.0, (6, 1), wave="whatever"),
            spawn("s2", 1.0, (6, 2), wave="other"),
        ]
        input_path = self.write_json("old.json", level)
        result = self.run_converter(input_path, self.path("new.json"))
        self.assertEqual(result.returncode, 0, result.stderr)
        output = self.read_json("new.json")
        self.assertEqual(len(output["waves"]), 1)
        self.assertEqual(output["waves"][0]["id"], "wave_1")
        self.assertEqual([enemy["cell"] for enemy in output["waves"][0]["enemies"]], [[6, 2]])

    def test_help_and_missing_input(self):
        help_result = self.run_converter("--help")
        self.assertEqual(help_result.returncode, 0)
        self.assertIn("convert_legacy.py", help_result.stdout)
        missing = self.run_converter(self.path("missing.json"), self.path("new.json"))
        self.assertNotEqual(missing.returncode, 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
