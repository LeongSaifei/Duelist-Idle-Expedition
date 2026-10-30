#!/usr/bin/env python3
"""PvE schema 1 -> schema 2 转换器（显式 CLI，一次性工具）。

用法示例：
  python convert_legacy.py old_level.json new_level.json
  python convert_legacy.py old_level.json new_level.json --force --report report.json

转换规则（与 .local/tasks/pve_v2_20261028/CONTRACT.md 第 24 行一致）：
  * 每个旧波只保留"最早实际生成时间"的记录；保留批次的时间平移到 0。
  * 首条保留记录 count>1 时只保留最早实际生成的 1 个实体；interval==0 时同格自然去重为 1。
  * 同时间同格按源顺序第一个胜出；该波其它格/其它时间的所有实体全部丢弃。
  * 波分组保留：旧 waves 的每个波 -> 一个新 wave；旧文件没有 waves（绝对时间线）-> 单个 wave。
  * 不移动、不发明敌人；输出报告列出每个被丢弃实体及原因。
  * 移除 rules.revives / rules.revive_delay / waves[].wait_after_clear 并写入报告。
  * 输出绝不覆盖输入；已存在的输出需要 --force。

本工具不做平衡性调参，也不静默修复部署区冲突/对角缝/不连通区域/非法格；这些会以退出码 1 拒绝。
"""

from __future__ import annotations

import argparse
import copy
import hashlib
import json
import math
import os
import sys
import tempfile
from typing import Any, Dict, List, Optional, Tuple

SCHEMA_VERSION = 2
MAX_MAP_SIZE = 32
MAX_ENEMIES = 512
MAX_WAVES = 64
MAX_UNITS_LIMIT = 12
MAX_TIMEOUT = 3600.0

CLASS_IDS = ("tank", "warrior", "mage", "archer")
STATS_FIELDS = (
    "hp",
    "damage",
    "attack_interval",
    "range",
    "windup",
    "backswing",
    "move_speed",
    "radius",
    "projectile_speed",
    "aoe_radius",
)
FIXED_POINT_CLASSES = ("mage", "archer")
TERRAIN_CHARS = (".", "#", "F")
TIME_EPSILON = 1e-9


class ConversionError(Exception):
    """输入/输出不满足转换前置条件。"""


def _stdout_utf8() -> None:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8")
        except Exception:
            pass


def _reject_constant(value: str) -> Any:
    raise ConversionError("JSON 中出现非有限数常量 %s：PvE 数据必须是有限数值" % value)


def _load_json(path: str) -> Any:
    try:
        with open(path, "r", encoding="utf-8") as handle:
            return json.load(handle, parse_constant=_reject_constant)
    except ConversionError:
        raise
    except FileNotFoundError:
        raise ConversionError("输入文件不存在：%s" % path)
    except UnicodeDecodeError as exc:
        raise ConversionError("输入文件不是 UTF-8：%s（%s）" % (path, exc))
    except json.JSONDecodeError as exc:
        raise ConversionError("输入 JSON 解析失败（第 %d 行第 %d 列）：%s" % (exc.lineno, exc.colno, exc.msg))


def _is_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _is_number(value: Any) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(float(value))


def _finite_everywhere(value: Any, path: str) -> None:
    if isinstance(value, dict):
        for key, item in value.items():
            _finite_everywhere(item, "%s.%s" % (path, key))
    elif isinstance(value, list):
        for index, item in enumerate(value):
            _finite_everywhere(item, "%s[%d]" % (path, index))
    elif isinstance(value, float) and not math.isfinite(value):
        raise ConversionError("%s 不是有限数值：schema 1 数据不合法" % path)


def _read_rows(value: Any, width: int, height: int, label: str, allowed: Tuple[str, ...]) -> List[str]:
    if not isinstance(value, list):
        raise ConversionError("%s 必须是字符串数组" % label)
    if len(value) != height:
        raise ConversionError("%s 行数 %d 必须等于 height %d" % (label, len(value), height))
    rows: List[str] = []
    for index, row in enumerate(value):
        if not isinstance(row, str):
            raise ConversionError("%s[%d] 必须是字符串" % (label, index))
        if len(row) != width:
            raise ConversionError("%s[%d] 长度 %d 必须等于 width %d" % (label, index, len(row), width))
        for column, char in enumerate(row):
            if char not in allowed:
                raise ConversionError("%s[%d][%d] 字符 %r 不合法（允许 %s）" % (label, index, column, char, "".join(allowed)))
        rows.append(row)
    return rows


def _validate_connected(terrain: List[str]) -> None:
    height = len(terrain)
    width = len(terrain[0]) if height else 0
    remaining = {(x, y) for y in range(height) for x in range(width) if terrain[y][x] != "#"}
    if not remaining:
        raise ConversionError("地图至少需要一个非障碍格")
    queue = [remaining.pop()]
    for x, y in queue:
        for cell in ((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
            if cell in remaining:
                remaining.remove(cell)
                queue.append(cell)
    if remaining:
        raise ConversionError("地图不连通：所有非障碍格（含F）必须四方向连通")


def _find_diagonal_gaps(terrain: List[str]) -> List[Tuple[int, int]]:
    gaps: List[Tuple[int, int]] = []
    height = len(terrain)
    width = len(terrain[0]) if height else 0
    for y in range(height - 1):
        for x in range(width - 1):
            a = terrain[y][x] == "#"
            b = terrain[y][x + 1] == "#"
            c = terrain[y + 1][x] == "#"
            d = terrain[y + 1][x + 1] == "#"
            if a == d and b == c and a != b:
                gaps.append((x, y))
    return gaps


def _validate_old(document: Any) -> Dict[str, Any]:
    """结构校验 schema 1 输入；返回解析后的常用字段。"""
    if not isinstance(document, dict):
        raise ConversionError("输入顶层必须是 JSON 对象")
    _finite_everywhere(document, "level")
    version = document.get("schema_version")
    if not _is_int(version) or int(version) != 1:
        raise ConversionError("输入必须是 schema_version==1 的旧关卡，实际为 %r" % (version,))
    for key in ("id", "name"):
        if not isinstance(document.get(key), str) or not str(document[key]).strip():
            raise ConversionError("旧关卡缺少非空字符串 %s" % key)
    if "description" in document and not isinstance(document["description"], str):
        raise ConversionError("旧关卡 description 必须是字符串")

    map_data = document.get("map")
    if not isinstance(map_data, dict):
        raise ConversionError("旧关卡缺少 map 字典")
    width = map_data.get("width")
    height = map_data.get("height")
    if not _is_int(width) or not _is_int(height) or not (1 <= width <= MAX_MAP_SIZE) or not (1 <= height <= MAX_MAP_SIZE):
        raise ConversionError("map.width/height 必须是 1..%d 的整数" % MAX_MAP_SIZE)
    deployment = _read_rows(map_data.get("deployment"), width, height, "map.deployment", ("0", "1"))
    deployment_cells = {
        (x, y)
        for y, row in enumerate(deployment)
        for x, char in enumerate(row)
        if char == "1"
    }
    if not deployment_cells:
        raise ConversionError("map.deployment 至少需要一个玩家格 1")
    terrain: Optional[List[str]] = None
    if "terrain" in map_data:
        terrain = _read_rows(map_data.get("terrain"), width, height, "map.terrain", TERRAIN_CHARS)
        gaps = _find_diagonal_gaps(terrain)
        if gaps:
            x, y = gaps[0]
            raise ConversionError(
                "map.terrain 存在对角缝：第 %d-%d 行、第 %d-%d 列（坐标从1开始）；schema 2 同样拒绝该地形"
                % (y + 1, y + 2, x + 1, x + 2)
            )
        _validate_connected(terrain)
        for (x, y) in deployment_cells:
            if terrain[y][x] == "#":
                raise ConversionError("map.deployment 在障碍格 # (%d,%d)（坐标从1开始）为 1" % (x + 1, y + 1))

    rules = document.get("rules", {})
    if not isinstance(rules, dict):
        raise ConversionError("旧关卡 rules 必须是字典")
    timeout = rules.get("timeout", 120.0)
    if not _is_number(timeout) or float(timeout) <= 0.0 or float(timeout) > MAX_TIMEOUT:
        raise ConversionError("rules.timeout 必须大于 0 且不超过 %d" % int(MAX_TIMEOUT))

    raw_templates = document.get("enemy_templates")
    if not isinstance(raw_templates, dict) or not raw_templates:
        raise ConversionError("旧关卡 enemy_templates 必须是非空字典")
    templates: Dict[str, Dict[str, Any]] = {}
    for template_id, template in raw_templates.items():
        if not isinstance(template_id, str) or not template_id.strip():
            raise ConversionError("enemy_templates 的 template_id 必须是非空字符串")
        if not isinstance(template, dict):
            raise ConversionError("enemy_templates[%s] 必须是字典" % template_id)
        class_id = template.get("class_id")
        if class_id not in CLASS_IDS:
            raise ConversionError("enemy_templates[%s].class_id 不合法：%r" % (template_id, class_id))
        stats = template.get("stats")
        if not isinstance(stats, dict):
            raise ConversionError("enemy_templates[%s].stats 必须是字典" % template_id)
        for field_name, value in stats.items():
            if field_name not in STATS_FIELDS:
                raise ConversionError("enemy_templates[%s].stats.%s 是未知统计字段" % (template_id, field_name))
            if not _is_number(value):
                raise ConversionError("enemy_templates[%s].stats.%s 必须是有限数值" % (template_id, field_name))
        converted = {"class_id": class_id, "stats": copy.deepcopy(stats)}
        for optional in ("name", "description"):
            if optional in template:
                if not isinstance(template[optional], str):
                    raise ConversionError("enemy_templates[%s].%s 必须是字符串" % (template_id, optional))
                converted[optional] = template[optional]
        templates[template_id] = converted

    raw_spawns = document.get("spawns")
    if not isinstance(raw_spawns, list) or not raw_spawns:
        raise ConversionError("旧关卡 spawns 必须是非空数组")
    if len(raw_spawns) > MAX_ENEMIES * 4:
        raise ConversionError("旧关卡 spawns 记录过多")

    raw_waves = document.get("waves")
    wave_ids: List[str] = []
    if raw_waves is not None:
        if not isinstance(raw_waves, list) or not raw_waves:
            raise ConversionError("旧关卡 waves 必须是非空数组")
        if len(raw_waves) > MAX_WAVES:
            raise ConversionError("旧关卡 waves 超过 %d 波" % MAX_WAVES)
        seen_wave_ids = set()
        for index, wave in enumerate(raw_waves):
            if not isinstance(wave, dict):
                raise ConversionError("waves[%d] 必须是字典" % index)
            wave_id = wave.get("id")
            if not isinstance(wave_id, str) or not wave_id.strip():
                raise ConversionError("waves[%d].id 必须是非空字符串" % index)
            if wave_id in seen_wave_ids:
                raise ConversionError("waves[%d].id 重复：%s" % (index, wave_id))
            seen_wave_ids.add(wave_id)
            wave_ids.append(wave_id)
            if "name" in wave and not isinstance(wave["name"], str):
                raise ConversionError("waves[%d].name 必须是字符串" % index)
            if "wait_after_clear" in wave and not _is_number(wave["wait_after_clear"]):
                raise ConversionError("waves[%d].wait_after_clear 必须是有限数值" % index)

    spawns: List[Dict[str, Any]] = []
    seen_spawn_ids = set()
    for index, spawn in enumerate(raw_spawns):
        if not isinstance(spawn, dict):
            raise ConversionError("spawns[%d] 必须是字典" % index)
        spawn_id = spawn.get("id")
        if not isinstance(spawn_id, str) or not spawn_id.strip():
            raise ConversionError("spawns[%d].id 必须是非空字符串" % index)
        if spawn_id in seen_spawn_ids:
            raise ConversionError("spawns[%d].id 重复：%s" % (index, spawn_id))
        seen_spawn_ids.add(spawn_id)
        template_id = spawn.get("template_id")
        if template_id not in templates:
            raise ConversionError("spawns[%d].template_id 引用了不存在的模板 %r" % (index, template_id))
        time_value = spawn.get("time")
        if not _is_number(time_value) or float(time_value) < 0.0:
            raise ConversionError("spawns[%d].time 必须是不小于 0 的有限数值" % index)
        count = spawn.get("count", 1)
        if not _is_int(count) or not (1 <= count <= MAX_ENEMIES):
            raise ConversionError("spawns[%d].count 必须是 1..%d 的整数" % (index, MAX_ENEMIES))
        interval = spawn.get("interval", 0.0)
        if not _is_number(interval) or float(interval) < 0.0:
            raise ConversionError("spawns[%d].interval 必须是不小于 0 的有限数值" % index)
        cell = spawn.get("cell")
        if (
            not isinstance(cell, list)
            or len(cell) != 2
            or not _is_int(cell[0])
            or not _is_int(cell[1])
        ):
            raise ConversionError("spawns[%d].cell 必须是 [x, y] 整数数组" % index)
        x, y = int(cell[0]), int(cell[1])
        if not (0 <= x < width and 0 <= y < height):
            raise ConversionError("spawns[%d].cell (%d,%d) 超出棋盘（坐标从1开始）" % (index, x + 1, y + 1))
        if terrain is not None:
            kind = terrain[y][x]
            if kind == "#":
                raise ConversionError("spawns[%d].cell (%d,%d)（坐标从1开始）是障碍格 #" % (index, x + 1, y + 1))
            if kind == "F" and templates[template_id]["class_id"] not in FIXED_POINT_CLASSES:
                raise ConversionError(
                    "spawns[%d].cell (%d,%d)（坐标从1开始）是固定远程位 F，只能生成 mage/archer，模板 %s 的职业是 %s"
                    % (index, x + 1, y + 1, template_id, templates[template_id]["class_id"])
                )
        wave_ref = spawn.get("wave")
        if raw_waves is not None:
            if not isinstance(wave_ref, str) or wave_ref not in wave_ids:
                raise ConversionError("spawns[%d].wave 必须引用 waves 中存在的波次" % index)
        spawns.append(
            {
                "index": index,
                "id": spawn_id,
                "time": float(time_value),
                "template_id": template_id,
                "cell": [x, y],
                "count": int(count),
                "interval": float(interval),
                "wave": wave_ref if isinstance(wave_ref, str) else None,
            }
        )

    return {
        "document": document,
        "width": int(width),
        "height": int(height),
        "deployment": deployment,
        "deployment_cells": deployment_cells,
        "terrain": terrain,
        "rules": rules,
        "templates": templates,
        "spawns": spawns,
        "wave_ids": wave_ids,
    }


def _format_number(value: float) -> str:
    if float(value) == math.floor(float(value)) and abs(float(value)) < 1e15:
        return str(int(value))
    return ("%.9f" % float(value)).rstrip("0").rstrip(".")


def _convert(parsed: Dict[str, Any], input_path: str, output_path: str) -> Tuple[Dict[str, Any], Dict[str, Any]]:
    spawns: List[Dict[str, Any]] = parsed["spawns"]
    wave_ids: List[str] = parsed["wave_ids"]
    raw_waves = parsed["document"].get("waves")

    groups: List[Dict[str, Any]] = []
    if raw_waves is None:
        groups.append({"id": "wave_1", "name": "全部敌人", "source": None, "records": list(spawns)})
    else:
        id_to_group: Dict[str, Dict[str, Any]] = {}
        for index, wave in enumerate(raw_waves):
            group = {
                "id": wave_ids[index],
                "name": wave.get("name") if isinstance(wave.get("name"), str) else "",
                "source": wave,
                "records": [],
            }
            groups.append(group)
            id_to_group[wave_ids[index]] = group
        for spawn in spawns:
            id_to_group[spawn["wave"]]["records"].append(spawn)

    kept: List[Dict[str, Any]] = []
    dropped: List[Dict[str, Any]] = []
    waves_output: List[Dict[str, Any]] = []
    removed_fields: List[Dict[str, Any]] = []
    notices: List[str] = []
    next_enemy_number = 1

    for group in groups:
        records: List[Dict[str, Any]] = group["records"]
        if not records:
            raise ConversionError("旧波 %s 没有出怪记录，无法转换成非空 wave" % group["id"])
        earliest = min(record["time"] for record in records)
        retained = [record for record in records if abs(record["time"] - earliest) <= TIME_EPSILON]
        if not retained:
            raise ConversionError("旧波 %s 找不到最早生成记录" % group["id"])
        used_cells = set()
        wave_enemies: List[Dict[str, Any]] = []
        for record in retained:
            cell = (record["cell"][0], record["cell"][1])
            if cell in used_cells:
                reason = "同时间同格：源顺序更早的记录已占用该格，本批 %d 个实体全部丢弃" % record["count"]
                for entity_index in range(record["count"]):
                    dropped.append(
                        {
                            "wave_id": group["id"],
                            "source_spawn_id": record["id"],
                            "entity_index": entity_index,
                            "time": record["time"] + entity_index * record["interval"],
                            "template_id": record["template_id"],
                            "cell": [cell[0], cell[1]],
                            "reason": reason,
                        }
                    )
                continue
            used_cells.add(cell)
            enemy_id = "e%d" % next_enemy_number
            next_enemy_number += 1
            wave_enemies.append(
                {
                    "id": enemy_id,
                    "template_id": record["template_id"],
                    "cell": [cell[0], cell[1]],
                }
            )
            kept.append(
                {
                    "wave_id": group["id"],
                    "source_spawn_id": record["id"],
                    "enemy_id": enemy_id,
                    "template_id": record["template_id"],
                    "cell": [cell[0], cell[1]],
                    "source_time": earliest,
                }
            )
            if record["count"] > 1:
                reason = (
                    "同一生成批次只保留最早实际生成的 1 个实体（count=%d, interval=%s%s）；其余实体丢弃"
                    % (
                        record["count"],
                        _format_number(record["interval"]),
                        "，interval==0 时同格去重为 1" if record["interval"] == 0.0 else "",
                    )
                )
                for entity_index in range(1, record["count"]):
                    dropped.append(
                        {
                            "wave_id": group["id"],
                            "source_spawn_id": record["id"],
                            "entity_index": entity_index,
                            "time": record["time"] + entity_index * record["interval"],
                            "template_id": record["template_id"],
                            "cell": [cell[0], cell[1]],
                            "reason": reason,
                        }
                    )
        # 该波其它时间的记录整体丢弃（无论格子是否不同）。
        for record in records:
            if abs(record["time"] - earliest) <= TIME_EPSILON:
                continue
            reason = "晚于本波最早实际生成时间 %s 秒：本波只保留最早一批并把时间平移到 0" % _format_number(earliest)
            for entity_index in range(record["count"]):
                dropped.append(
                    {
                        "wave_id": group["id"],
                        "source_spawn_id": record["id"],
                        "entity_index": entity_index,
                        "time": record["time"] + entity_index * record["interval"],
                        "template_id": record["template_id"],
                        "cell": list(record["cell"]),
                        "reason": reason,
                    }
                )
        if not wave_enemies:
            raise ConversionError("旧波 %s 转换后没有敌人（全部同格去重），schema 2 不允许空波" % group["id"])
        if len(wave_enemies) > MAX_ENEMIES:
            raise ConversionError("旧波 %s 保留敌人超过 %d" % (group["id"], MAX_ENEMIES))
        wave_output: Dict[str, Any] = {"id": group["id"], "enemies": wave_enemies}
        if group["name"]:
            wave_output["name"] = group["name"]
        waves_output.append(wave_output)
        source_wave = group["source"]
        if isinstance(source_wave, dict) and "wait_after_clear" in source_wave:
            removed_fields.append(
                {
                    "path": "waves[%s].wait_after_clear" % group["id"],
                    "value": source_wave["wait_after_clear"],
                    "reason": "schema 2 的清波衔接由 0.5/2 秒固定流程控制，不再有 wait_after_clear",
                }
            )

    if next_enemy_number - 1 > MAX_ENEMIES:
        raise ConversionError("转换后敌人总数 %d 超过上限 %d" % (next_enemy_number - 1, MAX_ENEMIES))

    rules = parsed["rules"]
    rules_output: Dict[str, Any] = {}
    for key in ("max_units", "timeout", "default_seed"):
        if key in rules:
            rules_output[key] = rules[key]
    for key, reason in (
        ("revives", "schema 2 没有复活机制"),
        ("revive_delay", "schema 2 没有复活机制"),
    ):
        if key in rules:
            removed_fields.append({"path": "rules.%s" % key, "value": rules[key], "reason": reason})
    map_output: Dict[str, Any] = {
        "width": parsed["width"],
        "height": parsed["height"],
        "deployment": list(parsed["deployment"]),
    }
    if parsed["terrain"] is not None:
        map_output["terrain"] = list(parsed["terrain"])

    output: Dict[str, Any] = {
        "schema_version": SCHEMA_VERSION,
        "id": parsed["document"]["id"],
        "name": parsed["document"]["name"],
        "map": map_output,
        "rules": rules_output,
        "enemy_templates": copy.deepcopy(parsed["templates"]),
        "waves": waves_output,
    }
    for template_id, template in output["enemy_templates"].items():
        stats = template["stats"]
        previous_radius = stats.get("radius", 0.3)
        if previous_radius != 0.3:
            notices.append("模板 %s 的受击半径从 %s 统一为 0.3 格。" % (template_id, previous_radius))
        stats["radius"] = 0.3

    if isinstance(parsed["document"].get("description"), str):
        output["description"] = parsed["document"]["description"]

    removed_fields.append(
        {
            "path": "spawns",
            "value": len(spawns),
            "reason": "schema 2 用 waves[].enemies 的固定格替代旧生成时间表；被丢弃的实体见 dropped",
        }
    )
    if raw_waves is None:
        notices.append("旧文件没有 waves：整条绝对时间线转换为单个 wave（wave_1）。")
    notices.append("每个旧波只保留最早实际生成时间的记录；保留批次时间平移到 0，其它实体全部丢弃。")
    notices.append("count>1 的保留批次只保留最早 1 个实体（interval==0 时同格去重为 1）。")

    report: Dict[str, Any] = {
        "schema_version": SCHEMA_VERSION,
        "source_path": input_path,
        "output_path": output_path,
        "source_schema_version": 1,
        "source_sha256": _sha256_file(input_path),
        "kept": kept,
        "dropped": dropped,
        "removed_fields": removed_fields,
        "notices": notices,
        "counts": {
            "source_spawns": len(spawns),
            "source_waves": len(waves_output),
            "kept_enemies": len(kept),
            "dropped_entities": len(dropped),
        },
    }
    return output, report


def _sha256_file(path: str) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _cell_label(cell: List[int]) -> str:
    return "(%d,%d)（坐标从1开始）" % (int(cell[0]) + 1, int(cell[1]) + 1)


def _validate_output(output: Dict[str, Any]) -> None:
    """转换结果的独立自检：任何一条失败都拒绝写盘。"""
    expected_top = {"schema_version", "id", "name", "description", "map", "rules", "enemy_templates", "waves"}
    if set(output.keys()) - expected_top:
        raise ConversionError("内部错误：输出包含未知顶层字段 %s" % sorted(set(output.keys()) - expected_top))
    if output.get("schema_version") != SCHEMA_VERSION:
        raise ConversionError("内部错误：输出 schema_version 不是 2")
    map_data = output["map"]
    width = int(map_data["width"])
    height = int(map_data["height"])
    deployment = map_data["deployment"]
    deployment_cells = {
        (x, y) for y, row in enumerate(deployment) for x, char in enumerate(row) if char == "1"
    }
    terrain = map_data.get("terrain")
    if terrain is not None:
        _validate_connected(terrain)
    templates = output["enemy_templates"]
    waves = output["waves"]
    if not waves:
        raise ConversionError("内部错误：输出没有 waves")
    seen_enemy_ids = set()
    total = 0
    for wave in waves:
        if not wave.get("enemies"):
            raise ConversionError("内部错误：输出 wave %s 没有敌人" % wave.get("id"))
        seen_cells = set()
        for enemy in wave["enemies"]:
            total += 1
            enemy_id = enemy["id"]
            if enemy_id in seen_enemy_ids:
                raise ConversionError("内部错误：输出敌人 id 重复 %s" % enemy_id)
            seen_enemy_ids.add(enemy_id)
            template_id = enemy["template_id"]
            if template_id not in templates:
                raise ConversionError("内部错误：输出引用不存在的模板 %s" % template_id)
            x, y = int(enemy["cell"][0]), int(enemy["cell"][1])
            if not (0 <= x < width and 0 <= y < height):
                raise ConversionError("输出敌人格 %s 越界" % _cell_label([x, y]))
            if (x, y) in seen_cells:
                raise ConversionError("输出 wave %s 内敌人格 %s 重复" % (wave.get("id"), _cell_label([x, y])))
            seen_cells.add((x, y))
            if (x, y) in deployment_cells:
                raise ConversionError(
                    "输出敌人格 %s 落在玩家部署区：schema 2 要求整片部署区与所有波次敌人格互斥（不静默修复）"
                    % _cell_label([x, y])
                )
            if terrain is not None:
                kind = terrain[y][x]
                if kind == "#":
                    raise ConversionError("输出敌人格 %s 是障碍格 #" % _cell_label([x, y]))
                if kind == "F" and templates[template_id]["class_id"] not in FIXED_POINT_CLASSES:
                    raise ConversionError("输出敌人格 %s 是固定远程位 F，但模板职业不是 mage/archer" % _cell_label([x, y]))
    if total > MAX_ENEMIES:
        raise ConversionError("输出敌人总数 %d 超过 %d" % (total, MAX_ENEMIES))
    rules = output["rules"]
    if set(rules.keys()) - {"max_units", "timeout", "default_seed"}:
        raise ConversionError("内部错误：输出 rules 含旧字段")
    if "max_units" in rules and (not _is_int(rules["max_units"]) or not 1 <= rules["max_units"] <= MAX_UNITS_LIMIT):
        raise ConversionError("输出 rules.max_units 必须是 1..%d 的整数" % MAX_UNITS_LIMIT)
    if "timeout" in rules and (not _is_number(rules["timeout"]) or not 0.0 < float(rules["timeout"]) <= MAX_TIMEOUT):
        raise ConversionError("输出 rules.timeout 必须大于 0 且不超过 %d" % int(MAX_TIMEOUT))
    if "default_seed" in rules and not _is_int(rules["default_seed"]):
        raise ConversionError("输出 rules.default_seed 必须是整数")
    for template_id, template in templates.items():
        stats = template["stats"]
        if not isinstance(stats, dict) or set(stats.keys()) - set(STATS_FIELDS):
            raise ConversionError("输出模板 %s 含未知统计字段" % template_id)
        for field_name, value in stats.items():
            if not _is_number(value):
                raise ConversionError("输出模板 %s.%s 不是有限数值" % (template_id, field_name))
        if "hp" in stats and float(stats["hp"]) <= 0.0:
            raise ConversionError("输出模板 %s.hp 必须为正数" % template_id)
        for field_name in ("damage", "range", "windup", "backswing", "projectile_speed", "aoe_radius"):
            if field_name in stats and float(stats[field_name]) < 0.0:
                raise ConversionError("输出模板 %s.%s 不能为负数" % (template_id, field_name))
        if "attack_interval" in stats and float(stats["attack_interval"]) <= 0.0:
            raise ConversionError("输出模板 %s.attack_interval 必须为正数" % template_id)
        if "move_speed" in stats and float(stats["move_speed"]) <= 0.0:
            raise ConversionError("输出模板 %s.move_speed 必须为正数" % template_id)
        if "radius" in stats and abs(float(stats["radius"]) - 0.3) > 1e-9:
            raise ConversionError("输出模板 %s.radius 必须为 0.3 格" % template_id)
        if "attack_interval" in stats and "windup" in stats and "backswing" in stats:
            if float(stats["attack_interval"]) + 1e-9 < float(stats["windup"]) + float(stats["backswing"]):
                raise ConversionError("输出模板 %s.attack_interval 小于 windup+backswing" % template_id)
    for wave in waves:
        if set(wave.keys()) - {"id", "name", "enemies"}:
            raise ConversionError("内部错误：输出 wave 含旧字段")
        for enemy in wave["enemies"]:
            if set(enemy.keys()) != {"id", "template_id", "cell"}:
                raise ConversionError("内部错误：输出 enemy 键集不正确")


def _write_json_atomic(path: str, data: Any) -> None:
    directory = os.path.dirname(os.path.abspath(path))
    if directory and not os.path.isdir(directory):
        os.makedirs(directory, exist_ok=True)
    text = json.dumps(data, ensure_ascii=False, indent=2) + "\n"
    handle = tempfile.NamedTemporaryFile("w", encoding="utf-8", dir=directory or None, delete=False, suffix=".tmp")
    temp_path = handle.name
    try:
        with handle:
            handle.write(text)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(temp_path, path)
    except Exception:
        try:
            os.unlink(temp_path)
        except OSError:
            pass
        raise


def _same_path(a: str, b: str) -> bool:
    return os.path.normcase(os.path.abspath(a)) == os.path.normcase(os.path.abspath(b))


def main(argv: Optional[List[str]] = None) -> int:
    _stdout_utf8()
    parser = argparse.ArgumentParser(
        prog="convert_legacy.py",
        description="把 PvE schema 1 旧关卡显式转换为 schema 2；不覆盖输入，不做平衡性调整。",
        epilog=(
            "示例：python convert_legacy.py old.json new.json\n"
            "报告默认写到 <输出>.report.json；可用 --report 覆盖。"
        ),
    )
    parser.add_argument("input", help="输入 schema 1 关卡 JSON")
    parser.add_argument("output", help="输出 schema 2 关卡 JSON（必须显式给出，已存在时需要 --force）")
    parser.add_argument("--report", default=None, help="转换报告 JSON 路径（默认 <output>.report.json）")
    parser.add_argument("--force", action="store_true", help="允许覆盖已存在的输出（输入永不覆盖）")
    parser.add_argument("--quiet", action="store_true", help="不打印摘要")
    args = parser.parse_args(argv)

    try:
        if _same_path(args.input, args.output):
            raise ConversionError("输出路径与输入相同：转换器绝不覆盖输入")
        report_path = args.report or (args.output + ".report.json")
        if _same_path(args.input, report_path):
            raise ConversionError("报告路径与输入相同：拒绝覆盖输入")
        if os.path.exists(args.output) and not args.force:
            raise ConversionError("输出已存在：%s（需要 --force 才覆盖）" % args.output)
        document = _load_json(args.input)
        parsed = _validate_old(document)
        output, report = _convert(parsed, args.input, args.output)
        _validate_output(output)
        after_hash = _sha256_file(args.input)
        if after_hash != report["source_sha256"]:
            raise ConversionError("内部错误：转换过程改写了输入文件")
        report["input_sha256_after"] = after_hash
        _write_json_atomic(args.output, output)
        _write_json_atomic(report_path, report)
    except ConversionError as exc:
        print("转换失败：%s" % exc, file=sys.stderr)
        return 1
    except OSError as exc:
        print("转换失败（文件系统）：%s" % exc, file=sys.stderr)
        return 1

    if not args.quiet:
        counts = report["counts"]
        print("已转换：%s -> %s" % (args.input, args.output))
        print(
            "wave=%d，保留敌人=%d，丢弃实体=%d，移除旧字段=%d"
            % (
                counts["source_waves"],
                counts["kept_enemies"],
                counts["dropped_entities"],
                len(report["removed_fields"]),
            )
        )
        print("报告：%s" % report_path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
