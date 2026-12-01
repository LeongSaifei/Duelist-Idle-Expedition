extends SceneTree
## Regression suite for Combat Presentation 3.0:
## - Module A: Ukiyo-e tapered Calligraphy Slash Ribbons, curved projectile history trails & ground shadows,
##             additive CombatBloom child layer, water ripples & dry ground air-blast gusts
## - Module B: Boss Danger Glint telegraph & dedup, actor.gdshader ink-ash dissolve / low_hp_pulse / status_tint,
##             0.85s elemental residual motes, element-colored damage popups, guard "挡"/"反"/"御" pixel seals
## - Module C: finisher_zing / danger_glint / dissolve_ash PCM cues, 5-step stereo panning (-2..+2),
##             180ms Impact Mix Ducking, reduced-motion & zero light-slot invariants.

const Battle := preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const VfxDepth := preload("res://scripts/views/expedition/battle/expedition_vfx_depth.gd")
const BattleSfx := preload("res://scripts/views/expedition/battle/battle_sfx.gd")
const UiAudio := preload("res://scripts/views/shared/audio/ui_audio.gd")
const Examples := preload("res://scripts/battle_art/board_art_examples.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)


func run() -> void:
	_test_audio_cues_panning_and_ducking()

	var battle := Battle.new()
	root.add_child(battle)
	battle.size = Vector2(1120, 700)
	var map: Dictionary = Examples.expedition_map("pass").map

	_test_bloom_layer_slash_ribbons_and_caps(battle, map)
	battle.clear()
	_test_projectile_history_and_ground_shadows(battle, map)
	battle.clear()
	_test_water_ripples_air_gusts_and_guard_seals(battle, map)
	battle.clear()
	_test_danger_glint_status_lowhp_and_ink_ash_dissolve(battle, map)
	battle.clear()
	_test_reduced_motion_and_invariants(battle, map)
	battle.clear()

	battle.queue_free()
	await process_frame
	print("COMBAT_VFX_3_0_RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _pcm_metrics(wav: AudioStreamWAV) -> Dictionary:
	if wav == null or wav.data.size() < 4:
		return {"samples": 0, "peak": 0.0, "rms": 0.0}
	var raw: PackedByteArray = wav.data
	var n := raw.size() / 2
	var peak := 0.0
	var sq := 0.0
	for i in n:
		var s := int(raw[i * 2]) | (int(raw[i * 2 + 1]) << 8)
		if s >= 32768:
			s -= 65536
		var v := absf(float(s) / 32768.0)
		if v > peak:
			peak = v
		sq += v * v
	return {"samples": n, "peak": peak, "rms": sqrt(sq / maxf(1.0, float(n)))}


func _stereo_channel_rms(wav: AudioStreamWAV) -> Vector2:
	var raw: PackedByteArray = wav.data
	var frames := raw.size() / 4
	var lsq := 0.0
	var rsq := 0.0
	for i in frames:
		var l := raw.decode_s16(i * 4) / 32768.0
		var r := raw.decode_s16(i * 4 + 2) / 32768.0
		lsq += l * l
		rsq += r * r
	return Vector2(sqrt(lsq / maxf(1.0, float(frames))), sqrt(rsq / maxf(1.0, float(frames))))


func _test_audio_cues_panning_and_ducking() -> void:
	for kind: String in ["finisher_zing", "danger_glint", "dissolve_ash"]:
		check(UiAudio.KNOWN_KINDS.has(kind), "UiAudio.KNOWN_KINDS registers %s" % kind)
		check(UiAudio.KIND_COOLDOWN_MS.has(kind), "UiAudio.KIND_COOLDOWN_MS registers %s" % kind)
		check(BattleSfx.is_battle_cue(kind), "BattleSfx.is_battle_cue recognizes %s" % kind)
	var cues := {
		"finisher_zing": UiAudio._build_finisher_zing(),
		"danger_glint": UiAudio._build_danger_glint(),
		"dissolve_ash": UiAudio._build_dissolve_ash(),
	}
	for name: String in cues.keys():
		var m := _pcm_metrics(cues[name])
		check(int(m.samples) > 1500, "%s PCM has substantial length (%d samples)" % [name, int(m.samples)])
		check(float(m.rms) > 0.025, "%s PCM is audible (rms=%.4f)" % [name, float(m.rms)])
		check(float(m.peak) <= 0.985, "%s PCM has zero clipping (peak=%.4f)" % [name, float(m.peak)])

	# 5-step stereo panning verification (-2, -1, 0, +1, +2)
	var mono := UiAudio._build_finisher_zing()
	var pan_far_l := BattleSfx.side_sample(mono, -2)
	var pan_near_l := BattleSfx.side_sample(mono, -1)
	var pan_center := BattleSfx.side_sample(mono, 0)
	var pan_near_r := BattleSfx.side_sample(mono, 1)
	var pan_far_r := BattleSfx.side_sample(mono, 2)
	check(not pan_center.stereo, "side=0 keeps mono centered sample")
	check(pan_far_l.stereo and pan_near_l.stereo and pan_near_r.stereo and pan_far_r.stereo, "non-zero 5-step pans return stereo WAVs")
	var rms_fl := _stereo_channel_rms(pan_far_l)
	var rms_nl := _stereo_channel_rms(pan_near_l)
	var rms_nr := _stereo_channel_rms(pan_near_r)
	var rms_fr := _stereo_channel_rms(pan_far_r)
	check(rms_fl.y / rms_fl.x < rms_nl.y / rms_nl.x and rms_nl.y / rms_nl.x < 0.85,
		"Left panning graduates smoothly (-2 more left than -1)")
	check(rms_fr.x / rms_fr.y < rms_nr.x / rms_nr.y and rms_nr.x / rms_nr.y < 0.85,
		"Right panning graduates smoothly (+2 more right than +1)")

	# Impact mix ducking window activation
	var audio := UiAudio.new()
	root.add_child(audio)
	var before_duck := audio._impact_duck_until
	audio.play("finisher_zing", -16.0, AudioService.BUS_SFX, 0)
	check(audio._impact_duck_until > before_duck, "finisher_zing arms 180ms Impact Mix Ducking window")
	audio.queue_free()


func _unit(id: String, visual: String, team: String, pos: Vector2, hp: float = 220.0, boss: bool = false, extra: Dictionary = {}) -> Dictionary:
	var d := {
		"id": id,
		"name": id,
		"visual": visual,
		"team": team,
		"position": pos,
		"facing": Vector2.RIGHT if team == "red" else Vector2.LEFT,
		"hp": hp,
		"max_hp": 220.0,
		"phase": "idle",
		"boss": boss,
		"radius": 0.48 if boss else 0.32,
	}
	for k in extra.keys():
		d[k] = extra[k]
	return d


func _snap(map: Dictionary, units: Array, hits: Array, projectiles: Array = [], wave: int = 1, popups: Array = []) -> Dictionary:
	return {
		"map": map,
		"stage_id": "vfx3_qa",
		"wave": wave,
		"phase": "combat",
		"paused": false,
		"finished": false,
		"units": units,
		"hits": hits,
		"projectiles": projectiles,
		"damage_popups": popups,
		"swings": {},
		"swing_ticks": {},
		"settlement": {},
	}


func _test_bloom_layer_slash_ribbons_and_caps(battle: Battle, map: Dictionary) -> void:
	check(is_instance_valid(battle._bloom) and battle._bloom.get_parent() == battle._overlay,
		"CombatBloom is a direct child of CombatOverlay (preserves layer order & shake/zoom lockstep)")
	check(battle._bloom.material is CanvasItemMaterial and (battle._bloom.material as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_ADD,
		"CombatBloom uses CanvasItemMaterial BLEND_MODE_ADD")
	check(battle._foreground.get_index() > battle._actors.get_index() and battle._foreground.get_index() < battle._overlay.get_index(),
		"Layer hierarchy invariant intact")

	var u1 := _unit("hero", "Humans/Samurai/SwordSaint", "red", Vector2(4.5, 4.0))
	var u2 := _unit("foe", "Monsters/Undead/DreadKnight", "blue", Vector2(5.6, 4.0))
	battle.set_snapshot(_snap(map, [u1, u2], [], [], 1))

	# Two alternating melee swings produce ribbons with opposite sweep directions
	var hits1 := [{"serial": 1, "source_id": "hero", "source_visual": "Humans/Samurai/SwordSaint", "target_id": "foe", "position": Vector2(5.6, 4.0), "life": 0.25, "heavy": false, "kind": "melee", "release_index": 1}]
	var hits2 := [{"serial": 2, "source_id": "hero", "source_visual": "Humans/Samurai/SwordSaint", "target_id": "foe", "position": Vector2(5.6, 4.0), "life": 0.25, "heavy": true, "kind": "melee", "release_index": 2}]
	battle.set_snapshot(_snap(map, [u1, u2], hits1, [], 1))
	battle.set_snapshot(_snap(map, [u1, u2], hits2, [], 1))
	check(battle._vfx_depth.slash_ribbons.size() == 2, "Two melee hits spawn 2 Calligraphy Slash Ribbons (got %d)" % battle._vfx_depth.slash_ribbons.size())
	if battle._vfx_depth.slash_ribbons.size() == 2:
		var s0 := float(battle._vfx_depth.slash_ribbons[0].arc_span)
		var s1 := float(battle._vfx_depth.slash_ribbons[1].arc_span)
		check(signf(s0) != signf(s1), "Alternating combo strikes flip slash ribbon sweep direction (%.2f vs %.2f)" % [s0, s1])

	# Stress-test ribbon cap
	for i in 22:
		battle._vfx_depth.spawn_slash_ribbon(battle, Vector2(5.0, 4.0), Vector2.RIGHT, Vector2.RIGHT, "blade", Color.WHITE, false, false, i)
	check(battle._vfx_depth.slash_ribbons.size() <= VfxDepth.MAX_RIBBONS, "Slash ribbon cap <= %d" % VfxDepth.MAX_RIBBONS)


func _test_projectile_history_and_ground_shadows(battle: Battle, map: Dictionary) -> void:
	var pyro := _unit("pyro", "Humans/Warlock/Pyromancer", "red", Vector2(2.5, 4.0))
	var foe := _unit("foe", "Monsters/Undead/BoneReaper", "blue", Vector2(7.5, 4.0))
	var proj := {
		"id": "p1",
		"kind": "fireball",
		"source_id": "pyro",
		"source_visual": "Humans/Warlock/Pyromancer",
		"target_id": "foe",
		"launch_position": Vector2(2.5, 4.0),
		"destination": Vector2(7.5, 4.0),
		"position": Vector2(3.0, 4.0),
		"release_index": 1,
	}
	battle.set_snapshot(_snap(map, [pyro, foe], [], [proj], 1))
	for step in range(1, 7):
		var p := proj.duplicate()
		p["position"] = Vector2(3.0 + float(step) * 0.65, 4.0)
		battle.set_snapshot(_snap(map, [pyro, foe], [], [p], 1))
		battle._process(0.025)
	check(battle._combat_light.shots.size() == 1, "Projectile shot pose active")
	if not battle._combat_light.shots.is_empty():
		var shot: Dictionary = battle._combat_light.shots[0]
		var hist: Array = shot.get("history", [])
		check(hist.size() >= 3 and hist.size() <= 6, "Curved projectile history samples 3..6 world points (got %d)" % hist.size())
		check(shot.has("ground_world") and float(shot.get("height", 0.0)) > 0.05, "Airborne projectile carries ground_world and lift height for 2.5D ground shadow")


func _test_water_ripples_air_gusts_and_guard_seals(battle: Battle, map: Dictionary) -> void:
	var iron := _unit("iron", "Humans/Monk/IronFist", "red", Vector2(4.0, 3.5))
	var guard := _unit("guard", "Humans/Knight/Guardian", "red", Vector2(4.0, 5.0))
	var crab := _unit("crab", "Monsters/Abyssal/CrabBrute", "blue", Vector2(7.0, 3.5))
	var foe := _unit("foe", "Monsters/Undead/BoneReaper", "blue", Vector2(7.0, 5.0))
	battle.set_snapshot(_snap(map, [iron, guard, crab, foe], [], [], 1))

	# Force tile (7, 5) to water and tile (4, 3) to dry dust
	battle._impact_surfaces[Vector2i(7, 5)] = "water"
	battle._impact_surfaces[Vector2i(4, 3)] = "dust"

	var hits := [
		{"serial": 11, "source_id": "foe", "source_visual": "Monsters/Undead/BoneReaper", "target_id": "iron", "position": Vector2(4.0, 3.5), "life": 0.25, "heavy": false, "kind": "melee"},
		{"serial": 12, "source_id": "foe", "source_visual": "Monsters/Undead/BoneReaper", "target_id": "guard", "position": Vector2(4.0, 5.0), "life": 0.25, "heavy": false, "kind": "melee"},
		{"serial": 13, "source_id": "iron", "source_visual": "Humans/Monk/IronFist", "target_id": "crab", "position": Vector2(7.0, 3.5), "life": 0.25, "heavy": false, "kind": "melee"},
		{"serial": 14, "source_id": "guard", "source_visual": "Humans/Knight/Guardian", "target_id": "foe", "position": Vector2(7.2, 5.2), "life": 0.25, "heavy": true, "kind": "melee"},
	]
	battle.set_snapshot(_snap(map, [iron, guard, crab, foe], hits, [], 1))
	var glyphs: Array[String] = []
	for s: Dictionary in battle._vfx_depth.guard_seals:
		glyphs.append(String(s.glyph))
	check(glyphs.has("反"), "IronFist parry spawns '反' seal (got %s)" % str(glyphs))
	check(glyphs.has("挡"), "Guardian block spawns '挡' seal (got %s)" % str(glyphs))
	check(glyphs.has("御"), "CrabBrute shell_guard spawns '御' seal (got %s)" % str(glyphs))
	check(battle._vfx_depth.water_ripples.size() >= 1, "Hit on water tile spawns expanding pixel water ripple")

	# Heavy dry hit spawns ground air-blast gusts
	battle._vfx_depth.register_hit(battle, "", Vector2(4.2, 3.2), Vector2.RIGHT, "blade", Color.WHITE, true, false, "")
	check(battle._vfx_depth.air_gusts.size() >= 4, "Heavy dry hit spawns ground air-blast gusts (got %d)" % battle._vfx_depth.air_gusts.size())


func _test_danger_glint_status_lowhp_and_ink_ash_dissolve(battle: Battle, map: Dictionary) -> void:
	var heard: Array[String] = []
	battle.sfx_requested.connect(func(kind: String, _db: float, _side: int): heard.append(kind))

	var pyro := _unit("pyro", "Humans/Warlock/Pyromancer", "red", Vector2(3.0, 4.0), 40.0, false) # 40/220 = 18% -> low HP!
	var boss := _unit("boss", "Monsters/Inferno/PitLord", "blue", Vector2(6.5, 4.0), 220.0, true, {"windup_progress": 0.40})
	battle.set_snapshot(_snap(map, [pyro, boss], [], [], 1))
	heard.clear()

	# Boss crosses windup_progress >= 0.58 -> emits danger_glint ONCE (deduplicated)
	boss["windup_progress"] = 0.68
	battle.set_snapshot(_snap(map, [pyro, boss], [], [], 1))
	boss["windup_progress"] = 0.85
	battle.set_snapshot(_snap(map, [pyro, boss], [], [], 1))
	check(heard.count("danger_glint") == 1, "Boss windup >= 0.58 fires danger_glint exactly once (heard=%s)" % str(heard))

	# Low-HP shader pulse active on pyro (18% HP), zero on boss (100% HP)
	battle._apply_tint()
	var pyro_mat := (battle._sprites["pyro"] as AnimatedSprite2D).material as ShaderMaterial
	var boss_mat := (battle._sprites["boss"] as AnimatedSprite2D).material as ShaderMaterial
	check(float(pyro_mat.get_shader_parameter("low_hp_pulse")) > 0.25, "Low-HP unit (<=22%) activates low_hp_pulse uniform")
	check(is_zero_approx(float(boss_mat.get_shader_parameter("low_hp_pulse"))), "Full-HP unit keeps low_hp_pulse == 0")

	# Fire hit creates elemental residual state + status_tint + element-colored damage popup
	var fire_hit := [{"serial": 20, "source_id": "pyro", "source_visual": "Humans/Warlock/Pyromancer", "target_id": "boss", "position": Vector2(6.5, 4.0), "life": 0.25, "heavy": true, "kind": "ranged", "release_index": 1}]
	var popup := [{"serial": 20, "target_id": "boss", "amount": 60.0, "kind": "ranged", "lethal": false, "position": Vector2(6.5, 4.0)}]
	battle.set_snapshot(_snap(map, [pyro, boss], fire_hit, [], 1, popup))
	check(battle._vfx_depth.status_residuals.has("boss"), "Elemental hit registers 0.85s status residual")
	battle._apply_tint()
	var st_tint: Color = boss_mat.get_shader_parameter("status_tint")
	check(st_tint.a > 0.20 and st_tint.r > 0.80, "Fire residual writes warm status_tint to actor.gdshader (got %s)" % str(st_tint))
	check(not battle._popups.is_empty() and String(battle._popups[-1].get("material", "")) == "fire", "Damage popup inherits elemental material tag")

	# Boss kill triggers finisher_zing, and entering _fade drives ink-ash pixel dissolve + dissolve_ash audio
	heard.clear()
	var dead_boss := boss.duplicate()
	dead_boss["hp"] = 0.0
	dead_boss["phase"] = "dead"
	dead_boss.erase("windup_progress")
	battle.set_snapshot(_snap(map, [pyro, dead_boss], [], [], 1))
	check(heard.has("finisher_zing"), "Boss finisher kill emits finisher_zing cue (heard=%s)" % str(heard))

	battle._fade["boss"] = 0.55
	battle._apply_tint()
	var diss := float(boss_mat.get_shader_parameter("dissolve"))
	check(is_equal_approx(diss, 0.45), "Death fade drives actor.gdshader dissolve uniform (got %.2f)" % diss)
	check(heard.has("dissolve_ash"), "Boss ink-ash dissolve emits dissolve_ash cue once (heard=%s)" % str(heard))
	check(not battle._vfx_depth.ash_motes.is_empty(), "Ink-ash dissolve emits drifting ash motes")


func _test_reduced_motion_and_invariants(battle: Battle, map: Dictionary) -> void:
	var a := _unit("a", "Humans/Samurai/SwordSaint", "red", Vector2(3.5, 4.0))
	var b := _unit("b", "Monsters/Inferno/PitLord", "blue", Vector2(6.5, 4.0), 220.0, true)
	battle.set_snapshot(_snap(map, [a, b], [], [], 1))

	var lights_before := battle._combat_light.lights.size()
	battle._vfx_depth.spawn_slash_ribbon(battle, Vector2(5.0, 4.0), Vector2.RIGHT, Vector2.RIGHT, "fire", Color("#ff9852"), true, true, 1)
	battle._vfx_depth.spawn_water_ripple(Vector2(5.0, 4.0), 0.7, true)
	battle._vfx_depth.register_hit(battle, "b", Vector2(6.5, 4.0), Vector2.RIGHT, "fire", Color("#ff9852"), true, true, "")
	battle._update_combat_lighting(0.016)
	check(battle._combat_light.lights.size() == lights_before, "VfxDepth + CombatBloom consume ZERO _combat_light slots")

	# 5-step _sound_side boundary check
	var board := battle._board_rect()
	var cell := battle._cell_size()
	var far_l := Vector2((battle.size.x * 0.10 - board.position.x) / cell.x, 4.0)
	var mid_l := Vector2((battle.size.x * 0.32 - board.position.x) / cell.x, 4.0)
	var mid_c := Vector2((battle.size.x * 0.50 - board.position.x) / cell.x, 4.0)
	var mid_r := Vector2((battle.size.x * 0.68 - board.position.x) / cell.x, 4.0)
	var far_r := Vector2((battle.size.x * 0.90 - board.position.x) / cell.x, 4.0)
	check(battle._sound_side(far_l) == -2 and battle._sound_side(mid_l) == -1 and battle._sound_side(mid_c) == 0
		and battle._sound_side(mid_r) == 1 and battle._sound_side(far_r) == 2,
		"5-step _sound_side maps screen X smoothly to -2, -1, 0, +1, +2")

	# world_draw_transform() lockstep invariant with _apply_world_shake() under shake + zoom_punch
	battle._shake_offset = Vector2(3.0, -2.0)
	battle._impact_polish.trigger_zoom_punch(0.024)
	battle._apply_world_shake()
	var wx: Transform2D = battle.world_draw_transform()
	check(battle._actors.position.is_equal_approx(wx.origin) and is_equal_approx(battle._actors.scale.x, wx.x.x),
		"world_draw_transform() shares exact origin & scale with world layers under shake + zoom_punch")
	battle._shake_offset = Vector2.ZERO
	battle._impact_polish.clear()
	battle._apply_world_shake()

	# Revival clears dissolve / dissolve_audio_fired / status_tint cleanly
	var dead_b := b.duplicate()
	dead_b["hp"] = 0.0
	dead_b["phase"] = "dead"
	battle.set_snapshot(_snap(map, [a, dead_b], [], [], 1))
	battle._fade["b"] = 0.40
	battle._apply_tint()
	check(battle._vfx_depth.dissolve_audio_fired.has("b"), "Dead boss records dissolve_audio_fired")
	battle.set_snapshot(_snap(map, [a, b], [], [], 1))
	var b_mat := (battle._sprites["b"] as AnimatedSprite2D).material as ShaderMaterial
	check(not battle._vfx_depth.dissolve_audio_fired.has("b") and is_zero_approx(float(b_mat.get_shader_parameter("dissolve"))),
		"Revived unit clears dissolve uniform and dissolve_audio_fired cleanly")

	# Reduced motion clears all 3.0 transient decorations cleanly
	battle.set_motion_enabled(false)
	check(battle._vfx_depth.slash_ribbons.is_empty(), "Reduced motion clears slash ribbons")
	check(battle._vfx_depth.water_ripples.is_empty(), "Reduced motion clears water ripples")
	check(battle._vfx_depth.air_gusts.is_empty(), "Reduced motion clears air gusts")
	check(battle._vfx_depth.guard_seals.is_empty(), "Reduced motion clears guard seals")
	check(battle._vfx_depth.status_residuals.is_empty(), "Reduced motion clears status residuals")
	check(battle._vfx_depth.ash_motes.is_empty(), "Reduced motion clears ash motes")
	battle.set_motion_enabled(true)
