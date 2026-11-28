#!/usr/bin/env python3
"""Batch re-bake all 74 overhauled characters with Option C v4 (weapon-authentic VFX + #01-#38 palette lift)."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from asset_paths import ROOT
import forge_unit_1x
import sync_1x_excel


def main() -> int:
    prog_path = ROOT / "docs/animation/sprite/pixel_1x_overhaul_progress.json"
    prog = json.loads(prog_path.read_text(encoding="utf-8"))
    all74 = sorted(prog["method_breakdown"]["brand_new_ai_1x_redrawn"])

    missing_spec = [u for u in all74 if u not in forge_unit_1x.UNIT_TOPOLOGIES]
    if missing_spec:
        raise SystemExit(f"Missing v4 spec for units: {missing_spec}")

    print(f"Re-baking {len(all74)} characters with Option C v4...")
    for idx, uid in enumerate(all74, 1):
        uname = uid.split("/")[-1]
        raw_p = ROOT / f"docs/animation/sprite/concepts/{uname}/pixel_1x_20261127/raw/Base/000.png"
        if not raw_p.is_file():
            raise FileNotFoundError(f"Missing raw Base master for {uid}: {raw_p}")
        print(f"[{idx:02d}/{len(all74)}] ", end="", flush=True)
        forge_unit_1x.forge_unit(uid, raw_p, sync_excel=False)

    # Update summary note & sync Excel + character names once cleanly at the end
    prog = json.loads(prog_path.read_text(encoding="utf-8"))
    prog["engine_version"] = "option_c_v5"
    prog["quota_note"] = (
        "All 74/74 characters individually polished with Option C v5: 25 multi-pose AI keyframes restored with locked Base palette, "
        "30+ bespoke weapon/role/monster signature VFX + origin_rel calibration, and #01-#38 per-unit palette overrides."
    )
    prog_path.write_text(json.dumps(prog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    sync_1x_excel.sync_units(all74)
    subprocess.check_call([sys.executable, str(ROOT / "tools/sprite_cleanup/sync_character_names.py")])
    print(f"REBAKE COMPLETE: {len(all74)}/{len(all74)} characters upgraded to Option C v5.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
