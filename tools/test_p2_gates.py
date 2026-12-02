"""Unit tests for export budget and content pipeline QA gates."""
import sys
from pathlib import Path
import unittest

import check_content_pipeline
import check_engineering_standards
import check_export_budget
import check_ratchet_monotonic

sys.path.insert(0, str(Path(__file__).resolve().parent / "fonts"))
import subset_runtime_fonts


class ExportBudgetTests(unittest.TestCase):
    def test_parse_presets_reads_windows_and_macos(self):
        text = check_export_budget.EXPORT_PRESETS.read_text(encoding="utf-8")
        presets = check_export_budget._parse_presets(text)
        names = [p.get("name") for p in presets]
        self.assertIn("Windows Desktop", names)
        self.assertIn("macOS", names)

    def test_repo_passes_export_budget(self):
        self.assertEqual(check_export_budget.main(), 0)

    def test_font_subset_harvester_covers_repo_and_gb2312(self):
        harvest = subset_runtime_fonts.harvest_repo_chars()
        self.assertGreater(harvest["files_scanned"], 400)
        self.assertGreater(harvest["repo_unique_chars"], 2000)
        self.assertGreater(harvest["total_subset_chars"], 4500)
        self.assertIn("远", harvest["chars"])
        self.assertIn("征", harvest["chars"])


class ContentPipelineTests(unittest.TestCase):
    def test_markup_token_validator_accepts_valid_tokens(self):
        self.assertEqual(check_content_pipeline.check_markup_tokens("消耗 [[icon:gold]]100，达到 [[level:5]] 解锁 [[term:page/camp]]"), [])

    def test_markup_token_validator_rejects_broken_tokens(self):
        self.assertTrue(check_content_pipeline.check_markup_tokens("损坏的 [[term:page/camp"))
        self.assertTrue(check_content_pipeline.check_markup_tokens("多余的 ]] 括号"))
        self.assertTrue(check_content_pipeline.check_markup_tokens("未知 [[bogus:123]] 标记"))

    def test_bond_leak_regex_catches_raw_deltas_but_allows_prose(self):
        self.assertIsNotNone(check_content_pipeline.BOND_LEAK_RE.search("完成对话后情谊+15"))
        self.assertIsNotNone(check_content_pipeline.BOND_LEAK_RE.search("好感度+10"))
        self.assertIsNone(check_content_pipeline.BOND_LEAK_RE.search("彼此情谊更深了一分"))

    def test_repo_passes_content_pipeline(self):
        errors, stats = check_content_pipeline.validate_repo()
        self.assertEqual(errors, [])
        self.assertEqual(stats["npcs"], 36)
        self.assertEqual(stats["stages"], 50)
        self.assertGreaterEqual(stats["forage_entries"], 30)
        self.assertGreaterEqual(stats["drop_enemies"], 45)


class GovernanceGateTests(unittest.TestCase):
    def _sample_ratchet(self) -> dict:
        return {
            "max_large_script_count": 0,
            "large_scripts_max_lines": {},
            "core_hubs_max_lines": {"scripts/models/game_model.gd": 610},
            "views_stylebox_flat_new_max": 4,
            "views_bare_create_tween_max": 1,
            "views_model_preload_max": 36,
            "views_deep_node_path_max": 51,
            "views_theme_override_max": 1925,
            "views_hardcoded_cjk_max": 75,
        }

    def test_ratchet_monotonic_allows_equal_or_tighter(self):
        base = self._sample_ratchet()
        tighter = dict(base, views_model_preload_max=30, views_deep_node_path_max=40, views_hardcoded_cjk_max=60)
        self.assertEqual(check_ratchet_monotonic.compare_ratchets(base, base), [])
        self.assertEqual(check_ratchet_monotonic.compare_ratchets(base, tighter), [])

    def test_ratchet_monotonic_blocks_any_cap_increase_or_removal(self):
        base = self._sample_ratchet()
        looser = dict(base, views_model_preload_max=37)
        self.assertTrue(check_ratchet_monotonic.compare_ratchets(base, looser))

        looser_cjk = dict(base, views_hardcoded_cjk_max=76)
        self.assertTrue(check_ratchet_monotonic.compare_ratchets(base, looser_cjk))

        looser_hub = dict(base, core_hubs_max_lines={"scripts/models/game_model.gd": 615})
        self.assertTrue(check_ratchet_monotonic.compare_ratchets(base, looser_hub))

        new_oversized = dict(base, large_scripts_max_lines={"scripts/views/foo.gd": 2050})
        self.assertTrue(check_ratchet_monotonic.compare_ratchets(base, new_oversized))

        removed_key = dict(base)
        del removed_key["views_theme_override_max"]
        self.assertTrue(check_ratchet_monotonic.compare_ratchets(base, removed_key))

    def test_repo_passes_14_engineering_red_lines(self):
        self.assertEqual(check_engineering_standards.check_hard_red_lines(), [])
        self.assertEqual(
            check_engineering_standards._extract_gd_string_literals('var s := "hello" # 中文注释'),
            ["hello"],
        )
        self.assertEqual(
            check_engineering_standards._extract_gd_string_literals('var s := "硬编码文案" # comment'),
            ["硬编码文案"],
        )

    def test_coding_style_red_line_19_accepts_valid_and_rejects_bad_names(self):
        good = (
            "## Valid script\n"
            "class_name GoodService\n"
            "extends RefCounted\n"
            "signal state_changed(rev: int)\n"
            "func do_work() -> void:\n\tpass\n"
            "func _helper_step() -> void:\n\tpass\n"
        )
        self.assertEqual(
            check_engineering_standards.check_coding_style_text("scripts/services/good_service.gd", good),
            [],
        )
        bad = (
            "## Bad script\n"
            "class_name bad_service\n"
            "extends RefCounted\n"
            "signal StateChanged()\n"
            "func DoWork() -> void:\n\tpass\n"
        )
        errs = check_engineering_standards.check_coding_style_text("scripts/services/BadFile.gd", bad)
        joined = "\n".join(errs)
        self.assertEqual(len(errs), 4)
        self.assertIn("BadFile", joined)
        self.assertIn("bad_service", joined)
        self.assertIn("StateChanged", joined)
        self.assertIn("DoWork", joined)

    def test_icon_direct_load_guard_enforces_ui_icons_ssot(self):
        # Ordinary view loading a single icon or generated index directly is blocked
        self.assertIsNotNone(
            check_engineering_standards.check_icon_load_line(
                "scripts/views/shop_bag/bag_page.gd",
                12,
                'const GOLD := preload("res://assets/icons/resources/gold.png")',
            )
        )
        self.assertIsNotNone(
            check_engineering_standards.check_icon_load_line(
                "scripts/views/shop_bag/bag_page.gd",
                13,
                'const IDX := preload("res://assets/icons/_generated/index.gd")',
            )
        )
        # Shared icons subsystem and explicit _generated/ consumers are allowed
        self.assertIsNone(
            check_engineering_standards.check_icon_load_line(
                "scripts/views/shared/icons/ui_icons.gd",
                10,
                'const Index = preload("res://assets/icons/_generated/index.gd")',
            )
        )
        self.assertIsNone(
            check_engineering_standards.check_icon_load_line(
                "scripts/views/codex/achievement_badge.gd",
                43,
                'const ARTWORK := preload("res://assets/icons/_generated/index.gd").BADGES',
            )
        )
        # Even whitelisted consumers cannot load raw non-_generated icon files directly
        self.assertIsNotNone(
            check_engineering_standards.check_icon_load_line(
                "scripts/views/codex/achievement_badge.gd",
                44,
                'const RAW := preload("res://assets/icons/badges/foo.png")',
            )
        )

    def test_codex_hooks_config_and_anti_bypass_guard(self):
        import json
        root = Path(__file__).resolve().parents[1]
        hooks_cfg = json.loads((root / ".codex" / "hooks.json").read_text(encoding="utf-8"))
        for event in ("SessionStart", "PreToolUse", "Stop"):
            self.assertIn(event, hooks_cfg["hooks"])
        sys.path.insert(0, str(root / ".codex" / "hooks"))
        import codex_guard
        self.assertIsNotNone(codex_guard.check_shell_command("git commit --no-verify -m 'skip'"))
        self.assertIsNotNone(codex_guard.check_shell_command("git commit -nm 'skip'"))
        self.assertIsNotNone(codex_guard.check_shell_command("python3 tools/check_engineering_standards.py --update-ratchet --allow-increase"))
        self.assertIsNotNone(codex_guard.check_shell_command("echo '{}' > tools/standards_ratchet.json"))
        self.assertIsNone(codex_guard.check_shell_command("git commit -m 'normal commit'"))
        self.assertIsNone(codex_guard.check_shell_command("python3 tools/run_qa.py"))

        # Verify shared SessionStart guidance advertises llms.txt, doc_context.py, and skills
        msg = codex_guard.build_session_start_message()
        self.assertIn("llms.txt", msg)
        self.assertIn("tools/doc_context.py", msg)
        self.assertIn("add-gameplay-action", msg)

        # Verify Antigravity workspace hooks (.agents/hooks.json) and JSON protocol compatibility
        agy_hooks = json.loads((root / ".agents" / "hooks.json").read_text(encoding="utf-8"))
        self.assertIn("expedition-guild-guardrails", agy_hooks)
        spec = agy_hooks["expedition-guild-guardrails"]
        self.assertIn("SessionStart", spec)
        self.assertIn("Stop", spec)
        self.assertEqual(
            codex_guard._extract_command({"toolCall": {"name": "run_command", "args": {"CommandLine": "git commit -n -m x"}}}),
            "git commit -n -m x",
        )

    def test_claude_settings_hooks_and_commit_msg_validator(self):
        import json
        import check_commit_msg
        root = Path(__file__).resolve().parents[1]
        claude_cfg = json.loads((root / ".claude" / "settings.json").read_text(encoding="utf-8"))
        for event in ("SessionStart", "PreToolUse", "Stop"):
            self.assertIn(event, claude_cfg["hooks"])
        self.assertEqual(check_commit_msg.validate_message("feat(qa): 新增提交校验\n"), [])
        self.assertEqual(check_commit_msg.validate_message("Merge branch 'codex/fix-issues-25-29'\n"), [])
        self.assertTrue(check_commit_msg.validate_message("WIP temp commit\n"))
        self.assertTrue(check_commit_msg.validate_message("random unstructured title\n"))
        self.assertTrue(check_commit_msg.validate_message("feat: oops\n<<<<<<< HEAD\n"))


if __name__ == "__main__":
    unittest.main()
