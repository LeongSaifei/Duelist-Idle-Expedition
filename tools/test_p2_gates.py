"""Unit tests for export budget and content pipeline QA gates."""
import sys
from pathlib import Path
import unittest

import check_content_pipeline
import check_export_budget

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


if __name__ == "__main__":
    unittest.main()
