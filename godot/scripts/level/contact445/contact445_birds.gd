extends Node
## contact445 bird logger (headless): `--contact445-birds=<tsv>` [`--contact445-n=12`]. Takes the birds377 perched birds
## nearest to a set of level spots, puts Vesk 7 m from each and startles it (birds377._takeoff), then for 9 s writes, per
## drawn frame, the bird's height over the floor straight under it, its distance from the lens, and the contact dot
## under it (a contact434 dot within 0.4 m of the spot under the bird, and its alpha). Run with --no-contact445 for the
## before.
var out := ""
var nmax := 12
var f: FileAccess
var cur = null
var t0 := 0
var rows := 0
var _q := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--contact445-birds="): out = a.get_slice("=", 1)
		if a.begins_with("--contact445-n="): nmax = int(a.get_slice("=", 1))
	_q.collision_mask = 1
	_run.call_deferred()

func _gw(s: float) -> bool:
	var tt := 0.0
	while tt < s:
		if not is_inside_tree(): return false
		await get_tree().process_frame
		tt += get_process_delta_time()
	return true

func _run() -> void:
	if not await _gw(25.0): return
	var B = preload("res://scripts/level/birds377/birds377.gd").inst
	if B == null:
		print("[contact445] no birds377"); get_tree().quit(); return
	f = FileAccess.open(out, FileAccess.WRITE)
	f.store_string("bird\tframe\theight\tlens_d\tdot_a\tstate\n")
	var pl = Game.player
	Game.input_locked = true
	# one bird per area-ish: spread the picks
	var picked: Array = []
	for b in B.birds:
		if int(b.st) != 0 or not is_instance_valid(b.n): continue
		var p: Vector3 = (b.n as Node3D).global_position
		var far := true
		for q in picked: if (q.n as Node3D).global_position.distance_to(p) < 20.0: far = false
		if far: picked.append(b)
		if picked.size() >= nmax: break
	var i := 0
	for b in picked:
		if not is_instance_valid(b.n): continue
		var p: Vector3 = (b.n as Node3D).global_position
		# Vesk 7 m off on the floor
		var at := p + Vector3(7, 0, 0)
		var h := _down(at + Vector3(0, 3, 0))
		pl.global_position = (h if not is_nan(h.y) else at) + Vector3(0, 0.1, 0)
		pl.velocity = Vector3.ZERO
		if not await _gw(1.5): return
		if int(b.st) == 0: B._takeoff(b, pl.global_position)
		cur = b
		print("[contact445] bird %d %s at %s" % [i, b.sys, p])
		if not await _gw(9.0): return
		cur = null
		i += 1
	f.close()
	print("[contact445] birds done %d rows" % rows)
	get_tree().quit()

func _down(p: Vector3) -> Vector3:
	_q.from = p; _q.to = p - Vector3(0, 40, 0)
	_q.exclude = [Game.player.get_rid()] if Game.player else []
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(_q)
	return h.position if not h.is_empty() else Vector3(NAN, NAN, NAN)

func _process(_dt: float) -> void:
	if cur == null or f == null or not is_instance_valid(cur.n): return
	var n := cur.n as Node3D
	var p := n.get_global_transform_interpolated().origin
	var g := _down(p + Vector3(0, -0.05, 0))
	var ht := p.y - g.y if not is_nan(g.y) else NAN
	var cam := get_viewport().get_camera_3d()
	var ld := cam.global_position.distance_to(p) if cam else NAN
	var da := 0.0
	var C = Game.level.get_node_or_null("Contact434")
	if C:
		for d in C.cue_nodes():
			if not (d as Node3D).visible: continue
			var o := (d as Node3D).global_position
			if Vector2(o.x - p.x, o.z - p.z).length() < 0.4:
				da = maxf(da, float(((d as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("a")))
	f.store_string("%s:%d\t%d\t%.2f\t%.1f\t%.3f\t%d\n" % [cur.sys, cur.n.get_instance_id() % 100000, Engine.get_process_frames(), ht, ld, da, int(cur.st)])
	rows += 1
