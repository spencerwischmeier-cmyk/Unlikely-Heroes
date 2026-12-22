extends "res://scripts/level/arena495/arena495_log.gd"
## arena496 logger (dev), on top of arena495's: how well enemies and their attack tells read from the far side of a fight.
##  `--arena496-far=<dir>` (xvfb, `--rendering-method gl_compatibility --resolution 640x360`, with --no-title --no-cutscenes
##     --no-capture --quality=pc --enemy-test=zone --story-from=<zone> --et-bot --et-god; `--enemy-test=boss` for the Crane Bot).
## The fight runs with drawing off. Now and then it is paused on an enemy (about half of them in the middle of an attack
## wind-up) and looked at from where Vesk could stand at the far side of the fight floor: the walkable spot furthest from the
## enemy that has a clear shot at it, lens 2.4 m over the floor. The lens is 4x narrower than the game's, so 640x360 is the
## same picture as the middle of a 2560x1440 screen. Stills per shot, <n>_<x>.png:
##   a  as played        t  the attack tell (ring, aim line, glint, lane) off        b  enemies and tells off
##   m / u  the target's body / tell on its own with nothing in the way        d  the empty sky behind m and u
## and a line in shots.jsonl, with every drawn piece without a collider that stands between the lens and the target.
## tools/arena496_score.py turns them into numbers.
##  `--arena496-cover=<file>` (same command line with --no-bots in place of the fight; drawing stays off): every fight floor at
##     once, by rays only. For enemies standing on a 2 m grid (and hornets 3 m up) and lenses at the far spots, which drawn
##     pieces with no collider hide a whole enemy that nothing solid hides. A piece within 4 m of the lens is not counted
##     (one step aside and it is gone). JSON lines: zone, lines tried, clear of solids, hidden, and the pieces by lines hidden.
const T259L := preload("res://scripts/level/tell259/tell259_log.gd")
const LensHide := preload("res://scripts/level/cam146/lens_hide.gd")
const ZOOM := 4.0
var dir496 := ""
var max_n := 14
var seed496 := 1
var _n := 0
var _done_k := {}           # "kind|phase" -> shots taken
var _blocked := 0           # targets no far spot has a clear shot at

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_physics_process(false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arena496-n="): max_n = int(a.get_slice("=", 1))
		if a.begins_with("--arena496-seed="): seed496 = int(a.get_slice("=", 1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arena496-far="):
			dir496 = a.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(dir496)
			_far.call_deferred()
		elif a.begins_with("--arena496-cover="):
			out = a.get_slice("=", 1)
			_cover.call_deferred()
		elif a.begins_with("--arena496-under="):
			out = a.get_slice("=", 1)
			_under.call_deferred()

func _cover() -> void:
	RenderingServer.render_loop_enabled = false
	for i in 1500: await get_tree().physics_frame
	var ss := get_viewport().world_3d.direct_space_state
	var all := _pieces(Game.level)
	var f := FileAccess.open(out, FileAccess.WRITE)
	for z in Game.level.get("zones"):
		if not FIGHTS.has(String(z.id)): continue
		var R: Rect2 = z.rect; var y0 := float(z.get("y", 0.0))
		var near: Array = []
		for v in all:
			var a: AABB = v.aabb
			var c := a.get_center()
			if maxf(a.size.x, a.size.z) < 0.5 or a.size.y < 0.3 or maxf(a.size.x, a.size.z) > 40.0 or not R.grow(3.0).has_point(Vector2(c.x, c.z)) or a.end.y < y0 + 0.4 or a.position.y > y0 + 5.0: continue
			if _light(v): continue
			near.append(v)
		var fl := _spots(R, y0)
		var tried := 0; var open := 0; var hid := 0
		var by := {}
		for si in fl.size():
			for up in [0.7, 3.0]:
				var c: Vector3 = fl[si] + Vector3(0, up, 0)
				var far := fl.filter(func(p): return p.distance_to(fl[si]) > maxf(8.0, R.size.length() * 0.45))
				for j in mini(8, far.size()):
					var from: Vector3 = far[(j * far.size() / mini(8, far.size()) + si) % far.size()] + Vector3(0, 2.4, 0)
					tried += 1
					var side := (c - from).cross(Vector3.UP).normalized()
					var pts := [c, c + side * 0.35, c - side * 0.35, c + Vector3(0, 0.35, 0), c - Vector3(0, 0.35, 0)]
					var clear := 0
					for p in pts:
						var q := PhysicsRayQueryParameters3D.create(from, p); q.collision_mask = 1
						if ss.intersect_ray(q).is_empty(): clear += 1
					if clear < 4: continue
					open += 1
					var left := pts.duplicate(); var who := {}
					for v in near:
						if left.is_empty(): break
						var a: AABB = v.aabb
						if not a.grow(0.4).intersects_segment(from, c): continue
						for p in left.duplicate():
							if not a.intersects_segment(from, p): continue
							var id := (v.mesh as Mesh).get_rid().get_id()
							if not _tm.has(id): _tm[id] = (v.mesh as Mesh).generate_triangle_mesh()
							if _tm[id] == null or absf((v.xf as Transform3D).basis.determinant()) < 1e-9: break
							var inv := (v.xf as Transform3D).affine_inverse()
							var hp: Dictionary = (_tm[id] as TriangleMesh).intersect_segment(inv * from, inv * (p as Vector3))
							if hp.is_empty(): continue
							var w: Vector3 = v.xf * (hp.position as Vector3)
							if w.distance_to(from) < 4.0 or w.distance_to(p) < 0.5: continue
							left.erase(p)
							who["%s#%d @%s %s" % [_owner_of(v.node), v.k, a.get_center().snapped(Vector3.ONE * 0.1), a.size.snapped(Vector3.ONE * 0.1)]] = true
					if left.size() > 1: continue
					hid += 1
					for n in who: by[n] = int(by.get(n, 0)) + 1
		var ks := by.keys(); ks.sort_custom(func(p, q): return by[p] > by[q])
		f.store_line(JSON.stringify({ zone = z.id, pieces = near.size(), spots = fl.size(), tried = tried, open = open, hidden = hid, by = ks.slice(0, 15).map(func(x): return [x, by[x]]) }))
		f.flush()
		print("[a496] cover %s: %d lines, %d clear of solids, %d hidden" % [z.id, tried, open, hid])
	f.close()
	get_tree().quit()

## a sun shaft or glow (additive): it covers nothing
func _light(v: Dictionary) -> bool:
	var g: GeometryInstance3D = v.node
	var m: Material = g.material_override
	if m == null and g is MeshInstance3D: m = (g as MeshInstance3D).get_active_material(0) if (v.mesh as Mesh).get_surface_count() > 0 else null
	if m == null and (v.mesh as Mesh).get_surface_count() > 0: m = (v.mesh as Mesh).surface_get_material(0)
	if m is BaseMaterial3D: return (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and ((m as BaseMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD or (m as BaseMaterial3D).albedo_color.a < 0.5)
	return m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains("blend_add")

func _tells(b: Node) -> Array:
	var ns: Array = []
	for k in ["warn", "aim_line", "glint", "lane", "intro_warn"]:
		if is_instance_valid(b.get(k)) and b.get(k) is Node3D: ns.append(b.get(k))
	if b.get("fan_lines") is Array: for n in b.fan_lines: if is_instance_valid(n) and n is Node3D: ns.append(n)
	if b.get("quake_rings") is Array: for q in b.quake_rings: if q is Dictionary and is_instance_valid(q.get("node")): ns.append(q.node)
	return _draws(ns, [])

func _draws(ns: Array, no: Array) -> Array:
	var out_: Array = []
	for n in ns:
		for m in [n] + n.find_children("*", "GeometryInstance3D", true, false):
			if m is GeometryInstance3D and not (m is GPUParticles3D or m is CPUParticles3D or m is Label3D) and (m as Node3D).is_visible_in_tree() and not no.has(m) and not out_.has(m): out_.append(m)
	return out_

func _mid(b: Node3D) -> Vector3:
	return b.center() if b.has_method("center") else b.global_position + Vector3(0, 1.0, 0)

func _foes() -> Array:
	var o: Array = []
	for g in ["bots", "boss"]:
		for b in get_tree().get_nodes_in_group(g):
			if b is Node3D and is_instance_valid(b) and not b.get("dead") and (b as Node3D).is_visible_in_tree() and not o.has(b): o.append(b)
	return o

func _far() -> void:
	RenderingServer.render_loop_enabled = false
	get_viewport().scaling_3d_scale = 1.0
	for i in 600: await get_tree().physics_frame
	var L = Game.level
	var id := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--story-from="): id = a.get_slice("=", 1)
	if id == "": id = "yard"
	var R := Rect2(); var y0 := 0.0
	for z in L.get("zones"): if String(z.id) == id: R = z.rect; y0 = float(z.get("y", 0.0))
	var floors: Array = _spots(R, y0)
	print("[a496] %s floor %s y %.1f, %d spots" % [id, R, y0, floors.size()])
	for v in _pieces(L):
		var a: AABB = v.aabb
		if maxf(a.size.x, a.size.z) < 0.25 or maxf(a.size.x, a.size.z) > 14.0: continue
		var c := a.get_center()
		if R.grow(12.0).has_point(Vector2(c.x, c.z)) and absf(a.position.y - y0) < 9.0: _gh.append(v)
	var f := FileAccess.open(dir496 + "/shots.jsonl", FileAccess.WRITE)
	var cam := Camera3D.new(); add_child(cam)
	var held := {}          # bot id -> ticks in this phase
	var last := 0
	var tick := 0
	var quiet := 0
	while _n < max_n and quiet < 3600:
		await get_tree().physics_frame
		tick += 1; quiet += 1
		if get_tree().paused: continue
		var pick: Node3D = null; var ph := ""
		for b in _foes():
			quiet = 0
			var k := T259L.kind_of(b); var p := T259L.phase_of(b)
			var key := str(b.get_instance_id()) + p
			held[key] = int(held.get(key, 0)) + 1
			for x in held.keys(): if x.begins_with(str(b.get_instance_id())) and x != key: held.erase(x)
			if not R.grow(6.0).has_point(Vector2(b.global_position.x, b.global_position.z)): continue
			if tick - last < 90: continue
			if p != "" and held[key] < 24: continue         # (well into the wind-up)
			if p == "" and held[key] < 100: continue
			var seen: int = _done_k.get(k + "|" + p, 0)
			if seen >= (4 if p == "" else 3): continue
			if pick == null or (p != "" and ph == "") : pick = b; ph = p
		if pick == null: continue
		last = tick
		await _shoot(f, cam, pick, ph, floors, id, y0)
	f.close()
	print("[a496] done %s: %d shots, %d targets hidden behind solid cover from everywhere far, %s" % [id, _n, _blocked, JSON.stringify(_done_k)])
	get_tree().quit()

## what below84 hangs under the islands that comes out over somewhere to stand
func _under() -> void:
	RenderingServer.render_loop_enabled = false
	for i in 900: await get_tree().physics_frame
	var f := FileAccess.open(out, FileAccess.WRITE)
	var ss := get_viewport().world_3d.direct_space_state
	var n := 0
	for g in Game.level.find_children("Under*", "MultiMeshInstance3D", true, false):
		var mm := (g as MultiMeshInstance3D).multimesh
		for k in mm.instance_count:
			n += 1
			var a: AABB = (g as Node3D).global_transform * mm.get_instance_transform(k) * mm.mesh.get_aabb()
			var c := a.get_center()
			var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, a.end.y - 0.35, c.z), Vector3(c.x, a.position.y - 9.0, c.z)); q.collision_mask = 1
			var h := ss.intersect_ray(q)
			if h: f.store_line("%s#%d top %.1f bottom %.1f at (%.1f, %.1f) floor %.1f %s" % [g.name, k, a.end.y, a.position.y, c.x, c.z, (h.position as Vector3).y, _owner_of(h.collider)])
	f.close(); print("[a496] under: %d pieces" % n)
	for i in Game.level.islands: print("[a496] island ", i, " ", Game.level.islands[i], " y ", Game.level.heights[i], " th ", Game.level.thicks.get(i, 1.2))
	get_tree().quit()

## where Vesk can stand on the fight floor (2 m grid, clear head room)
func _spots(R: Rect2, y0: float) -> Array:
	var o: Array = []
	var ss := get_viewport().world_3d.direct_space_state
	var x := R.position.x + 1.0
	while x < R.end.x:
		var z := R.position.y + 1.0
		while z < R.end.y:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, y0 + 2.6, z), Vector3(x, y0 - 1.0, z)); q.collision_mask = 1; q.hit_from_inside = true
			var h := ss.intersect_ray(q)
			if h and (h.position as Vector3).y < y0 + 1.0: o.append(h.position)
			z += 2.0
		x += 2.0
	return o

func _clear(from: Vector3, to: Vector3, b: Node) -> bool:
	var ex: Array[RID] = []
	for co in b.find_children("*", "CollisionObject3D", true, false): ex.append((co as CollisionObject3D).get_rid())
	if b is CollisionObject3D: ex.append((b as CollisionObject3D).get_rid())
	if Game.player is CollisionObject3D: ex.append((Game.player as CollisionObject3D).get_rid())
	for o in _foes(): if o is CollisionObject3D: ex.append((o as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(from, to); q.collision_mask = 1; q.exclude = ex
	return get_viewport().world_3d.direct_space_state.intersect_ray(q).is_empty()

func _shoot(f: FileAccess, cam: Camera3D, b: Node3D, ph: String, floors: Array, id: String, y0: float) -> void:
	var c := _mid(b); var k := T259L.kind_of(b)
	var s := floors.duplicate(); s.sort_custom(func(p, q): return p.distance_to(c) > q.distance_to(c))
	var from := Vector3.INF
	for p in s:
		if p.distance_to(c) < 8.0: break
		var e: Vector3 = p + Vector3(0, 2.4, 0)
		if _clear(e, c, b): from = e; break
	if from == Vector3.INF: _blocked += 1; return
	get_tree().paused = true
	get_viewport().scaling_3d_scale = 1.0
	var main_cam := get_viewport().get_camera_3d()
	var fov := 70.0
	cam.cull_mask = 0xFFFFF
	cam.keep_aspect = main_cam.keep_aspect; cam.near = main_cam.near; cam.far = main_cam.far; cam.attributes = main_cam.attributes; cam.environment = main_cam.environment
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) / ZOOM))
	cam.global_position = from; cam.look_at(c); cam.reset_physics_interpolation(); cam.make_current()
	var cv: Array = []
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): if (l as CanvasLayer).visible: cv.append(l); (l as CanvasLayer).visible = false
	var who: Array = []       # Vesk and Dodger are not out there
	for w in [Game.player, Game.main.get("dodger") if Game.main else null, get_tree().get_first_node_in_group("dodger")]:
		if w is Node3D and is_instance_valid(w) and (w as Node3D).visible and not who.has(w): who.append(w); (w as Node3D).visible = false
	var allb := _foes(); var tell := _tells(b); var tells: Array = []
	for o in allb: tells.append_array(_tells(o))
	var body := _draws([b], tells); var bodies := _draws(allb, tells)
	var stem := "%s/%02d" % [dir496, _n]
	var t0 := Time.get_ticks_msec()
	await _grab(stem + "_a")
	var keep := {}
	for m in tells + bodies: keep[m] = (m as VisualInstance3D).layers
	var cm := 0xFFFFF
	const BIT := 1 << 19
	cam.cull_mask = cm & ~BIT
	if not tell.is_empty():
		for m in tells: LensHide.set_layers(m, BIT)
		await _grab(stem + "_t")
	for m in tells + bodies: LensHide.set_layers(m, BIT)
	await _grab(stem + "_b")
	var t1 := Time.get_ticks_msec()
	const ONE := 1 << 18
	cam.cull_mask = ONE
	await _grab(stem + "_d")
	for m in body: LensHide.set_layers(m, ONE)
	await _grab(stem + "_m")
	if not tell.is_empty():
		for m in body: LensHide.set_layers(m, BIT)
		for m in tell: LensHide.set_layers(m, ONE)
		await _grab(stem + "_u")
	for m in keep: if is_instance_valid(m): LensHide.set_layers(m, keep[m])
	var beh := PhysicsRayQueryParameters3D.create(c + (c - from).normalized() * 1.5, c + (c - from).normalized() * 250.0); beh.collision_mask = 1
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(beh)
	var bt := "sky" if h.is_empty() else "%s @%.0fm" % [_owner_of(h.collider), c.distance_to(h.position)]
	f.store_line(JSON.stringify({ n = _n, zone = id, kind = k, phase = ph, dist = snappedf(from.distance_to(c), 0.1), at = _v(c), lens = _v(from), behind = bt, tell = tell.size(), front = _front(from, c, b) }))
	f.flush()
	print("[a496] %02d %s %s %.0f m  %d + %d ms" % [_n, k, ph, from.distance_to(c), t1 - t0, Time.get_ticks_msec() - t1])
	_n += 1; _done_k[k + "|" + ph] = int(_done_k.get(k + "|" + ph, 0)) + 1
	for w in who: if is_instance_valid(w): w.visible = true
	for l in cv: if is_instance_valid(l): l.visible = true
	if is_instance_valid(main_cam): main_cam.make_current()
	get_tree().paused = false

func _v(v: Vector3) -> Array: return [snappedf(v.x, 0.1), snappedf(v.y, 0.1), snappedf(v.z, 0.1)]

func _grab(p: String) -> void:
	for i in 2: await get_tree().process_frame      # (transform and layer changes reach the renderer)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(p + ".png")

## drawn pieces with no collider between the lens and the target: [name, how many of 9 rays round its middle they stop]
func _front(from: Vector3, c: Vector3, b: Node3D) -> Array:
	var o := {}
	var r := 0.35 if not b.is_in_group("boss") else 2.0
	var side := (c - from).cross(Vector3.UP).normalized()
	for v in _gh:
		if not is_instance_valid(v.node) or not (v.node as GeometryInstance3D).is_visible_in_tree(): continue
		var n := 0
		for i in 9:
			var to := c + side * r * (i % 3 - 1) + Vector3.UP * r * (i / 3 - 1)
			to += (from - to).normalized() * 0.8
			if not (v.aabb as AABB).intersects_segment(from, to): continue
			var id := (v.mesh as Mesh).get_rid().get_id()
			if not _tm.has(id): _tm[id] = (v.mesh as Mesh).generate_triangle_mesh()
			if _tm[id] == null or absf((v.xf as Transform3D).basis.determinant()) < 1e-9: break
			var inv := (v.xf as Transform3D).affine_inverse()
			if not (_tm[id] as TriangleMesh).intersect_segment(inv * from, inv * to).is_empty(): n += 1
		if n > 0:
			var nm := "%s#%d @%s" % [_owner_of(v.node), v.k, (v.aabb as AABB).get_center().snapped(Vector3.ONE * 0.1)]
			o[nm] = n
	var ks := o.keys(); ks.sort_custom(func(p, q): return o[p] > o[q])
	return ks.slice(0, 5).map(func(x): return [x, o[x]])
