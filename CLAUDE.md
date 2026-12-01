# CLAUDE.md — Expedition Guild Agent Entrypoint

Read [AGENTS.md](AGENTS.md) first before modifying any file. `AGENTS.md` is the single source of truth for all gameplay, UI, copy, asset, and architecture rules in this repository.

## Non-Negotiable Machine-Enforced Red Lines
1. **Zero Autoloads**: never add entries under `[autoload]` in `project.godot`; access services via `AppServices.of(self)`.
2. **Never tamper with gates or raise ratchets**: do not loosen `tools/check_*.py`, `tools/run_qa.py`, or raise ceilings in `tools/standards_ratchet.json` to silence a failure. Fix the regression instead.
3. **Every new `.gd` under `scripts/` must have its `.gd.uid`**: run `Godot --headless --path . --import` before committing.
4. **Never write player-facing text directly to `.text`**: use `UI.set_copy()`, `Glossary`, `CopyFormat`, and `data/copy/*.json`. If new Chinese glyphs are introduced, rebuild runtime font subsets with `python3 tools/fonts/subset_runtime_fonts.py --apply-runtime`.
5. **Isolated verification before delivery**: always run `python3 tools/run_qa.py` (never touch real player saves) and report the generated `receipt.md` summary for the current `HEAD`.

## One-Time Local Hook Setup
```bash
python3 tools/install_hooks.py
```
