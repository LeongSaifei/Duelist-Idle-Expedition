#!/usr/bin/env python3
"""Unit tests for tools/build_release_manifest.py."""
from __future__ import annotations

import json
from pathlib import Path
import tempfile
import unittest

import build_release_manifest as brm


class BuildReleaseManifestTests(unittest.TestCase):
    def test_normalize_version(self) -> None:
        self.assertEqual(brm.normalize_version("v0.1.0"), ("v0.1.0", "0.1.0", "0.1.0.0"))
        self.assertEqual(brm.normalize_version("0.2.3"), ("v0.2.3", "0.2.3", "0.2.3.0"))
        self.assertEqual(brm.normalize_version("v1.0.0-beta.1"), ("v1.0.0-beta.1", "1.0.0", "1.0.0.0"))
        with self.assertRaises(ValueError):
            brm.normalize_version("not-a-tag")

    def test_sync_version_files(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "project.godot").write_text(
                '[application]\nconfig/version="0.1.0"\n',
                encoding="utf-8",
            )
            (root / "export_presets.cfg").write_text(
                '[preset.0.options]\n'
                'application/file_version="0.1.0.0"\n'
                'application/product_version="0.1.0.0"\n'
                '[preset.1.options]\n'
                'application/short_version="0.1.0"\n'
                'application/version="0.1.0"\n',
                encoding="utf-8",
            )
            tag, semver, win4 = brm.sync_version_files("v0.3.2", root=root)
            self.assertEqual((tag, semver, win4), ("v0.3.2", "0.3.2", "0.3.2.0"))
            self.assertIn('config/version="0.3.2"', (root / "project.godot").read_text(encoding="utf-8"))
            presets = (root / "export_presets.cfg").read_text(encoding="utf-8")
            self.assertIn('application/file_version="0.3.2.0"', presets)
            self.assertIn('application/product_version="0.3.2.0"', presets)
            self.assertIn('application/short_version="0.3.2"', presets)
            self.assertIn('application/version="0.3.2"', presets)

    def test_build_manifest(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            win = root / "ExpeditionGuild-v0.2.0-windows-x86_64.zip"
            mac = root / "ExpeditionGuild-v0.2.0-macos-universal.zip"
            win.write_bytes(b"win-binary")
            mac.write_bytes(b"mac-binary")
            out_dir = root / "out"
            manifest = brm.build_manifest(
                tag_or_version="v0.2.0",
                repo="LeongSaifei/Duelist-Idle-Expedition",
                download_page_url="https://leongsaifei.github.io/Duelist-Idle-Expedition",
                windows_zip=win,
                macos_zip=mac,
                notes="First release",
                output_dir=out_dir,
            )
            self.assertEqual(manifest["tag"], "v0.2.0")
            self.assertEqual(manifest["version"], "0.2.0")
            self.assertEqual(manifest["download_page_url"], "https://leongsaifei.github.io/Duelist-Idle-Expedition/")
            self.assertIn("windows", manifest["platforms"])
            self.assertIn("macos", manifest["platforms"])
            self.assertEqual(manifest["platforms"]["windows"]["size_bytes"], len(b"win-binary"))
            loaded = json.loads((out_dir / "latest.json").read_text(encoding="utf-8"))
            self.assertEqual(loaded["tag"], "v0.2.0")
            sums = (out_dir / "SHA256SUMS.txt").read_text(encoding="utf-8")
            self.assertIn(win.name, sums)
            self.assertIn(mac.name, sums)

            self_hosted = brm.build_manifest(
                tag_or_version="v0.2.0",
                repo="LeongSaifei/Duelist-Idle-Expedition",
                download_page_url="https://62.234.96.76/download/",
                download_base_url="https://62.234.96.76/download/releases/v0.2.0",
                release_url="https://62.234.96.76/download/",
                windows_zip=win,
                macos_zip=mac,
                notes="Self-hosted release",
                output_dir=out_dir / "server",
            )
            self.assertEqual(
                self_hosted["platforms"]["windows"]["url"],
                "https://62.234.96.76/download/releases/v0.2.0/ExpeditionGuild-v0.2.0-windows-x86_64.zip",
            )
            self.assertEqual(self_hosted["release_url"], "https://62.234.96.76/download/")


if __name__ == "__main__":
    unittest.main()
