# v28 standalone battle core

This module is published separately from the current game MVC/UI. Nothing in the game preloads it and the existing game entry scene is unchanged.

## Synchronous checkpoint

Runtime: `scripts/battle_core/point_circle/sim.gd`; configuration: sibling `config.gd`. Godot 4.7.2. This is the accepted v28 point-movement/circle-hurt core relocated without algorithm/rule changes. Existing navigation/geometry caches remain enabled; “unbuffered” means no lookahead playback queue, not disabling navigation caches.

```gdscript
const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Sim = preload("res://scripts/battle_core/point_circle/sim.gd")
var loaded = Config.load_file("res://tests/fixtures/point_circle/fixture_normal.json")
var sim = Sim.new()
var errors = sim.start(loaded.data.map, loaded.data.placements, loaded.data.classes, loaded.data.options)
# Check both loaded.errors and errors before advancing.
sim.step() # exactly 1/60 simulation second
var frame = {"snapshot": sim.snapshot(), "events": sim.drain_events()}
```

Each simulator instance and its Terrain/cache objects have one owner. `snapshot()` returns display data, not a resumable state save. `drain_events()` consumes events. Pause, speed, replay and wall-clock scheduling belong outside this synchronous core. Record a seed once; do not reseed every tick.

Point navigation, circular moving hurt shapes, static rectangular bosses, obstacles/fixed ranged deployment cells and every-tick retargeting retain v28 semantics. Walls block movement but not attacks/projectiles. This standalone red/blue core is not the old PvE wave/respawn orchestration; game/PvE integration is explicitly deferred.

## Checks

`godot --headless --path . --script tests/battle_core/test_point_circle.gd -- --out=.local/artifacts/v28_core_checks.json`

Self-contained JSON fixtures under `tests/fixtures/point_circle/`: normal, boss, 15x10 stress, hardest 8v12 and 7x10 6v10. Source hashes and relocated module hashes are recorded in BATTLE_CORE_V28_PROVENANCE.json. No dependency on ignored experiments/artifacts.

Snapshot tags: `core-v28-sync-20261024` (synchronous checkpoint); `core-v28-buffered-20261024` (background computation with bounded playback queue). See [buffered API](BATTLE_CORE_BUFFERING.md) and [acceptance](BATTLE_CORE_BUFFERING_ACCEPTANCE.md). The game entry scene remains unchanged.
