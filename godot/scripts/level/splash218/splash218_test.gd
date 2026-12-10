extends Node
## `--splash218-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): the fountain pool splashes when Vesk wades, lands,
## swings, when a shot hits the water and when a bot comes down on it; nothing happens on the column, past the lip or when Vesk is far away.
var R: Node
var _fails := 0

func _check(n: String, ok: bool) -> void:
	print("[splash218-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1

func _ready() -> void: _run.call_deferred()
func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _run() -> void:
	var I91 := preload("res://scripts/level/inter91/inter91.gd")
	for i in 900:
		if I91.inst != null and I91.inst.stats.ready and Game.player != null: break
		await get_tree().physics_frame
	await _frames(20)
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = true
	var c := Vector3(0, 0, 28)
	var s: Dictionary = R.stats
	var base: float = 1.15
	# far away
	pl.global_position = Vector3(0, 0.1, 400); pl.velocity = Vector3.ZERO; pl.grounded = true
	await _frames(5)
	var t0: int = s.wades + s.jumps + s.swings + s.shots + s.bots
	# wading (running across the pool top)
	for i in 14:
		pl.global_position = c + Vector3(-2.8 + 0.2 * i, base, 0.2); pl.velocity = Vector3(8, 0, 0); pl.grounded = true; pl.dash_t = 0.0; pl.since_dash = 9.0
		await get_tree().process_frame
	_check("wading splashes (%d)" % s.wades, s.wades > 0)
	# landing
	var j0: int = s.jumps
	pl.global_position = c + Vector3(2.4, base + 2.0, 0.5); pl.grounded = false; pl.velocity = Vector3(0, -14, 0)
	await _frames(3)
	pl.global_position = c + Vector3(2.4, base, 0.5); pl.grounded = true; pl.velocity = Vector3.ZERO
	await _frames(3)
	_check("jumping in splashes (%d)" % (s.jumps - j0), s.jumps > j0)
	# swing
	var w0: int = s.swings
	pl.melee_t = 0.3
	await _frames(3)
	_check("a wrench swing in the water splashes (%d)" % (s.swings - w0), s.swings > w0)
	pl.melee_t = 0.0
	# shot: on the water, on the column side, past the lip
	var h0: int = s.shots
	R._shot(c + Vector3(2.0, base, 1.0), Vector3.UP)
	_check("a shot on the water splashes", s.shots == h0 + 1)
	R._shot(c + Vector3(1.2, 3.0, 0.0), Vector3(1, 0, 0))
	R._shot(c + Vector3(5.0, 0.0, 0.0), Vector3.UP)
	R._shot(c + Vector3(2.0, base, 1.0), Vector3(0, 0.1, 1))
	_check("shots on the column, the floor and walls do not", s.shots == h0 + 1)
	# bot landing
	var fake := Node3D.new(); fake.add_to_group("bots"); get_parent().add_child(fake)
	var b0: int = s.bots
	fake.global_position = c + Vector3(-2.2, base + 2.0, 1.0)
	R._bot_t = 0.0; await _frames(2)
	fake.global_position = c + Vector3(-2.2, base + 0.05, 1.0)
	R._bot_t = 0.0; await _frames(2)
	_check("a bot coming down on the water splashes (%d)" % (s.bots - b0), s.bots == b0 + 1)
	fake.queue_free()
	# nothing on the floor around the rim
	var t1: int = s.wades + s.jumps + s.swings
	for i in 10:
		pl.global_position = c + Vector3(4.5, 0.0, 0.2 * i); pl.velocity = Vector3(8, 0, 0); pl.grounded = true
		await get_tree().process_frame
	_check("walking round the rim on the floor stays dry", s.wades + s.jumps + s.swings == t1)
	_check("no collision under it", R.find_children("*", "CollisionObject3D", true, false).is_empty())
	print("[splash218-test] ", s, " ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
