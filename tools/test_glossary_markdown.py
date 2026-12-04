import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import glossary_markdown
from check_glossary import scan_markdown


class GlossaryMarkdownTests(unittest.TestCase):
    def test_stale_table_reports_first_wrong_line_and_can_be_refreshed(self):
        before = "# 术语\n\n<!-- glossary:pages:begin -->\n\n| 名称 |\n| --- |\n| 错字 |\n\n<!-- glossary:pages:end -->\n\n正文。\n"
        expected = before.replace("错字", "道场")
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            path = root / glossary_markdown.DOCUMENT
            path.parent.mkdir(parents=True)
            path.write_text(before, encoding="utf-8")
            with patch.object(glossary_markdown, "tables", return_value=[("pages", "| 名称 |\n| --- |\n| 道场 |")]):
                self.assertRegex(glossary_markdown.sync(root, {})[0], r"docs/development/glossary\.md:7: .*已过期")
                self.assertEqual(path.read_text(encoding="utf-8"), before)
                self.assertEqual(glossary_markdown.sync(root, {}, write=True), [])
                self.assertEqual(path.read_text(encoding="utf-8"), expected)
                self.assertEqual(glossary_markdown.sync(root, {}), [])

    def test_missing_generated_block_fails_in_write_mode(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            path = root / glossary_markdown.DOCUMENT
            path.parent.mkdir(parents=True)
            path.write_text("# 术语\n", encoding="utf-8")
            with patch.object(glossary_markdown, "tables", return_value=[("pages", "generated")]):
                self.assertRegex(glossary_markdown.sync(root, {}, write=True)[0], r"docs/development/glossary\.md:1: .*起止标记")

    def test_old_alias_and_unregistered_typo_report_file_and_line(self):
        prose = "\n".join((
            "# 操作说明",
            "打开演武道场。",
            "**道塲**<!-- term:PAGE_NAMES/pvp -->",
            "「道场」<!-- term:PAGE_NAMES/typo -->",
            "「道场」<!-- term:PAGE_NAMES/pvp -->",
            "~~~markdown",
            "旧称演武道场",
            "~~~",
            "打开演武道场。",
            "道场<!-- term:PAGE_NAMES/pvp -->",
        ))
        errors = scan_markdown(
            prose, "docs/guide.md", {"演武道场": "道场"}, {"PAGE_NAMES/pvp": "道场"}
        )
        self.assertEqual(len(errors), 5)
        for error, line in zip(errors, (2, 3, 4, 9, 10)):
            self.assertTrue(error.startswith(f"docs/guide.md:{line}:"), error)
        self.assertIn("请用「道场」", errors[0])
        self.assertIn("应为「道场」", errors[1])
        self.assertIn("未知术语 ID", errors[2])


if __name__ == "__main__":
    unittest.main()
