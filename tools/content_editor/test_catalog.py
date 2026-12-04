"""Regression coverage for preserving unrelated work across browser edits."""

import json
import shutil
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import stages
import people
import editorial
import catalog
import ai_tasks
from catalog import Catalog, Conflict, ITEM_FILES, SHOP

ROOT = Path(__file__).resolve().parents[2]


class ContentEditing(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for f in (
            *ITEM_FILES,
            *editorial.SOURCES,
            *set().union(*people.SOURCES.values()),
            *stages.FILES,
            stages.LANDMARKS,
            catalog.ICON_DIRECTORY,
            catalog.ITEM_EFFECTS,
            catalog.INTERFACE_COPY,
            "scripts/contracts/glossary.gd",
            "data/copy/npc_dialogue.json",
        ):
            dst = self.root / f
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / f, dst)
        shutil.copytree(ROOT / stages.STAGE_DIR, self.root / stages.STAGE_DIR)
        self.store = Catalog(self.root)
        self.records = self.store.index()["records"]

    def fresh(self):
        base = next(
            r
            for r in self.records
            if r["module"] == "items" and r["key"] == "timber_bundle"
        )
        return {
            **base,
            "create": True,
            "key": "editor_test_bundle",
            "value": {**base["value"], "id": "editor_test_bundle", "name": "试制木箱"},
        }

    def test_independent_item_icon_keeps_its_qualified_id_on_save(self):
        index = self.root / catalog.ICON_DIRECTORY
        entries = json.loads(index.read_text())
        entries['items/trial_lamp'] = {'image':'items/trial_lamp/icon.png'}
        index.write_text(json.dumps(entries))
        self.store = Catalog(self.root)
        req = self.fresh()
        req['value']['icon_id'] = 'items/trial_lamp'
        raw, changes, _ = self.store.proposal(req)
        self.store.commit(raw, changes)
        row = next(row for row in json.loads((self.root/SHOP).read_text())['items'] if row['id']==req['key'])
        self.assertEqual(row['icon_id'], 'items/trial_lamp')

    def test_item_and_keepsake_names_allow_short_and_long_names(self):
        for name in ("茶罐", "手工彩绘茶罐"):
            record = self.fresh()
            record["value"]["name"] = name
            _, changes, _ = self.store.proposal(record)
            self.assertIn(name, changes[SHOP])
        record = next(
            r for r in self.records
            if r["module"] == "glossary" and r["key"] == "KEEPSAKES/ks_pet_kohaku"
        )
        record["value"]["词条"] = "小狗的布项圈"
        _, changes, _ = self.store.proposal(record)
        self.assertIn("小狗的布项圈", changes[people.NEIGHBORS])

    def test_module_index_is_scoped_and_preserves_record_revisions(self):
        for module in sorted(catalog.EDITOR_MODULES):
            expected = [row for row in self.records if row["module"] == module]
            self.assertEqual(self.store.index(module)["records"], expected, module)
        with patch.object(self.store, "copy_files", side_effect=AssertionError("loaded unrelated copy")):
            items = self.store.index("items")
        self.assertNotIn("people_schema", items)
        self.assertNotIn("stage_schema", items)
        with self.assertRaisesRegex(ValueError, "未知内容模块"):
            self.store.index("unknown")

    def test_existing_records_round_trip(self):
        for record in self.records:
            if record["module"] in ("items", *people.MODULES):
                self.assertFalse(self.store.proposal(record)[1], record["key"])

    def test_stage_scopes_and_art_are_independent(self):
        def stage():
            return next(
                r for r in stages.index(self.store)[0] if r["key"] == "stage_011"
            )

        record = stage()
        raw, data = stages.prepare(self.store, record)
        self.assertEqual(self.store.diff(raw, data)[1], {})
        record["value"]["template"]["waves"][0]["enemies"][0]["hp"] = 7
        record["value"]["profile"] = "night"
        raw, data = stages.prepare(self.store, record)
        path = stages.stage_path("stage_011")
        wave_id = data[path]["waves"]
        self.assertNotEqual(wave_id, "wave_slot_1")
        self.assertEqual(data[stages.WAVES][wave_id]["template"]["waves"][0]["enemies"][0]["hp"], 7)
        self.assertEqual(data[path]["art"]["effects"]["profile"], "night")
        self.store.commit(raw, self.store.diff(raw, data)[1])
        self.assertRaises(Conflict, stages.prepare, self.store, record)
        record = stage()
        record["value"]["scope"] = "inherit"
        raw, data = stages.prepare(self.store, record)
        self.assertEqual(data[path]["waves"], "wave_slot_1")
        self.assertEqual(set(self.store.diff(raw, data)[1]), {path})
        record["value"]["scope"] = "shared"
        record["value"]["wave_id"] = "wave_slot_1"
        record["value"]["template"]["desc"] = "共享波次"
        raw, data = stages.prepare(self.store, record)
        self.assertEqual(data[stages.WAVES]["wave_slot_1"]["template"]["desc"], "共享波次")
        self.assertNotEqual(data[stages.WAVES][wave_id]["template"]["desc"], "共享波次")

    def test_reject_wave_for_incompatible_board(self):
        record = next(r for r in self.records if r["key"] == "stage_011")
        record["value"]["layout"] = next(
            key for key in stages.index(self.store)[1]["maps"]
            if key not in stages.index(self.store)[1]["waves"][record["value"]["wave_id"]]["boards"]
        )
        with self.assertRaisesRegex(ValueError, "支持当前棋盘"):
            stages.prepare(self.store, record)

    def test_invalid_stage_payload(self):
        record = next(r for r in self.records if r["key"] == "stage_011")
        record["value"]["template"]["waves"][0]["enemies"][0]["hp"] = -1
        with self.assertRaises(ValueError):
            stages.prepare(self.store, record)

    def test_stale_shared_wave_cannot_replace_other_edit(self):
        row = next(row for row in self.records if row["key"] == "stage_001")
        _, data = stages.read(self.store)
        pending = dict(row, value={**row["value"], "scope": "shared", "wave_id": "wave_slot_3",
                                  "template": data[stages.WAVES]["wave_slot_3"]["template"]})
        pending["dependencies"] = stages.dependencies(data, row["key"], pending["value"])
        wave_path = self.root / stages.WAVES
        current = json.loads(wave_path.read_bytes())
        current["wave_slot_3"]["template"]["desc"] = "另一位编辑者先保存的波次说明"
        wave_path.write_text(json.dumps(current, ensure_ascii=False))
        with self.assertRaisesRegex(Conflict, "另一位编辑者先保存"):
            ai_tasks.save(self.store, dict(request=pending, note="", before=row["value"],
                                           title=row["title"], files=row["files"]))
        self.assertEqual(json.loads(wave_path.read_bytes()), current)

    def test_disjoint_stage_edit_can_rebase(self):
        row = next(row for row in self.records if row["key"] == "stage_001")
        _, data = stages.read(self.store)
        pending = dict(row, value={**row["value"], "profile": "night"})
        pending["dependencies"] = stages.dependencies(data, row["key"], pending["value"])
        other = self.root / stages.stage_path("stage_002")
        current = json.loads(other.read_bytes())
        current["art"]["effects"] = {"profile": "dusk"}
        other.write_text(json.dumps(current))
        raw, updated = stages.prepare(self.store, pending)
        self.store.commit(raw, self.store.diff(raw, updated)[1])
        self.assertEqual(json.loads(other.read_bytes()), current)

    def test_achievement_uses_registered_collection_metric(self):
        schema = self.store.index("achievements")["achievement_schema"]
        request = {
            "module": "achievements", "key": "test_collection_goal", "create": True,
            "revision": schema["revision"], "value": {
                "name": "这锤子该退休了", "desc": "招募两类人物。", "kind": "humans_recruited",
                "goal": 2, "stage": 1, "wood": 40,
            },
        }
        name = request["value"]["name"]
        request["value"]["name"] = name + "吧"
        with self.assertRaisesRegex(ValueError, "1–7"):
            self.store.proposal(request)
        request["value"]["name"] = name
        raw, changes, _ = self.store.proposal(request)
        self.store.commit(raw, changes)
        data = json.loads((self.root / editorial.BALANCE).read_bytes())
        self.assertEqual(data["achievements"][-1]["kind"], "humans_recruited")
        row = next(row for row in self.store.index("achievements")["records"] if row["key"] == request["key"])
        row["value"]["名称"] = name + "吧"
        with self.assertRaisesRegex(ValueError, "1–7"):
            self.store.proposal(row)

    def test_item_effect_arguments_follow_the_selected_effect(self):
        req = self.fresh()
        req["value"].update(effect_args={"base": 7, "per_camp": 2}, desc="获得 {amount} [[icon:wood]]。")
        raw, changes, _ = self.store.proposal(req)
        self.store.commit(raw, changes)
        item = next(row for row in json.loads((self.root / SHOP).read_bytes())["items"] if row["id"] == req["key"])
        self.assertEqual(item["effect_args"], {"base": 7, "per_camp": 2})
        saved = next(row for row in self.store.index("items")["records"] if row["key"] == req["key"])
        saved["value"]["use_kind"] = "open_mats"
        with self.assertRaisesRegex(ValueError, "per_camp"):
            self.store.proposal(saved)

    def test_ai_only_draft_keeps_game_files_untouched(self):
        req = self.fresh()
        req["value"].update(icon_id=ai_tasks.AI_ICON, use_kind="__ai_effect__", desc="")
        before = self.store.read(ITEM_FILES)
        report = ai_tasks.save(self.store, dict(
            request=req, note="用于回营", title=req["title"], files=req["files"], before={}
        ))
        self.assertFalse(report["applied"])
        self.assertEqual(before, self.store.read(ITEM_FILES))
        entry = report["entry"]
        self.assertEqual(entry["icon"]["bind"]["item_id"], req["key"])
        self.assertIn("动态参数", entry["pending_validation"])
        self.assertEqual(list(ai_tasks.pending(Catalog(self.root)).values()), [entry])

    def test_ai_registered_placeholder_then_new_icon_binding(self):
        req = self.fresh()
        req["value"].update(icon_id=ai_tasks.AI_ICON)
        report = ai_tasks.save(self.store, dict(
            request=req, note="", title=req["title"], files=req["files"], before={}
        ))
        self.assertTrue(report["applied"])
        self.assertEqual(report["entry"]["values"]["icon_id"], "items/coin")
        self.assertIn(SHOP, report["entry"]["source_files"])

        target = report["entry"]["icon"]
        image = self.root / target["path"]
        image.parent.mkdir(parents=True)
        image.write_bytes(b"icon fixture")
        # The editor only offers the generated asset after the index is rebuilt.
        self.store.refresh_icons()
        self.assertNotIn(target["id"], self.store.icons)
        index = self.root / catalog.ICON_DIRECTORY
        entries = json.loads(index.read_bytes())
        entries[target["id"]] = {"image": image.relative_to(self.root / "assets/icons").as_posix()}
        index.write_text(json.dumps(entries))
        record = next(r for r in self.store.index("items")["records"] if r["key"] == req["key"])
        payload = {**record, "value": {**record["value"], "icon_id": ai_tasks.AI_ICON}}
        report = ai_tasks.save(self.store, dict(
            request=payload, note="", title=record["title"], files=record["files"], before=record["value"]
        ))
        self.assertTrue(report["applied"])
        self.assertEqual(report["entry"]["values"]["icon_id"], target["id"])
        self.assertEqual(report["pending"], [])

    def test_preview_then_save(self):
        req = self.fresh()
        before = self.store.read(ITEM_FILES)
        raw, changes, diff = self.store.proposal(req)
        self.assertEqual(before, self.store.read(ITEM_FILES))
        self.assertIn("试制木箱", diff)
        self.store.commit(raw, changes)
        saved = next(
            r
            for r in self.store.index()["records"]
            if r["module"] == "items" and r["key"] == req["key"]
        )
        self.assertEqual(saved["value"], req["value"])
        with self.assertRaises(Conflict):
            self.store.proposal(req)
        req["revision"] = saved["revision"]
        with self.assertRaises(ValueError):
            self.store.proposal(req)

    def test_reject_external_change_and_restore_partial_write(self):
        raw, changes, _ = self.store.proposal(self.fresh())
        atomic = catalog.atomic

        def fail(path, content):
            if path == self.root / SHOP:
                raise OSError("disk unavailable")
            atomic(path, content)

        with patch.object(catalog, "atomic", fail), self.assertRaises(OSError):
            self.store.commit(raw, changes)
        self.assertEqual(self.store.read(raw), raw)
        (self.root / SHOP).write_bytes(raw[SHOP] + b"\n")
        with self.assertRaises(Conflict):
            self.store.commit(raw, changes)
        self.assertEqual((self.root / SHOP).read_bytes(), raw[SHOP] + b"\n")

    def test_wish_template_and_private_bond(self):
        wish = next(r for r in self.records if "rumor.wish" in r["key"])
        for text in ("想要{gift}", "最多减少 5 点情谊。{gift}{neighbor}"):
            with self.assertRaises(ValueError):
                self.store.proposal({**wish, "value": {"text": text}})
        raw, changes, _ = self.store.proposal(
            {**wish, "value": {"text": "“{gift}”是{neighbor}的心愿。"}}
        )
        self.store.commit(raw, changes)

    def test_neighbor_dialogue_and_routines(self):
        doc = json.loads((self.root / people.NEIGHBORS).read_bytes())
        for index in (0, 14):
            key = doc["neighbors"][index]["id"]
            row = next(
                r
                for r in self.store.index()["records"]
                if r["key"] == key and r["module"] == "neighbors"
            )
            row["value"]["texts"]["profile/gift_reply"] = "情谊值为 30"
            with self.assertRaises(ValueError):
                self.store.proposal(row)
            row["value"]["texts"]["profile/gift_reply"] = "「这份心意，我收下了。」"
            with self.assertRaisesRegex(ValueError, "中文双引号"):
                self.store.proposal(row)
            row["value"]["texts"]["profile/gift_reply"] = "“请替我谢谢[[term:NPC_NAMES/innkeeper_osuzu]]。”"
            row["value"]["texts"]["profile/personality"] = "爽朗直率"
            row["value"]["schedule"]["midday"]["activity"] = "整理行囊"
            raw, changes, _ = self.store.proposal(row)
            self.assertEqual(list(changes), [people.NEIGHBORS])
            self.store.commit(raw, changes)
            fresh = next(
                r
                for r in self.store.index()["records"]
                if r["key"] == key and r["module"] == "neighbors"
            )
            self.assertEqual(fresh["value"], row["value"])

    def test_pool_transfer_and_region_replacement(self):
        human = next(
            r for r in self.records if r["module"] == "humans" and not r["default_for"]
        )
        old = human["value"]["pool"]
        new = "mage" if old != "mage" else "knight"
        human["value"]["pool"] = new
        raw, changes, _ = self.store.proposal(human)
        self.assertEqual(json.loads(changes[people.NAMES])[human["key"]]["job"], new)
        monster = next(r for r in self.records if r["module"] == "monsters")
        campaign = json.loads((self.root / people.CAMPAIGN).read_bytes())
        region = next(
            i
            for i in range(len(campaign["regions"]))
            if people.roster(campaign, i)["warrior"] != monster["key"]
        )
        monster["value"]["assignments"] = [
            dict(region=region, slot="warrior", visual=monster["key"])
        ]
        raw, changes, _ = self.store.proposal(monster)
        campaign["region_enemy_visuals"][region]["warrior"] = monster["key"]
        self.assertEqual(json.loads(changes[people.CAMPAIGN]), campaign)
        self.store.commit(raw, changes)
        with self.assertRaises(Conflict):
            self.store.proposal(monster)

    def test_editorial_records_round_trip(self):
        for record in self.records:
            if record["module"] in editorial.MODULES and not record.get("target"):
                self.assertFalse(self.store.proposal(record)[1], record["key"])

    def test_almanac_stories_are_editable_by_entry_id(self):
        entries = {}
        for module in ("codex", "occasions"):
            for row in self.store.index(module)["records"]:
                if "图鉴正文" in row["value"]:
                    key = f"occasions:{row['key']}" if module == "occasions" else row["key"]
                    entries[key] = row
        self.assertEqual(len(entries), 60)
        story_key = "codex_almanac_catalog.entry_stories"
        for key in ("phenomena:rainbow", "spells:plum_rain", "terms:0", "occasions:new_year"):
            row = entries[key]
            row["value"]["图鉴正文"] = "营门外传来一阵笑声。"
            _, changes, _ = self.store.proposal(row)
            self.assertEqual(set(changes), {editorial.LABELS})
            data = json.loads(changes[editorial.LABELS])
            self.assertEqual(data[story_key][key], row["value"]["图鉴正文"])

    def test_occasions_publish_one_name_by_id(self):
        records = self.store.index("occasions")
        rows = {row["key"]: row for row in records["records"]}
        self.assertEqual(len(rows), 12)
        expected = ("新年", "花见", "七夕", "夏祭", "中秋", "万圣", "圣诞", "除夜", "集市", "天灯", "丰宴", "观象")
        self.assertEqual(tuple(row["title"] for row in rows.values()), expected)
        for key, row in rows.items():
            self.assertNotIn("短称", row["value"])
            self.assertEqual(row["value"]["名称"], row["title"])
            self.assertEqual(records["copy_terms"][f"OCCASIONS/{key}"], row["title"])

        row = rows["hanami"]
        row["value"]["名称"] = "赏樱"
        raw, changes, _ = self.store.proposal(row)
        self.assertEqual(set(changes), {editorial.OCCASIONS})
        self.store.commit(raw, changes)
        self.assertEqual(self.store.index("occasions")["copy_terms"]["OCCASIONS/hanami"], "赏樱")

    def test_human_codex_edit_has_moves_and_story(self):
        key = "Humans/Knight/Bulwark"
        human = next(r for r in self.store.index("humans")["records"] if r["key"] == key)
        profile = human["value"]["profile"]
        self.assertEqual(set(profile), {"skill_name", "story"})
        self.assertNotIn("lore", human["value"])
        self.assertNotIn("role", human["value"]["archetype"])
        profile["story"] = "他让开城门，让旅人先进去。"
        raw, changes, _ = self.store.proposal(human)
        self.assertEqual(set(changes), {people.NAMES})
        self.assertEqual(json.loads(changes[people.NAMES])[key]["profile"]["story"], profile["story"])
        human["value"]["profile"]["role"] = "守门"
        with self.assertRaisesRegex(ValueError, "资料字段无效"):
            self.store.proposal(human)
        monster = self.store.index("monsters")["records"][0]
        self.assertEqual(set(monster["value"]["profile"]), {"skill_name", "story"})
        self.assertIn("lore", monster["value"])
        self.assertFalse(self.store.proposal(monster)[1])
        monster["value"]["profile"]["role"] = "守门"
        with self.assertRaisesRegex(ValueError, "资料字段无效"):
            self.store.proposal(monster)

    def test_character_and_job_can_be_renamed_independently(self):
        for module, key, field in (
            ("humans", "Humans/Knight/Bulwark", "name"),
            ("glossary", "JOBS/knight", "词条"),
        ):
            row = next(
                r
                for r in self.store.index()["records"]
                if (r["module"], r["key"]) == (module, key)
            )
            row["value"][field] += "武士"
            raw, changes, diff = self.store.proposal(row)
            target = people.NAMES if module == "humans" else people.GLOSSARY
            self.assertIn(target, diff)
            self.assertEqual(set(changes), {target})
            self.store.commit(raw, changes)
            with self.assertRaises(Conflict):
                self.store.proposal(row)

    def test_character_rename_write_failure_preserves_source(self):
        row = next(r for r in self.records if r["module"] == "monsters")
        row["value"]["name"] = "改名样本"
        raw, changes, _ = self.store.proposal(row)
        atomic = catalog.atomic

        def fail(path, content):
            if path == self.root / people.NAMES:
                raise OSError("name table write failed")
            atomic(path, content)

        with patch.object(catalog, "atomic", fail), self.assertRaises(OSError):
            self.store.commit(raw, changes)
        self.assertEqual(self.store.read(raw), raw)

    def test_page_names_are_shared_with_npc_venues(self):
        record = next(
            r for r in self.records if r["module"] == "glossary" and r["key"] == "PAGE_NAMES/pvp"
        )
        self.assertEqual(record["title"], "道场")
        index = self.store.index()
        self.assertEqual(index["people_schema"]["venues"]["dojo"], "道场")
        self.assertEqual(index["copy_terms"]["CAMP_VENUE_NAMES/dojo"], "道场")
        keys = {r["key"] for r in self.records if r["module"] == "glossary"}
        self.assertFalse({"PAGE_SHORT/pvp", "PAGE_FULL/pvp", "CAMP_VENUE_NAMES/dojo"} & keys)

    def test_copy_references_follow_glossary_and_preserve_parameters(self):
        row = next(
            r
            for r in self.records
            if r["key"] == '["data/copy/npc_dialogue.json", "rumor.wish"]'
        )
        row["value"]["text"] = "{neighbor}想用[[term:RESOURCES/gold]]买“{gift}”。"
        raw, changes, _ = self.store.proposal(row)
        self.store.commit(raw, changes)
        self.assertTrue(
            any(
                "npc_dialogue.json" in hit
                for hit in self.store.references("glossary", "RESOURCES/gold")
            )
        )
        record = next(
            r for r in self.store.index()["records"] if r["key"] == row["key"]
        )
        self.assertIn("金币", record["title"])
        for text in (
            "{gift}{neighbor}[[term:RESOURCES/typo]]",
            "{gift}{neighbor}[[term:RESOURCES/Gold",
        ):
            with self.assertRaises(ValueError):
                self.store.proposal({**record, "value": {"text": text}})

    def test_inline_icons_are_validated_without_changing_template_parameters(self):
        request = next(
            r
            for r in self.records
            if "rumor.wish" in r["key"] and r["module"] == "copy"
        )
        request["value"] = {
            "text": "{neighbor}想要“{gift}”，可用 [[icon:gold]] 购入。"
        }
        self.assertTrue(self.store.proposal(request)[1])
        request["value"]["text"] = "{neighbor}想要“{gift}”，用 [[icon:controls/search|查找]] 查看。"
        self.assertTrue(self.store.proposal(request)[1])
        for value in ("[[icon:not_a_resource]]", "[[icon:gold", "[[icon:../coin]]",
                      "[[icon:controls/not_an_icon|找不到]]", "[[icon:controls/search]]"):
            request["value"]["text"] = "{neighbor}{gift}" + value
            with self.assertRaises(ValueError):
                self.store.proposal(request)

    def test_recover_interrupted_session(self):
        raw, changes, _ = self.store.proposal(self.fresh())
        self.store.journal.write_text(
            json.dumps({f: [raw[f].decode(), v] for f, v in changes.items()})
        )
        (self.root / SHOP).write_bytes(changes[SHOP].encode("utf-8"))
        Catalog(self.root)
        self.assertEqual(raw, self.store.read(raw))


if __name__ == "__main__":
    unittest.main()
