extends Node
## rim124 still tool (`--rim124-lineup=<prefix>[,only=junkyard,plaza,docks,yard]`, run with --no-title --no-cutscenes --no-bots):
## in each fight zone Vesk stands still with a Scrap Roller, a Plated Roller, a Tin Hornet and a Work Crew roller held in
## a line a few metres off, and a free camera saves <prefix>_<zone>.png. Same spot every run, so before/after (--no-rim124)
## stills compare one to one.
var spec := ""
var only: Array = []
var prefix := ""
var _running := false
const ZONES := ["junkyard", "plaza", "docks", "yard"]

func _ready() -> void:
	process_priority = 900
	var parts := spec.split(",only=")
	prefix = parts[0]
	if parts.size() > 1: only = Array(parts[1].split(","))

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _process(_dt: float) -> void:
	if _running or prefix == "": return
	var game: Node = get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or Engine.get_physics_frames() < 60: return
	_running = true
	_run(game)

func _ground(space: PhysicsDirectSpaceState3D, x: float, z: float, y0: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y0 + 30.0, z), Vector3(x, y0 - 40.0, z))
	var h := space.intersect_ray(q)
	return h.position.y if not h.is_empty() else y0

func _run(game: Node) -> void:
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var main: Node = get_tree().current_scene
	var pl: Node3D = game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	var cam := Camera3D.new(); cam.fov = 50.0; get_parent().add_child(cam)
	var space: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	for zid in ZONES:
		if not only.is_empty() and not only.has(zid): continue
		var z = null
		for zz in Game.level.zones:
			if String(zz.get("id", "")) == zid: z = zz
		if z == null: print("[rim124] no zone ", zid); continue
		var r: Rect2 = z.rect
		var c := r.get_center()
		var y0: float = float(z.get("y", 0.0))
		var gy := _ground(space, c.x, c.y, y0 + 2.0)
		var vp := Vector3(c.x, gy + 0.2, c.y)
		pl.global_position = vp; pl.velocity = Vector3.ZERO
		await _frames(8)
		var found := false
		for i in 16:
			var a := i * TAU / 16.0
			var dir := Vector3(sin(a), 0, cos(a))
			var cp := vp + dir * 7.5 + Vector3(0, 2.4, 0)
			var tgt := vp - dir * 3.0
			var side := Vector3(-dir.z, 0, dir.x)
			var ok := true
			for w in [vp, tgt, tgt + side * 2.5, tgt - side * 2.5]:
				var q := PhysicsRayQueryParameters3D.create(cp, w + Vector3(0, 1.0, 0)); q.exclude = [pl.get_rid()]
				if not space.intersect_ray(q).is_empty(): ok = false
			if not ok: continue
			found = true
			var kinds := ["roller", "plated", "hornet", "crew"]
			var bots: Array = []
			for k in kinds.size():
				var off := side * (float(k) - 1.5) * 1.9 - dir * (2.4 + (k % 2) * 1.2)
				var p := vp + off
				p.y = _ground(space, p.x, p.z, gy) + 0.1
				var b: Node3D = main.spawn_bot(kinds[k], p, Rect2())
				if b != null: bots.append([b, p, kinds[k]])
			await _frames(45)
			for e in bots:
				if not is_instance_valid(e[0]): continue
				var b: Node3D = e[0]
				b.set_physics_process(false)
				var p: Vector3 = e[1]
				var up := 1.8 if e[2] == "hornet" else 0.0
				b.global_position = Vector3(p.x, p.y + up, p.z)
				b.look_at(Vector3(vp.x, b.global_position.y, vp.z), Vector3.UP, true)
			pl.global_position = vp
			pl.look_at(Vector3(tgt.x, vp.y, tgt.z), Vector3.UP, true)
			cam.current = true; cam.global_position = cp; cam.look_at(tgt + Vector3(0, 0.9, 0))
			await _frames(4)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, zid])
			print("[rim124] ", zid, " saved")
			for e in bots:
				if is_instance_valid(e[0]): e[0].queue_free()
			break
		if not found: print("[rim124] no clear camera in ", zid)
	get_tree().quit()
