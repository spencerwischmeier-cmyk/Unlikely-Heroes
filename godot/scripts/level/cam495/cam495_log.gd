extends Node
## cam495 dev logger + tour (never in play). Every tick after the rig is posed: how the gameplay camera does in tight places.
##   --cam495-log=<tsv>    log any run (route walkers, free roam)
##   --cam495-tour=<tsv>   the same log while Vesk plays a fixed set of moves at tight spots found in the level (needs
##                         --no-title --no-cutscenes --no-bots --no-capture, headless --fixed-fps 60). The spots and the inputs are
##                         seeded, so two builds play the same tour. --cam495-part=i/n one share of the spots, --cam495-n=<spots
##                         per kind per area> (default 6), --cam495-at=x,y,z,yaw;... own spots, --cam495-only=<spot numbers>,
##                         --cam495-trace every tick printed
## Columns: spot kind area move t boom dboom jump(lens step not explained by his step or the view's turn) piv(the pivot's own jump)
##   offs(his chest outside the picture) hid(of 3 lines lens -> head/chest/hips, how many a drawn piece blocks) wall(the lens in a
##   solid) near(a drawn piece right at the lens: rays of 5 that hit within 0.45 m) by(what blocks) fold(what stopped the boom)
##   pitch vesk lens
const C475 := preload("res://scripts/level/cam475/cam475.gd")
const CELL := 4.0
const STEPS := [["run", 0.8, 0.0, 0.0], ["stop", 0.25, 0.0, 0.0], ["turn180", 0.63, 5.0, 0.0], ["back", 0.6, 0.0, 0.0], ["turn90", 0.44, -3.6, 0.0],
	["strafe", 0.5, 0.0, 0.0], ["up", 0.4, 0.0, 0.9], ["runup", 0.4, 0.0, 0.0], ["down", 0.6, 0.0, -1.3], ["rundown", 0.4, 1.2, 0.0]]      # move, seconds, turn and pitch rate (rad/s)
var f: FileAccess
var tour := false
var trace := false
var part := 0
var parts := 1
var per := 6
var own := ""
var only: PackedStringArray = []
var grid := {}              # Vector3i cell -> Array of [GeometryInstance3D, inverse xform, xform, Mesh, world AABB]
var _tris := {}
var _pb := -1.0
var _pp := Vector3.INF
var _pv := Vector3.INF
var _pd := Vector3.ZERO
var _n := 0
var spot := -1
var kind := "-"
var area := "-"
var move := "-"
var mt := 0.0
var _rq := PhysicsRayQueryParameters3D.new()
var _sq := PhysicsShapeQueryParameters3D.new()
var _fold := ""
var _by := ""
var _hid := 0
var _near := 0
var _us := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 2002
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam495-log="): out = a.substr(13)
		if a.begins_with("--cam495-tour="): out = a.substr(14); tour = true
		if a.begins_with("--cam495-part="): var q := a.substr(14).split("/"); part = int(q[0]); parts = int(q[1])
		if a.begins_with("--cam495-n="): per = int(a.substr(11))
		if a.begins_with("--cam495-at="): own = a.substr(12)
		if a.begins_with("--cam495-only="): only = a.substr(14).split(",")
		if a == "--cam495-trace": trace = true
	f = FileAccess.open(out, FileAccess.WRITE)
	f.store_line("spot\tkind\tarea\tmove\tt\tboom\tdboom\tjump\tpiv\toffs\thid\twall\tnear\tby\tfold\tpitch\tvesk\tlens")
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(1600, 900)
	var s := SphereShape3D.new(); s.radius = 0.06; _sq.shape = s; _sq.collision_mask = 1
	_rq.collision_mask = 1
	if tour: _go.call_deferred()
	else: _later.call_deferred()

func _later() -> void:
	for i in 700: await get_tree().physics_frame
	_gather()

# ---------------------------------------------------------------- the drawn scene, in cells
func _gather() -> void:
	var t0 := Time.get_ticks_msec()
	var n := 0
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if _skip(g): continue
		if g is MeshInstance3D:
			var mi := g as MeshInstance3D
			if mi.mesh == null or mi.skin != null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or not mi.is_inside_tree(): continue
			if _clear_mat(mi.get_active_material(0) if mi.mesh.get_surface_count() > 0 else null): continue
			n += _put(mi, mi.global_transform, mi.mesh)
		elif g is MultiMeshInstance3D:
			var mm := (g as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null or not g.has_meta("xforms"): continue
			for x in g.get_meta("xforms"): n += _put(g, (g as Node3D).global_transform * (x as Transform3D), mm.mesh)
	print("[cam495] %d drawn pieces in %d cells, %d ms" % [n, grid.size(), Time.get_ticks_msec() - t0])

func _clear_mat(m: Material) -> bool:
	return m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR

func _put(g: Node, xf: Transform3D, m: Mesh) -> int:
	var bx: AABB = xf * m.get_aabb()
	if absf(xf.basis.determinant()) < 1e-9 or bx.size.length() > 400.0: return 0
	var e := [g, xf.affine_inverse(), xf, m, bx, xf.origin]
	var a := (bx.position / CELL).floor(); var b := (bx.end / CELL).floor()
	for x in range(int(a.x), int(b.x) + 1): for y in range(int(a.y), int(b.y) + 1): for z in range(int(a.z), int(b.z) + 1):
		var k := Vector3i(x, y, z)
		if not grid.has(k): grid[k] = []
		(grid[k] as Array).append(e)
	return 1

func _skip(g: Node) -> bool:
	var p := g
	for i in 10:
		if p == null: return false
		if p == Game.player or p.is_in_group("bots") or p is Skeleton3D or p is Label3D or p is Decal or p is CharacterBody3D: return true
		var nm := String(p.name).to_lower()
		if nm.begins_with("dodger") or nm.begins_with("fx") or nm in ["hud", "combat", "scrapburst", "scorchmarks", "rails31"] or nm.begins_with("crowd"): return true
		p = p.get_parent()
	return false

## the nearest drawn piece the segment meets: [distance, name] or [INF, ""]
func _seg(from: Vector3, to: Vector3) -> Array:
	var best := from.distance_to(to); var who := ""
	var bb := AABB(from, Vector3.ZERO).expand(to)
	var a := (bb.position / CELL).floor(); var b := (bb.end / CELL).floor()
	var seen := {}
	for x in range(int(a.x), int(b.x) + 1): for y in range(int(a.y), int(b.y) + 1): for z in range(int(a.z), int(b.z) + 1):
		for e in grid.get(Vector3i(x, y, z), []):
			if not is_instance_valid(e[0]): continue
			var bx: AABB = e[4]
			if not bx.intersects(bb.grow(0.01)) or (not bx.has_point(from) and bx.intersects_segment(from, to) == null): continue
			var g := e[0] as GeometryInstance3D
			var key := [g.get_instance_id(), e[5]]
			if seen.has(key): continue
			seen[key] = true
			if g.layers == 0 or not g.is_visible_in_tree(): continue
			if g is MeshInstance3D and (g.global_transform.origin - (e[5] as Vector3)).length_squared() > 0.0004: continue       # it moved since
			var m: Mesh = e[3]
			if not _tris.has(m): _tris[m] = m.generate_triangle_mesh()
			if _tris[m] == null: continue
			var h: Dictionary = (_tris[m] as TriangleMesh).intersect_segment((e[1] as Transform3D) * from, (e[1] as Transform3D) * to)
			if h.is_empty(): continue
			var d := from.distance_to((e[2] as Transform3D) * (h.position as Vector3))
			if d < best - 0.02: best = d; who = _nm(g)
	return [best, who] if who != "" else [INF, ""]

func _nm(n: Node) -> String:
	var s := String(n.name); var p := n.get_parent()
	for i in 2:
		if p == null or p == Game.level: break
		s = String(p.name) + "/" + s; p = p.get_parent()
	return s

func _process(dt: float) -> void:
	var rig = Game.cam
	var pl = Game.player
	if rig == null or pl == null or f == null or not is_instance_valid(rig) or not rig.camera.current or get_tree().paused: _pb = -1.0; return
	if Game.input_locked or (tour and move == "-"): _pb = -1.0; return
	_n += 1
	var arm: SpringArm3D = rig.arm
	var boom := arm.spring_length
	var piv := arm.global_position
	var dir := arm.global_basis.z.normalized()
	var lens := piv + dir * boom
	var pos: Vector3 = pl.global_position
	mt += dt
	if _pb < 0.0 or pos.distance_to(_pv) > 3.0: _pb = boom; _pp = piv; _pv = pos; _pd = dir; return
	var step := pos - _pv
	# (his own snap down a step is eased by the rig: judged with and without his height change, the smaller one counts)
	var flat := Vector3(step.x, 0, step.z)
	var jump := minf((lens - (_pp + dir * _pb + step)).length(), (lens - (_pp + dir * _pb + flat)).length())
	var pj := minf((piv - _pp - step).length(), (piv - _pp - flat).length())
	var cam: Camera3D = rig.camera
	var chest := pos + Vector3(0, 1.0, 0)
	var cb := arm.global_transform.affine_inverse() * chest - Vector3(0, 0, boom)
	var tv := tan(deg_to_rad(cam.fov) * 0.5)
	var offs := 1 if cb.z > -0.05 or absf(cb.y) > -cb.z * tv or absf(cb.x) > -cb.z * tv * 16.0 / 9.0 else 0
	_sq.transform = Transform3D(Basis(), lens)
	_sq.exclude = rig._ex
	var ss := cam.get_world_3d().direct_space_state
	var wall := 0 if ss.intersect_shape(_sq, 1).is_empty() else 1
	var t0 := Time.get_ticks_usec()
	if _n % 3 == 0:
		_hid = 0; _by = ""; _near = 0
		for y in [1.6, 1.0, 0.6]:
			var r := _seg(lens, pos + Vector3(0, y, 0))
			if r[0] < INF: _hid += 1; _by = r[1]
		if _hid < 3: _by = "" if _hid == 0 else _by
		var b := arm.global_basis.orthonormalized()
		for u in [Vector2.ZERO, Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(-0.8, 0.8), Vector2(0.8, 0.8)]:
			var d: Vector3 = (-b.z + b.x * u.x * tv * 1.78 + b.y * u.y * tv).normalized()
			var r2 := _seg(lens, lens + d * 0.45)
			if r2[0] < INF: _near += 1; if _by == "": _by = r2[1]
	_us += Time.get_ticks_usec() - t0
	_fold = ""
	if boom < 2.0 or jump > 0.3:
		_fold = C475.stop(rig, piv, dir, minf(boom + 0.1, 5.0), 0.16)
		var o := instance_from_id(C475.stop_id) as Node3D if C475.stop_id != 0 else null
		if o != null: _fold += "@%d,%d" % [int(o.global_position.x), int(o.global_position.z)]
	f.store_line("%d\t%s\t%s\t%s\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%d\t%d\t%d\t%d\t%s\t%s\t%.2f\t%.1f,%.1f,%.1f\t%.1f,%.1f,%.1f" % [spot, kind, area, move, mt, boom, boom - _pb, jump, pj, offs, _hid, wall, _near, _by, _fold,
		rig.pitch_node.rotation.x, pos.x, pos.y, pos.z, lens.x, lens.y, lens.z])
	if trace: print("[t495] %d %s %.2f arm %.2f jump %.2f yaw %.2f pit %.2f pivrel %s off %d | %s" % [spot, move, mt, boom, jump, rig.yaw, rig.pitch, (piv - pos).snapped(Vector3.ONE * 0.01), offs, rig.get_meta(&"d495", "")])
	_pb = boom; _pp = piv; _pv = pos; _pd = dir

# ---------------------------------------------------------------- the tour
func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	_rq.from = a; _rq.to = b
	return (Game.player as Node3D).get_world_3d().direct_space_state.intersect_ray(_rq)

## what makes a floor point tight: [kind, yaw of the most open way] or []
func _judge(p: Vector3) -> Array:
	var ds: Array = []
	for k in 16:
		var d := Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0))
		var h := _ray(p + Vector3(0, 1.2, 0), p + Vector3(0, 1.2, 0) + d * 6.0)
		ds.append(6.0 if h.is_empty() else p.distance_to(Vector3(h.position.x, p.y, h.position.z)))
	var best := 0; var bv := -1.0
	for k in 16:
		var v: float = ds[k] + 0.5 * (ds[(k + 1) % 16] + ds[(k + 15) % 16])
		if v > bv: bv = v; best = k
	var yaw := best * TAU / 16.0
	var pairs := 0; var close := 0
	for k in 8: if ds[k] + ds[k + 8] < 3.2: pairs += 1
	for k in 16: if ds[k] < 1.4: close += 1
	var up := _ray(p + Vector3(0, 0.5, 0), p + Vector3(0, 3.4, 0))
	var drop := 0; var steps := 0
	for k in 8:
		var d := Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0))
		var h := _ray(p + d * 1.4 + Vector3(0, 1.0, 0), p + d * 1.4 - Vector3(0, 2.5, 0))
		if h.is_empty(): drop += 1
		elif absf(h.position.y - p.y) > 0.12 and absf(h.position.y - p.y) < 0.8: steps += 1
	if pairs >= 1: return ["alley", yaw]
	if not up.is_empty(): return ["roof", yaw]
	if close >= 6: return ["corner", yaw]
	if steps >= 3: return ["stairs", yaw]
	if drop >= 2: return ["ledge", yaw]
	if close >= 3: return ["prop", yaw]
	return []

func _find() -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new(); rng.seed = 495
	_rq.exclude = [(Game.player as CollisionObject3D).get_rid()]
	for z in Game.level.zones:          # (story.zones is empty under --no-bots)
		if not z.has("rect") or z.id in ["dodger_launch", "turbines", "junk_crash"]: continue      # (the same rects again)
		var r: Rect2 = (z.rect as Rect2).grow(10.0)
		var zy := float(z.get("y", 0.0))
		var got := {}
		for i in 1500:
			var full := true
			for k in ["alley", "roof", "corner", "stairs", "ledge", "prop"]: if (got.get(k, []) as Array).size() < per: full = false
			if full: break
			var p := Vector3(rng.randf_range(r.position.x, r.end.x), zy + 2.3, rng.randf_range(r.position.y, r.end.y))
			var h := _ray(p, p - Vector3(0, 5.0, 0))
			if h.is_empty() or (h.normal as Vector3).y < 0.85: continue
			var at: Vector3 = h.position
			if (Game.player as CharacterBody3D).test_move(Transform3D(Basis(), at + Vector3(0, 0.08, 0)), Vector3(0, 0.05, 0)): continue
			var j := _judge(at)
			if j.is_empty(): continue
			var g: Array = got.get_or_add(j[0], [])
			if g.size() >= per: continue
			var near := false
			for q in g: if at.distance_to(q[2]) < 3.0: near = true
			if near: continue
			g.append([z.id, j[0], at, j[1]])
		for k in got: out.append_array(got[k])
	return out

func _go() -> void:
	await _frames(500)
	var w := 0
	while (Game.player == null or Game.input_locked) and w < 1500: await get_tree().physics_frame; w += 1
	_gather()
	var pl = Game.player
	var rig = Game.cam
	var L: Node = Game.level
	var list: Array = []
	if own != "":
		for s in own.split(";"):
			var c := s.split(","); list.append(["own", "own", Vector3(float(c[0]), float(c[1]), float(c[2])), float(c[3])])
	else: list = _find()
	var tick := 1.0 / Engine.physics_ticks_per_second
	var cnt := {}
	for e in list: cnt[e[1]] = int(cnt.get(e[1], 0)) + 1
	print("[cam495] tour of %d spots %s, part %d/%d" % [list.size(), cnt, part, parts])
	for i in list.size():
		if i % parts != part or (not only.is_empty() and not only.has(str(i))): continue
		var e: Array = list[i]
		var at: Vector3 = e[2] + Vector3(0, 0.05, 0)
		var yaw: float = e[3]
		move = "-"
		_rel(); pl.riding = false; pl.swing_hook = null; pl.velocity = Vector3.ZERO; pl.aim_hold = 0.0
		pl.global_position = at; pl.respawn_pos = at; pl.face_yaw = yaw
		rig.yaw = yaw; rig.pitch = -0.08; rig.lead = Vector3.ZERO; rig.snap(pl)
		await _frames(10)
		rig._boom_len = 4.3; rig._boom_v = 0.0; rig.snap(pl)      # (the teleport itself can fold the boom: start each spot settled)
		await _frames(60)
		spot = i; kind = e[1]; area = e[0]
		for s in STEPS:
			_rel(); mt = 0.0; move = s[0]
			if s[0] in ["run", "back", "runup", "rundown"]: Input.action_press("move_forward")
			if s[0] == "strafe": Input.action_press("move_right")
			var tt := 0.0
			while tt < s[1]:
				rig.yaw += s[2] * tick
				rig.pitch = clampf(rig.pitch + s[3] * tick, -0.6, 0.45)
				rig.look_idle = 0.0
				await get_tree().physics_frame
				tt += tick
			if pl.global_position.y < at.y - 6.0: break
		_rel()
	f.close(); f = null
	print("[cam495] done, %d ticks, picture rays %.2f ms a tick" % [_n, _us / 1000.0 / maxf(_n, 1.0)])
	get_tree().quit()

func _rel() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "jump", "dash"]: Input.action_release(a)
