"""Print the board and art selected by each official expedition stage."""
import json
from pathlib import Path

STAGES = Path(__file__).resolve().parents[1] / "data" / "expedition" / "stages"


def main():
    print("| 关卡 ID | 布局 | 美术方案 | 光照覆盖 |")
    print("| --- | --- | --- | --- |")
    for path in sorted(STAGES.glob("stage_*.json")):
        stage = json.loads(path.read_text(encoding="utf-8"))
        art = stage["art"]
        profile = art.get("effects", {}).get("profile", "沿用方案")
        print(f'| {stage["id"]} | {stage["board"]} | {art["theme"]} | {profile} |')


if __name__ == "__main__":
    main()
