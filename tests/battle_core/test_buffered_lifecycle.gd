extends SceneTree
const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Producer = preload("res://scripts/battle_core/point_circle/buffered_sim.gd")
func _initialize() -> void:
    var cfg: Dictionary = Config.load_file("res://tests/fixtures/point_circle/fixture_normal.json")
    assert(cfg.errors.is_empty())
    for phase in ["loading", "full"]:
        var producer = Producer.new()
        var errors: Array = producer.start(cfg.data.map, cfg.data.placements, cfg.data.classes, cfg.data.options, {"prefill_ticks":1,"capacity_ticks":2})
        assert(errors.is_empty())
        if phase == "full":
            var deadline := Time.get_ticks_msec()+5000
            while int(producer.poll_state().get("queued_ticks",0)) < 2 and Time.get_ticks_msec() < deadline:
                OS.delay_usec(1000)
            assert(int(producer.poll_state().get("queued_ticks",0)) == 2)
        # Deliberately release without close: verifies PREDELETE fallback.
        producer = null
    print("BUFFER_LIFECYCLE_FALLBACK_OK loading/full")
    quit(0)
