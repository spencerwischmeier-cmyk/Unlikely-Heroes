extends Node
## `--react167-shots=<prefix>` (xvfb, gl_compatibility, with --no-cutscenes --no-bots): before / after stills of each reaction
## (<prefix>_<what>_before.png / _after.png), then quits. Dev helper.
var R: Node3D
var prefix := ""
var cam: Camera3D

func _ready() -> void:
	_run.call_deferred()

func _f(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _snap(what: String, tag: String, at: Vector3, from: Vector3) -> void:
	cam.global_position = from; cam.look_at(at)
	await _f(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [prefix, what, tag])

func _run() -> void:
	for i in 900:
		if R.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var L = R.L
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	cam = Camera3D.new(); cam.fov = 60; R.get_parent().add_child(cam); cam.current = true
	await _f(30)
	# rail
	var rail = L.rails[0]
	var rp: Vector3 = rail.path.to_global(rail.curve.sample_baked(minf(6.0, rail.length * 0.5)))
	pl.global_position = rp + Vector3(0, 0.13, 0)
	var fwd: Vector3 = (rail.path.to_global(rail.curve.sample_baked(minf(7.0, rail.length * 0.5 + 1.0))) - rp).normalized()
	var from := rp + Vector3(-fwd.z, 0, fwd.x) * 4.5 + Vector3(0, 1.2, 0) - fwd * 1.5
	await _snap("rail", "before", rp, from)
	pl.velocity = fwd * 16.0; pl.rail_speed = 16.0; pl.riding = true
	await _f(2)
	R._rail_t = 0.0
	for i in 8:
		pl.global_position = rp + fwd * (i * 0.25) + Vector3(0, 0.13, 0)
		await _f(3)
	await _snap("rail", "after", rp, from)
	pl.riding = false
	# hook
	var h: Node3D = L.hooks[0]
	var hp := h.global_position
	var hfrom := hp + Vector3(5, -1.0, 6)
	await _snap("hook", "before", hp, hfrom)
	pl.global_position = hp + Vector3(5, -5, 0)
	pl.swing_hook = h
	await _f(6)
	await _snap("hook", "after", hp, hfrom)
	pl.swing_hook = null
	# pad
	var b = L.bouncers[0]
	var bfrom: Vector3 = b.pos + Vector3(4, 2.0, 5)
	pl.global_position = b.pos + Vector3(0, 0.3, 0)
	await _snap("pad", "before", b.pos, bfrom)
	b.squash = 1.0
	await _f(8)
	await _snap("pad", "after", b.pos + Vector3(0, 0.5, 0), bfrom)
	# lamp
	if R._lamps.size() > 0:
		var l: Dictionary = R._lamps[0]
		var lfrom: Vector3 = l.pos + Vector3(5, -1.5, 6)
		pl.global_position = l.pos - Vector3(0, 3.0, 0) + Vector3(3, 0, 0)
		await _snap("lamp", "before", l.pos, lfrom)
		R._lamps_near(l.pos, 5.0, 1.0)
		for i in 40:
			await _f(1)
			if (l.light as OmniLight3D).light_energy < l.base * 0.4: break
		await _snap("lamp", "after", l.pos, lfrom)
	# koi
	if R._koi_src != null:
		var k: Dictionary = R._koi_src.koi[0]
		var kp: Vector3 = (k.n as Node3D).global_position
		pl.global_position = kp + Vector3(1.5, 0.3, 0)
		await _snap("koi", "before", kp, kp + Vector3(0, 3.5, 3.5))
		pl.velocity = Vector3(4, 0, 0)
		await _f(30)
		kp = (k.n as Node3D).global_position
		await _snap("koi", "after", kp, kp + Vector3(0, 3.5, 3.5))
	get_tree().quit(0)
