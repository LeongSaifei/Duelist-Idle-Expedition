#!/usr/bin/env python3
"""Unit tests for tools/check_docs_health.py and docs/doc_map.json."""
from __future__ import annotations

from pathlib import Path
import sys
import tempfile
import unittest

TOOLS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR))
import check_docs_health as cdh  # type: ignore


class DocsHealthTests(unittest.TestCase):
    def test_slugify_cjk_and_ascii(self) -> None:
        self.assertEqual(cdh.slugify_heading("## 一、设计哲学、材质与对比度"), "一设计哲学材质与对比度")
        self.assertEqual(cdh.slugify_heading("### 8. 三种功能物品（现行规则）"), "8-三种功能物品现行规则")
        self.assertEqual(cdh.slugify_heading("#### Tooltip 悬停提示"), "tooltip-悬停提示")

    def test_detects_broken_anchor_dead_path_and_orphan(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "docs").mkdir()
            (root / "scripts").mkdir()
            (root / "scripts/real.gd").write_text("extends Node\n", encoding="utf-8")
            (root / "docs/README.md").write_text(
                "<!-- doc-meta: kind=index status=active -->\n# Index\n[Guide](guide.md#good-section)\n",
                encoding="utf-8",
            )
            (root / "docs/guide.md").write_text(
                "<!-- doc-meta: kind=spec status=active -->\n# Guide\n## Good Section\n"
                "Valid: `scripts/real.gd`, Broken: `scripts/missing.gd`, Bad anchor: [x](guide.md#missing-anchor)\n",
                encoding="utf-8",
            )
            (root / "docs/orphan.md").write_text(
                "<!-- doc-meta: kind=spec status=active -->\n# Orphan\n",
                encoding="utf-8",
            )
            errors, _ = cdh.check_docs(root, check_generated=False)
            joined = "\n".join(errors)
            self.assertIn("scripts/missing.gd", joined)
            self.assertIn("missing-anchor", joined)
            self.assertIn("orphan.md", joined)

    def test_historical_doc_exempts_dead_code_path(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "docs").mkdir()
            (root / "docs/README.md").write_text(
                "<!-- doc-meta: kind=index status=active -->\n# Index\n[Old](old.md)\n",
                encoding="utf-8",
            )
            (root / "docs/old.md").write_text(
                "<!-- doc-meta: kind=changelog status=historical -->\n# Old\nDeleted `scripts/retired_old.gd`.\n",
                encoding="utf-8",
            )
            errors, _ = cdh.check_docs(root, check_generated=False)
            self.assertEqual(errors, [])

    def test_detects_legacy_lv_dot_in_active_prose(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "docs").mkdir()
            (root / "docs/README.md").write_text(
                "<!-- doc-meta: kind=index status=active -->\n# Index\n[Spec](spec.md)\n",
                encoding="utf-8",
            )
            (root / "docs/spec.md").write_text(
                "<!-- doc-meta: kind=spec status=active -->\n# Spec\nForbidden example `Lv.1` ok, prose Lv.5 bad.\n",
                encoding="utf-8",
            )
            errors, _ = cdh.check_docs(root, check_generated=False)
            self.assertEqual(len(errors), 1)
            self.assertIn("Lv.5", errors[0])

    def test_compute_impacted_docs_from_real_map(self) -> None:
        impacted = cdh.compute_impacted_docs(["scripts/services/audio_service.gd", "data/forge_workshop.json"])
        self.assertIn("docs/development/audio.md", impacted)
        self.assertIn("docs/UI/motion.md", impacted)
        self.assertIn("docs/UI/forge-workshop.md", impacted)


if __name__ == "__main__":
    unittest.main()
