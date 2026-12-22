extends Node
## arena406 logger (dev). Two modes:
##  `--arena406-seen[=<file>]` (headless, with `--enemy-test=zone --story-from=<zone> --et-bot`, or `--enemy-test=boss --et-bot`):
##     from the first bot of the fight, every physics tick for SEEN_SECS s: which bots are on the gameplay camera's screen with a
##     clear line from the lens (world collision, layer 1) and what blocks the ones that are not. Prints first-seen times and the
##     share of the fight's first bots seen within 2 s.
##  `--arena406-census[=<file>]` (xvfb + `--no-batch`: headless MultiMeshes read as identity, and the batcher merges the pieces
##     away), with --no-title --no-bots --no-cutscenes --no-capture: for every fight floor, the dressing on it that
##     LOOKS solid (a drawn thing 0.5-3.5 m tall) but has no collider in it (shots and Vesk pass through), and colliders that
##     block shots/Vesk with nothing drawn in them. Then quits.
##  `--arena406-stills=<prefix>` (xvfb compat + `--fixed-fps 30`, --no-title --no-bots --no-cutscenes --no-capture): one still
##     per changed fight-floor spot from a fixed camera, <prefix>NN_<name>.png. Run once with and once with --no-arena406.
const SEEN_SECS := 5.0
const FIGHTS := ["junkyard", "plaza", "docks", "terrace", "gardens", "mast", "yard_gate", "yard_row", "yard"]

var out := ""
var rows: Array = []
var _t0 := -1
var _zone := ""
var _bots := {}           # bot's instance id -> { spawn, seen, kind, why }

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arena406-seen"):
			out = a.get_slice("=", 1) if a.contains("=") else ""
			set_physics_process(true)
			get_tree().root.tree_exiting.connect(_dump_seen)
			Game.zone_entered.connect(func(id): if _zone == "": _zone = id)
			Game.boss_started.connect(func(_n): _zone = "yard")
		elif a.begins_with("--arena406-stills="):
			_stills.call_deferred(a.get_slice("=", 1))
			set_physics_process(false)
			return
		elif a.begins_with("--arena406-census"):
			out = a.get_slice("=", 1) if a.contains("=") else ""
			set_physics_process(false)
			_census.call_deferred()
			return
	if out == "" and not Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--arena406-seen")): set_physics_process(false)

func _f() -> int: return Engine.get_physics_frames()

# ---------------------------------------------------------------- seen
func _physics_process(_dt: float) -> void:
	var tree := get_tree()
	var cam := get_viewport().get_camera_3d()
	if cam == null or Game.player == null: return
	for b in tree.get_nodes_in_group("bots"):
		if not _bots.has(b.get_instance_id()) and b is Node3D and not b.get("dead"):
			if _t0 < 0: _t0 = _f()
			_bots[b.get_instance_id()] = { spawn = _f(), seen = -1, kind = (b.get_script().resource_path.get_file().get_basename() if b.get_script() else b.get_class()) + ("+plated" if b.get("plated") == true else ""), why = "", at = (b as Node3D).global_position, zone = _zone }
	if _t0 < 0 or _f() - _t0 > int(SEEN_SECS * 120.0): return
	for id in _bots:     # (arena498: by id. Keyed by the bots themselves, the loop in _dump_seen could run forever once they were freed: 9 GB)
		var r: Dictionary = _bots[id]
		var b: Variant = instance_from_id(id)
		if r.seen >= 0 or not is_instance_valid(b): continue
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		if not cam.is_position_in_frustum(c):
			r.why = "off screen"; continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, c); q.collision_mask = 1
		q.exclude = [Game.player.get_rid()]
		if b is CollisionObject3D: q.exclude.append((b as CollisionObject3D).get_rid())
		var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
		if h and (h.position as Vector3).distance_to(c) > 0.6:
			r.why = "behind " + _nm(h.collider); continue
		r.seen = _f()

func _nm(n: Object) -> String:
	if n == null: return "?"
	var s := String((n as Node).name) if n is Node else str(n)
	var p := (n as Node).get_parent() if n is Node else null
	if p: s = String(p.name) + "/" + s
	return s

func _dump_seen() -> void:
	var lines: Array = []
	var n := 0; var by2 := 0; var first := INF
	for id in _bots:
		var r: Dictionary = _bots[id]
		if r.spawn - _t0 > 120 * 2: continue     # the fight's first bots: spawned in its first 2 s
		n += 1
		var ds: float = (r.seen - r.spawn) / 120.0 if r.seen >= 0 else -1.0
		if r.seen >= 0 and r.seen - _t0 <= 240: by2 += 1
		if r.seen >= 0: first = minf(first, (r.seen - _t0) / 120.0)
		lines.append("[a406] bot %s spawned +%.2f s at (%.1f,%.1f,%.1f) seen %s%s" % [r.kind, (r.spawn - _t0) / 120.0, r.at.x, r.at.y, r.at.z,
			("after %.2f s" % ds) if ds >= 0 else "NOT in %.0f s" % SEEN_SECS, "" if ds >= 0 else " (" + r.why + ")"])
	lines.append("[a406] SEEN zone %s: first bots %d, seen within 2 s of the first spawn %d, first seen at %s s" % [_zone, n, by2, "%.2f" % first if first < INF else "never"])
	for l in lines: print(l)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(lines) + "\n")

# ---------------------------------------------------------------- census
func _census() -> void:
	for i in 600: await get_tree().physics_frame
	var L: Node3D = Game.level
	var zones: Array = L.get("zones") if L and L.get("zones") is Array else []
	if L == null or zones.is_empty(): print("[a406] no level zones"); get_tree().quit(); return
	var vis: Array = []         # { aabb, name }
	for mi in L.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := mi as GeometryInstance3D
		if not g.is_visible_in_tree() or g is Label3D or g is GPUParticles3D or g is CPUParticles3D: continue
		if _skip(g): continue
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			if (g as MeshInstance3D).skin != null: continue
			vis.append({ aabb = g.global_transform * (g as MeshInstance3D).mesh.get_aabb(), name = _path(g), node = g })
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			var ma := mm.mesh.get_aabb()
			var n := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for k in n:
				vis.append({ aabb = g.global_transform * mm.get_instance_transform(k) * ma, name = _path(g) + "#%d" % k, node = g })
	var cols: Array = []        # { aabb, name }
	for body in L.get_tree().root.find_children("*", "CollisionObject3D", true, false):
		var co := body as CollisionObject3D
		if not (co.collision_layer & 1) or co is CharacterBody3D or co.is_in_group("bots"): continue
		if co is Area3D: continue
		for s in co.get_children():
			if s is CollisionShape3D and (s as CollisionShape3D).shape and not (s as CollisionShape3D).disabled:
				var sh := (s as CollisionShape3D).shape
				var la := sh.get_debug_mesh().get_aabb()
				cols.append({ aabb = (s as CollisionShape3D).global_transform * la, name = _path(co) })
	print("[a406] census: %d drawn pieces, %d collider shapes" % [vis.size(), cols.size()])
	var ss := get_viewport().world_3d.direct_space_state
	var lines: Array = []
	for z in zones:
		if not FIGHTS.has(String(z.id)): continue
		var R: Rect2 = (z.rect as Rect2).grow(1.0)
		var y0: float = float(z.get("y", 0.0))
		var ghosts: Array = []; var blockers: Array = []
		for v in vis:
			var a: AABB = v.aabb
			var cxz := Vector2(a.get_center().x, a.get_center().z)
			if not R.has_point(cxz): continue
			if a.position.y < y0 - 0.6 or a.position.y > y0 + 1.6: continue
			var h := a.size.y; var mn := minf(a.size.x, a.size.z); var mx := maxf(a.size.x, a.size.z)
			if h < 0.5 or h > 3.5 or mn < 0.25 or mx > 6.0: continue
			var q := PhysicsShapeQueryParameters3D.new()
			var bx := BoxShape3D.new(); bx.size = a.size * 0.5
			q.shape = bx; q.transform = Transform3D(Basis(), a.get_center()); q.collision_mask = 1
			if ss.intersect_shape(q, 1).is_empty():
				ghosts.append("%s h%.1f w%.1f (%.1f,%.1f,%.1f)" % [v.name, h, mx, a.get_center().x, a.get_center().y, a.get_center().z])
		for c in cols:
			var a: AABB = c.aabb
			if not R.has_point(Vector2(a.get_center().x, a.get_center().z)): continue
			if a.position.y + a.size.y < y0 + 0.15 or a.position.y > y0 + 2.5: continue
			if a.size.y < 0.15 or maxf(a.size.x, a.size.z) > 8.0: continue
			var top := a.position.y + a.size.y
			var covered := 0.0
			for v in vis:
				var va: AABB = v.aabb
				if va.intersects(a): covered = maxf(covered, va.intersection(a).get_volume() / maxf(a.get_volume(), 1e-4))
				if covered > 0.2: break
			if covered <= 0.2:
				blockers.append("%s h%.2f w%.1f top %.2f (%.1f,%.1f,%.1f) drawn %.0f%%" % [c.name, a.size.y, maxf(a.size.x, a.size.z), top - y0, a.get_center().x, a.get_center().y, a.get_center().z, covered * 100.0])
		lines.append("[a406] CENSUS %s: %d drawn-solid-but-passable, %d blocking-but-not-drawn" % [z.id, ghosts.size(), blockers.size()])
		for g in ghosts: lines.append("   ghost   " + g)
		for b in blockers: lines.append("   blocker " + b)
	for l in lines: print(l)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(lines) + "\n")
	get_tree().quit()

func _skip(g: Node) -> bool:
	var n: Node = g
	for i in 6:
		if n == null: return false
		if n.is_in_group("bots") or n == Game.player or n is CharacterBody3D: return true
		var nm := String(n.name).to_lower()
		if nm.begins_with("crowd") or nm.contains("people") or nm.contains("sky") or nm.contains("water") or nm.contains("cloud"): return true
		n = n.get_parent()
	return false

func _path(n: Node) -> String:
	var s := String(n.name)
	var p := n.get_parent()
	for i in 2:
		if p == null or p == Game.level: break
		s = String(p.name) + "/" + s; p = p.get_parent()
	return s


# ---------------------------------------------------------------- stills
const SPOTS := [  # name, lens, look-at
	["plaza_cart_w", Vector3(-6.5, 2.6, 40.5), Vector3(-11.4, 0.7, 36.1)],
	["plaza_cart_e", Vector3(14.0, 2.6, 23.5), Vector3(9.3, 0.7, 19.2)],
	["plaza_vend", Vector3(15.5, 2.4, 45.0), Vector3(11.6, 0.9, 40.9)],
	["docks_stall_cart", Vector3(62.0, 2.8, 30.5), Vector3(68.0, 0.9, 38.5)],
	["terrace_wreck", Vector3(-61.0, 2.8, 38.0), Vector3(-68.5, 0.6, 36.0)],
	["yard_gate_barriers", Vector3(-11.0, 2.4, -104.0), Vector3(-16.6, 0.5, -104.0)],
	["yard_row_vend", Vector3(-35.0, 2.4, -106.5), Vector3(-39.4, 0.9, -110.8)],
]

func _stills(prefix: String) -> void:
	var tree := get_tree()
	while Engine.get_physics_frames() < 600: await tree.physics_frame
	var cam := Camera3D.new(); cam.fov = 70.0; cam.near = 0.05
	get_tree().root.add_child(cam)
	var i := 0
	for s in SPOTS:
		cam.global_position = s[1]; cam.look_at(s[2], Vector3.UP); cam.make_current()
		for k in 8: await tree.process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var f := "%s%02d_%s.png" % [prefix, i, s[0]]
		img.save_png(f); print("[a406] still ", f)
		i += 1
	tree.quit()
