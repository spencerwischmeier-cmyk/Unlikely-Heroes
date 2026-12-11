extends Node
## `--life134-shots=<prefix>` (xvfb, gl_compatibility, --no-cutscenes --no-bots --save=x): stills of the reactions. Dev helper.
var D: Node3D
var prefix := ""
var cam: Camera3D

func _ready() -> void:
	_run.call_deferred()

func _snap(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, tag])

func _aim(p: Dictionary, off: Vector3, look_h := 1.0) -> void:
	cam.global_position = p.pos + off
	cam.look_at(p.pos + Vector3(0, look_h, 0))

func _run() -> void:
	for i in 3000:
		if Game.player != null and D._crowd_ok() and D.crowd.people.size() >= 10: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	cam = Camera3D.new(); cam.fov = 55; get_parent().add_child(cam); cam.current = true
	if Game.hud: Game.hud.visible = false
	# a standing person in the open
	var p: Dictionary = {}
	for q in D.crowd.people:
		if q.state == "react" and q.active and q.anim != "cower" and not q.get("keeper", false):
			var ok := true
			for o in D.crowd.people:
				if o != q and o.pos.distance_to(q.pos) < 3.0 and absf(o.pos.y - q.pos.y) < 2.0: ok = false
			if ok: p = q; break
	if p.is_empty(): get_tree().quit(1); return
	p.t = 99.0
	var home: Vector3 = p.pos
	var dir := Vector3(1, 0, 0)
	pl.global_position = home - dir * 10.0 + Vector3(0, 0.1, 0)
	pl.rotation.y = atan2(-dir.x, -dir.z)        # Vesk faces -Z at yaw 0
	for i in 20:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var step := 0
	var tags := {-4.5: "1_before", -2.2: "2_stepping", 0.3: "3_passing", 3.5: "4_after"}
	var done: Dictionary = {}
	for i in 300:
		_aim(p, Vector3(-6.5, 3.4, 1.2), 0.6)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var dt: float = minf(get_process_delta_time(), 0.05)
		pl.global_position += dir * 8.0 * dt
		var along: float = (pl.global_position - home).dot(dir)
		for k in tags:
			if along >= k and not done.has(k):
				done[k] = true
				_aim(p, Vector3(-6.5, 3.4, 1.2), 0.6)
				await _snap(tags[k])
		if along > 4.0: break
	# a startle: a dash next to someone
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	var q: Dictionary = {}
	for o in D.crowd.people:
		if o != p and o.state == "react" and o.active and o.anim != "cower" and o.pos.distance_to(pl.global_position) < 40.0: q = o; break
	if not q.is_empty():
		q.t = 99.0
		pl.global_position = q.pos + Vector3(1.6, 0.1, 0.4)
		for i in 20:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		pl.dash_t = 0.16
		for i in 14:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		_aim(q, Vector3(-0.8, 4.2, 2.6), 0.9)
		await _snap("5_startle")
	get_tree().quit(0)
