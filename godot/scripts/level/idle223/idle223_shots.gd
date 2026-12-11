extends Node
## `--idle223-shots=<prefix>` (xvfb, gl_compatibility, --quality=phone --no-cutscenes --no-bots --save=x): before/after stills of people
## idle223 turned, at the Dock Plaza, the market and the Gardens, Vesk kept 13 m away. The "before" is the same people put back to the
## heading they had before idle223 picked (r.orig). Dev helper.
var prefix := ""
var cam: Camera3D
const BOXES := {plaza = [-25.0, 25.0, -15.0, 45.0, -2.0, 3.0], market = [-115.0, -55.0, 25.0, 65.0, -2.0, 3.0], gardens = [-80.0, -45.0, -55.0, 5.0, 5.0, 14.0]}

func _ready() -> void:
	_run.call_deferred()

func _on(p: Dictionary) -> bool:
	var r = p.get("i223")
	return r != null and r.on and p.state == "react"

func _run() -> void:
	var L := get_parent()
	for i in 3000:
		var c = L.get_node_or_null("Panic/Crowd")
		if Game.player != null and c != null and c.ready_ and c.people.size() >= 10: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var crowd = L.get_node("Panic/Crowd")
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	cam = Camera3D.new(); L.add_child(cam); cam.current = true
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	for k in BOXES:
		var b: Array = BOXES[k]
		var best = null
		var got := false
		for attempt in 40:
			# a person in the box: Vesk goes 13 m from the group, then we wait for idle223 to turn somebody
			var cand = null
			for p in crowd.people:
				if p.state == "gone" or p.pos.y < b[4] or p.pos.y > b[5] or p.pos.x < b[0] or p.pos.x > b[1] or p.pos.z < b[2] or p.pos.z > b[3]: continue
				if _on(p): cand = p; break
				if cand == null: cand = p
			if cand == null: break
			pl.global_position = cand.pos + Vector3(13.0, 1.0, 0)
			for i in 90:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			for p in crowd.people:
				if p.state != "gone" and p.pos.distance_to(pl.global_position) < 60.0 and _on(p) and p.pos.y > b[4] and p.pos.y < b[5] and p.pos.x > b[0] and p.pos.x < b[1] and p.pos.z > b[2] and p.pos.z < b[3]: best = p; break
			if best != null: got = true; break
		if not got: print("idle223 shots: nothing turned in ", k); continue
		var grp: Array = []
		for o in crowd.people:
			if o.state != "gone" and o.pos.distance_to(best.pos) < 7.0 and absf(o.pos.y - best.pos.y) < 2.0: grp.append(o)
			o.t = maxf(o.t, 30.0) if o in grp else o.t
		pl.global_position = best.pos + Vector3(13.0, 1.0, 0)
		var c: Vector3 = best.pos + Vector3(0, 1.0, 0)
		var look := Vector3.ZERO
		var bear := 0.0
		for v in 12:
			var cp := _spot(c, float(v) * 0.5236, 6.0)
			if cp != Vector3.ZERO: look = cp; break
		cam.global_position = look; cam.look_at(c)
		for o in grp: if _on(o): (o.i223 as Dictionary).keep = true
		for i in 40:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_after.png" % [prefix, k])
		for o in grp:
			var r = o.get("i223")
			if r != null and r.on: o.yaw = r.orig; r.on = false
		for i in 60:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_before.png" % [prefix, k])
		print("idle223 shot ", k, " group ", grp.size())
	get_tree().quit()

## a camera spot `dist` m from `at` with a clear line, or ZERO
func _spot(at: Vector3, a: float, dist: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	var c := at + Vector3(sin(a), 0, cos(a)) * dist + Vector3(0, 2.2, 0)
	var q := PhysicsRayQueryParameters3D.create(at, c)
	return c if space.intersect_ray(q).is_empty() else Vector3.ZERO
